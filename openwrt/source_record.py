#!/usr/bin/env python3
"""What openwrt/lock-source.sh reads out of the lock and checks of what it fetched (RFC 018 §1.9,
The source; ENK-BUILD-016). Every check that stops the tool is here or in that script.

    source_record.py facts LOCK-DIR              the branch and the two revisions the locks name
    source_record.py targets LOCK-DIR            the targets of inputs.json
    source_record.py recipes LOCK-DIR TARGET release|feed
                                                 the recipes whose download is made in that tree
    source_record.py config LOCK-DIR PROFILES-DIR TARGET INFO
                                                 the configuration for TARGET: the lock's profiles
                                                 and packages, and no other package
    source_record.py selected LOCK-DIR TARGET INFO CONFIG
                                                 the completed CONFIG selects the lock's packages
                                                 and no others
    source_record.py versions LOCK-DIR INFO      compares every locked package of the feed with
                                                 INFO, the tree's own tmp/.packageinfo
    source_record.py firmware LOCK-DIR STORE-DIR TARGET APK PACKAGES-DIR
                                                 what the target's locked packages install under
                                                 /lib/firmware: name, profile, path
    source_record.py noticed LOCK-DIR FIRMWARE   every package that needs a notice has one: it
                                                 states no licence, or is named in FIRMWARE
    source_record.py notices LOCK-DIR DIR...     every notice is its archive's files, byte for byte
    source_record.py further LOCK-DIR FETCHED HELD COMMIT=INFO...
                                                 writes to HELD what of FETCHED is held: every
                                                 recipe's stated source, and a further file that
                                                 further-downloads.json says is for a locked
                                                 package; INFO is each tree's tmp/.packageinfo
    source_record.py archives FETCHED COMMIT...  the source archives, each with the trees and
                                                 recipes whose download fetched it
    source_record.py write OUT REPOSITORY TREES RECORDS ARCHIVES
"""
import glob
import hashlib
import json
import os
import re
import sys
import subprocess
import tarfile

sys.dont_write_bytecode = True  # no cache of the module below beside the scripts
import apk_record

COMMENT = (
    "The source of what the input store holds (ENK-BUILD-016; RFC 018 §1.9): OpenWrt's source "
    "tree at each revision the package locks name, OpenWrt's record of each target's build, and "
    "the source archives that OpenWrt's own download fetched for a recipe of a locked file (the "
    "recipe's stated source, and what openwrt/lock/further-downloads.json says is for a locked "
    "package), with the recipes that fetched them. Written by "
    "openwrt/lock-source.sh and never by hand. No build reads these files."
)


