#!/usr/bin/env python3
"""What openwrt/lock-source.sh reads out of the lock and checks of what it fetched (RFC 018 §1.9,
The source; ENK-BUILD-016). Every check that stops the tool is here or in that script.

    source_record.py facts LOCK-DIR              the branch and the two revisions the locks name
    source_record.py targets LOCK-DIR            the targets of inputs.json
    source_record.py recipes LOCK-DIR TARGET     the recipe directories of the feed's packages
                                                 locked for TARGET, as paths under package/
    source_record.py versions LOCK-DIR INFO      compares every locked package of the feed with
                                                 INFO, the tree's own tmp/.packageinfo
    source_record.py noticed LOCK-DIR            every package without a licence has a notice
    source_record.py notices LOCK-DIR DIR...     every notice is its archive's files, byte for byte
    source_record.py archives COMMIT NAMED DIR [COMMIT NAMED DIR]...
                                                 the source archives in DIR, downloaded in the tree
                                                 of COMMIT; NAMED lists every SHA-256 the tree's
                                                 recipes name
    source_record.py write OUT REPOSITORY TREES RECORDS ARCHIVES
"""
import glob
import hashlib
import json
import os
import re
import sys
import tarfile

COMMENT = (
    "The source of what the input store holds (ENK-BUILD-016; RFC 018 §1.9): OpenWrt's source "
    "tree at each revision the package locks name, OpenWrt's record of each target's build, and "
    "every source archive OpenWrt's recipes name for the locked files. Written by "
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


def cmd_recipes(lock_dir, target):
    dirs = set()
    for lock in package_locks(lock_dir):
        if lock["target"] == target:
            dirs.update(recipe_dir(p) for p in lock["packages"] if from_feed(p))
    for d in sorted(dirs):
        print(d)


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


def cmd_noticed(lock_dir):
    notices = read_notices(lock_dir)
    missing = [
        n for n in unlicensed(lock_dir)
        if n not in notices or not os.path.isfile(os.path.join(lock_dir, "notices", f"{n}.txt"))
    ]
    if missing:
        sys.exit(
            "source: these packages state no licence and have no notice (openwrt/lock/notices/ and "
            f"notices.json, written from the owner's decision): {', '.join(missing)}"
        )


def sha256_of(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        while block := f.read(1 << 20):
            digest.update(block)
    return digest.hexdigest()


def cmd_notices(lock_dir, *directories):
    cmd_noticed(lock_dir)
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
        found = {}
        # Read in one pass: a member of a compressed archive cannot be sought cheaply.
        with tarfile.open(path, "r|*") as archive:
            for member in archive:
                if member.name in wanted and member.isfile():
                    found[member.name] = archive.extractfile(member).read()
        absent = [m for m in wanted if m not in found]
        if absent:
            sys.exit(f"source: {package}: {os.path.basename(path)} has no file {', '.join(absent)}")
        if b"".join(found[m] for m in wanted) != notice_bytes(lock_dir, package):
            sys.exit(f"source: {package}: its notice is not byte for byte {', '.join(wanted)} of {os.path.basename(path)}")


def cmd_archives(*given):
    """One line per archive: file, SHA-256, the commits whose recipes name it."""
    trees = [given[i : i + 3] for i in range(0, len(given), 3)]
    named = {}
    for commit, path, _ in trees:
        with open(path, encoding="ascii") as f:
            named[commit] = set(f.read().split())
    archives, unnamed = {}, []
    for commit, _, directory in trees:
        for name in sorted(os.listdir(directory)):
            path = os.path.join(directory, name)
            if os.path.islink(path) or not os.path.isfile(path):
                sys.exit(f"source: {path} is not a file: not a source archive as expected")
            sha = sha256_of(path)
            if sha not in named[commit]:
                unnamed.append(f"{name} ({sha}), fetched in {commit}")
            archives[(name, sha)] = [c for c, _, _ in trees if sha in named[c]]
    if unnamed:
        sys.exit("source: no recipe of the tree names the SHA-256 of:\n  " + "\n  ".join(unnamed))
    for (name, sha), commits in sorted(archives.items()):
        print(name, sha, ",".join(dict.fromkeys(commits)), sep="\t")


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
            {"file": name, "sha256": sha, "trees": commits.split(",")}
            for name, sha, commits in sorted(rows(archives))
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
    "versions": cmd_versions,
    "noticed": cmd_noticed,
    "notices": cmd_notices,
    "archives": cmd_archives,
    "write": cmd_write,
}

if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in COMMANDS:
        sys.exit(__doc__)
    COMMANDS[sys.argv[1]](*sys.argv[2:])