def read_json(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def package_locks(lock_dir):
    paths = sorted(glob.glob(os.path.join(glob.escape(lock_dir), "packages", "*.json")))
    if not paths:
        sys.exit(f"source: no package lock under {lock_dir}/packages")
    return [read_json(p) for p in paths]


def from_feed(package):
    """Read from the series' package feed, not from a target's directory or an Image Builder."""
    return package.get("path", "").startswith("packages/")


def recipe_dir(package):
    """The recipe's directory under package/. Another feed than base is not decided yet."""
    origin = package["origin"]
    if not origin.startswith("feeds/base/"):
        sys.exit(f"source: {package['name']}: its recipe is in {origin}, not under feeds/base/")
    return origin[len("feeds/base/") :]


def cmd_facts(lock_dir):
    locks = package_locks(lock_dir)
    for key in ("branch", "target_revision", "feed_revision_not_later_than"):
        values = sorted({lock["source"][key] for lock in locks})
        if len(values) != 1:
            sys.exit(f"source: the package locks do not agree on {key}: {', '.join(values)}")
        print(key, values[0], sep="\t")


def cmd_targets(lock_dir):
    for target in sorted(read_json(os.path.join(lock_dir, "inputs.json"))["openwrt"]["targets"]):
        print(target)


def image_parts(lock_dir, profile):
    """What the profile's image takes out of the Image Builder. No entry is not an empty list."""
    path = os.path.join(lock_dir, "image-parts.json")
    profiles = read_json(path)["profiles"] if os.path.exists(path) else {}
    if profile not in profiles:
        sys.exit(
            f"source: {profile} has no entry in {path}: what its image takes out of the Image Builder "
            "is read from its image recipe and recorded there"
        )
    return profiles[profile]["parts"]


def recipe_path(origin):
    """The recipe's directory in the tree, from a package's `origin`."""
    return f"package/{recipe_dir({'name': origin, 'origin': origin})}"


def cmd_recipes(lock_dir, target, tree):
    """One line per recipe whose download is made in the tree of the release or of the feed: the
    directory for make, and the name the record gives it."""
    if tree not in ("release", "feed"):
        sys.exit(__doc__)
    origins, others = set(), []
    for lock in package_locks(lock_dir):
        if lock["target"] != target:
            continue
        parts = image_parts(lock_dir, lock["profile"])
        origins.update(p["origin"] for p in lock["packages"] if from_feed(p) == (tree == "feed"))
        if tree == "release":
            origins.update(p["origin"] for p in lock["from_image_builder"])
            origins.update(part["recipe"] for part in parts)
            # The kernel, and the parts of the toolchain whose code ends in a program: the compiler,
            # the C library and the hardening headers.
            others = ["target/linux", "toolchain/fortify-headers", "toolchain/gcc/final", "toolchain/musl"]
    for origin in sorted(origins):
        print(recipe_path(origin), origin, sep="\t")
    for path in others:
        print(path, path, sep="\t")


def config_symbols(info):
    """Every package name a package file can carry -> the name the configuration knows it by."""
    names, package = {}, None
    with open(info, encoding="utf-8", errors="replace") as f:
        for line in f:
            key, separator, value = line.rstrip("\n").partition(": ")
            if key == "Package" and separator:
                package = value
                names.setdefault(value, value)
            elif key == "ABI-Version" and separator and package:
                names[package + value] = package
    return names


def locked_symbols(lock_dir, target, names):
    """The configuration's names of the packages the lock names for the target. `kernel` has none:
    it is made with the kernel, and the recipes' metadata does not list it."""
    wanted, unknown = set(), []
    for lock in package_locks(lock_dir):
        if lock["target"] != target:
            continue
        for p in lock["packages"] + lock["from_image_builder"]:
            if p["name"] in names:
                wanted.add(names[p["name"]])
            elif p["name"] != "kernel":
                unknown.append(p["name"])
    if unknown:
        sys.exit(f"source: {target}: the tree has no package {', '.join(sorted(set(unknown)))}")
    return wanted


def cmd_config(lock_dir, profiles_dir, target, info):
    """The configuration the tool gives OpenWrt: the target, the lock's profiles of it and the
    packages the lock names for them. Every other package is said to be left out."""
    names = config_symbols(info)
    wanted = locked_symbols(lock_dir, target, names)
    board, symbol = target.split("/")[0], target.replace("/", "_")
    profiles = sorted(
        read_json(os.path.join(profiles_dir, lock["profile"], "profile.json"))["image_builder_profile"]
        for lock in package_locks(lock_dir)
        if lock["target"] == target
    )
    print(f"CONFIG_TARGET_{board}=y")
    print(f"CONFIG_TARGET_{symbol}=y")
    if len(profiles) == 1:
        print(f"CONFIG_TARGET_{symbol}_DEVICE_{profiles[0]}=y")
    else:
        print("CONFIG_TARGET_MULTI_PROFILE=y")
        print("CONFIG_TARGET_PER_DEVICE_ROOTFS=y")
        for profile in profiles:
            print(f"CONFIG_TARGET_DEVICE_{symbol}_DEVICE_{profile}=y")
    # An image for x86 takes GRUB into the configuration through these two. Its boot images are
    # no packages of the lock: they are recorded as a part of the image (image-parts.json).
    print("# CONFIG_GRUB_IMAGES is not set")
    print("# CONFIG_GRUB_EFI_IMAGES is not set")
    for name in sorted(set(names.values())):
        print(f"CONFIG_PACKAGE_{name}=y" if name in wanted else f"# CONFIG_PACKAGE_{name} is not set")


def cmd_selected(lock_dir, target, info, config):
    """What OpenWrt's completion of the configuration selects, against the lock."""
    names = config_symbols(info)
    wanted = locked_symbols(lock_dir, target, names)
    packages = set(names.values())
    with open(config, encoding="utf-8") as f:
        chosen = {m.group(1) for line in f if (m := re.match(r"CONFIG_PACKAGE_(.+)=[ym]$", line.rstrip()))}
    # A symbol that is no package is an option of one.
    chosen &= packages
    if chosen != wanted:
        sys.exit(
            f"source: {target}: the configuration does not select the lock's packages and no others; "
            f"more: {', '.join(sorted(chosen - wanted)) or 'none'}; "
            f"missing: {', '.join(sorted(wanted - chosen)) or 'none'}"
        )
    print(f"    {target}: {len(chosen)} packages selected, the lock's and no other")


def read_packageinfo(path):
    """OpenWrt's tmp/.packageinfo -> {recipe Makefile: [(name, ABI version, version)]}."""
    recipes, makefile, package = {}, None, None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            key, separator, value = line.rstrip("\n").partition(": ")
            if not separator:
                continue
            if key == "Source-Makefile":
                makefile, package = value, None
            elif key == "Package":
                package = {"name": value, "abi": "", "version": None}
                recipes.setdefault(makefile, []).append(package)
            elif key == "Version" and package:
                package["version"] = value
            elif key == "ABI-Version" and package:
                package["abi"] = value
    return recipes


def as_in_the_package(version):
    """The version as a package file carries it. The metadata of a tree writes the whole commit id
    of a source; a package file eight characters of it (`version_abbrev` in OpenWrt's rules.mk)."""
    return re.sub(r"~([0-9a-f]{8})[0-9a-f]{32}(?=-r\d+$|$)", r"~\1", version)


def cmd_versions(lock_dir, info):
    recipes = read_packageinfo(info)
    locked = set()
    for lock in package_locks(lock_dir):
        locked.update((p["name"], p["version"], recipe_dir(p)) for p in lock["packages"] if from_feed(p))
    differ = 0
    for name, version, directory in sorted(locked):
        # A package file's name carries the ABI version after the name the recipe gives.
        stated = sorted(
            {
                as_in_the_package(p["version"] or "")
                for p in recipes.get(f"package/{directory}/Makefile", [])
                if name in (p["name"], p["name"] + p["abi"])
            }
        )
        equal = stated == [version]
        differ += not equal
        print(name, version, ", ".join(stated) or "no such package", "yes" if equal else "NO", sep="\t")
    if differ:
        sys.exit(
            f"source: {differ} of {len(locked)} locked packages of the feed have another version in "
            "the bound's tree (marked NO above). That tree is not their source: stop and report"
        )


def unlicensed(lock_dir):
    names = set()
    for lock in package_locks(lock_dir):
        names.update(p["name"] for p in lock["packages"] + lock["from_image_builder"] if p["license"] is None)
    return sorted(names)


def read_notices(lock_dir):
    path = os.path.join(lock_dir, "notices.json")
    return read_json(path)["packages"] if os.path.exists(path) else {}


def notice_bytes(lock_dir, name):
    with open(os.path.join(lock_dir, "notices", f"{name}.txt"), "rb") as f:
        return f.read()


def cmd_firmware(lock_dir, store_dir, target, apk, packages_dir):
    """Read from each package's own list of files: the locked files out of the store, the packages
    inside the Image Builder out of its directory."""
    for lock in package_locks(lock_dir):
        if lock["target"] != target:
            continue
        for p in lock["packages"] + lock["from_image_builder"]:
            path = os.path.join(store_dir, p["sha256"]) if "sha256" in p else os.path.join(packages_dir, p["file"])
            if not os.path.isfile(path) or ("sha256" in p and sha256_of(path) != p["sha256"]):
                sys.exit(f"source: {p['name']}: its package file is not at {path}, which is needed to list what it installs")
            for found in apk_record.firmware(apk, path):
                print(p["name"], lock["profile"], found, sep="\t")


def missing_notices(lock_dir, names):
    notices = read_notices(lock_dir)
    return [
        n for n in names
        if n not in notices or not os.path.isfile(os.path.join(lock_dir, "notices", f"{n}.txt"))
    ]


def cmd_noticed(lock_dir, firmware):
    without = missing_notices(lock_dir, unlicensed(lock_dir))
    carrying = missing_notices(lock_dir, sorted({row[0] for row in rows(firmware)} - set(without)))
    said = []
    if without:
        said.append(f"these packages state no licence and have no notice: {', '.join(without)}")
    if carrying:
        said.append(f"these packages install a file under /lib/firmware and have no notice: {', '.join(carrying)}")
    if said:
        sys.exit(
            f"source: {'; '.join(said)}. A notice is written from the owner's decision "
            "(openwrt/lock/notices/ and notices.json)"
        )


def sha256_of(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        while block := f.read(1 << 20):
            digest.update(block)
    return digest.hexdigest()


def members_of(path, wanted):
    """The wanted files of the archive, read in one pass: a member of a compressed archive cannot
    be sought cheaply. Python before 3.14 does not read zstd, so that is unpacked by `zstd`."""
    zstd = subprocess.Popen(["zstd", "-dcq", "--", path], stdout=subprocess.PIPE) if path.endswith(".zst") else None
    found = {}
    with tarfile.open(path, "r|*") if zstd is None else tarfile.open(fileobj=zstd.stdout, mode="r|") as archive:
        for member in archive:
            if member.name in wanted and member.isfile():
                found[member.name] = archive.extractfile(member).read()
    if zstd is not None:
        # The rest is read, so that a damaged archive is told from a short read.
        while zstd.stdout.read(1 << 20):
            pass
        if zstd.wait():
            sys.exit(f"source: zstd cannot unpack {os.path.basename(path)}")
    return found


def cmd_notices(lock_dir, *directories):
    archives = {}
    for directory in directories:
        for name in os.listdir(directory):
            path = os.path.join(directory, name)
            archives[sha256_of(path)] = path
    for package, notice in sorted(read_notices(lock_dir).items()):
        path = archives.get(notice["archive"])
        if path is None:
            sys.exit(f"source: {package}: its notice names the archive {notice['archive']}, which is not among the source files")
        wanted = notice["members"]
        found = members_of(path, wanted)
        absent = [m for m in wanted if m not in found]
        if absent:
            sys.exit(f"source: {package}: {os.path.basename(path)} has no file {', '.join(absent)}")
        if b"".join(found[m] for m in wanted) != notice_bytes(lock_dir, package):
            sys.exit(f"source: {package}: its notice is not byte for byte {', '.join(wanted)} of {os.path.basename(path)}")


def stated_sources(info):
    """OpenWrt's tmp/.packageinfo -> {recipe Makefile: the file names it states as its source},
    each as the file carries it: the metadata writes the whole commit id of a source, the file's
    name eight characters of it (`version_abbrev` in OpenWrt's rules.mk)."""
    sources, makefile = {}, None
    with open(info, encoding="utf-8", errors="replace") as f:
        for line in f:
            key, separator, value = line.rstrip("\n").partition(": ")
            if key == "Source-Makefile" and separator:
                makefile = value
            elif key == "Source" and separator:
                sources.setdefault(makefile, set()).add(re.sub(r"~([0-9a-f]{8})[0-9a-f]{32}(?=\.)", r"~\1", value))
    return sources


def further_downloads(lock_dir):
    path = os.path.join(lock_dir, "further-downloads.json")
    entries = read_json(path)["files"] if os.path.exists(path) else []
    for entry in entries:
        missing = [k for k in ("recipe", "file", "sha256", "for", "read_at") if not entry.get(k)]
        if missing:
            sys.exit(f"source: {path}: an entry ({entry.get('file', 'no file')}) lacks {', '.join(missing)}")
    return entries


def cmd_further(lock_dir, fetched, held, *infos):
    """A file that the download of a package's recipe left, and that is not the recipe's stated
    source, is the source of single packages of that recipe: it is held when the record says it
    is for a locked one. target/linux and the recipes under toolchain/ are no packages: what
    their download leaves is their source."""
    trees = {}
    for one in infos:
        commit, info = one.split("=", 1)
        trees[commit] = (stated_sources(info), read_packageinfo(info), config_symbols(info))
    entries = further_downloads(lock_dir)
    locked = [p["name"] for lock in package_locks(lock_dir) for p in lock["packages"] + lock["from_image_builder"]]
    kept, used, left_out, problems = [], set(), {}, []
    for commit, recipe, name, sha in rows(fetched):
        if not recipe.startswith("feeds/"):
            kept.append((commit, recipe, name, sha))
            continue
        sources, packages, symbols = trees[commit]
        makefile = f"{recipe_path(recipe)}/Makefile"
        if name in sources.get(makefile, ()):
            kept.append((commit, recipe, name, sha))
            continue
        found = [i for i, e in enumerate(entries) if (e["recipe"], e["file"], e["sha256"]) == (recipe, name, sha)]
        if not found:
            problems.append(
                f"{name} ({sha}): the download of {recipe} of {commit} left it beside the recipe's stated source "
                f"({', '.join(sorted(sources.get(makefile, ()))) or 'none'}), and further-downloads.json has no entry for it: "
                "which packages of the recipe it is for is read from the recipe"
            )
            continue
        entry = entries[found[0]]
        used.update(found)
        unknown = sorted(set(entry["for"]) - {p["name"] for p in packages.get(makefile, [])})
        if unknown:
            problems.append(f"further-downloads.json: {name}: {', '.join(unknown)}: no package of {recipe} of {commit}")
        elif set(entry["for"]) & {symbols.get(n, n) for n in locked}:
            kept.append((commit, recipe, name, sha))
        else:
            left_out[name] = entry["for"]
    problems += [
        f"further-downloads.json: {e['file']} of {e['recipe']}: no download left this file; the record has gone stale, "
        "and the recipe is read again"
        for i, e in enumerate(entries)
        if i not in used
    ]
    if problems:
        sys.exit("\n".join(f"source: {p}" for p in problems))
    with open(held, "w", encoding="utf-8") as f:
        f.writelines("\t".join(row) + "\n" for row in kept)
    for name, packages in sorted(left_out.items()):
        print(f"  {name}: for {', '.join(packages)}, none of them locked: not held")


def cmd_archives(fetched, *commits):
    """FETCHED: one line per file a recipe's download left: commit, recipe, file name, SHA-256.
    Prints one line per archive: file, SHA-256, and each commit=recipe that fetched it, the trees
    in the order given."""
    archives = {}
    for commit, recipe, name, sha in rows(fetched):
        archives.setdefault((name, sha), set()).add((commits.index(commit), recipe))
    for (name, sha), fetched_for in sorted(archives.items()):
        print(name, sha, ",".join(f"{commits[i]}={recipe}" for i, recipe in sorted(fetched_for)), sep="\t")


def rows(path):
    with open(path, encoding="utf-8") as f:
        return [line.rstrip("\n").split("\t") for line in f if line.strip()]


def cmd_write(out, repository, trees, records, archives):
    targets = {}
    for target, name, sha, read_from in rows(records):
        targets.setdefault(target, []).append({"file": name, "sha256": sha, "read_from": read_from})
    data = {
        "format": 1,
        "comment": COMMENT,
        "repository": repository,
        "trees": [{"commit": commit, "file": name, "sha256": sha} for commit, name, sha in rows(trees)],
        "targets": {t: sorted(v, key=lambda r: r["file"]) for t, v in sorted(targets.items())},
        "archives": [
            {
                "file": name,
                "sha256": sha,
                "fetched_for": [dict(zip(("tree", "recipe"), one.split("="))) for one in fetched_for.split(",")],
            }
            for name, sha, fetched_for in sorted(rows(archives))
        ],
    }
    with open(out + ".part", "w", encoding="utf-8") as f:
        json.dump(data, f, indent=1)
        f.write("\n")
    os.replace(out + ".part", out)


COMMANDS = {
    "facts": cmd_facts,
    "targets": cmd_targets,
    "recipes": cmd_recipes,
    "config": cmd_config,
    "selected": cmd_selected,
    "versions": cmd_versions,
    "firmware": cmd_firmware,
    "noticed": cmd_noticed,
    "notices": cmd_notices,
    "further": cmd_further,
    "archives": cmd_archives,
    "write": cmd_write,
}

if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in COMMANDS:
        sys.exit(__doc__)
    COMMANDS[sys.argv[1]](*sys.argv[2:])
