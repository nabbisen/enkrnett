#!/usr/bin/env python3
"""The document that says where the source is (ENK-BUILD-012; RFC 018 §1.9, The source).

    openwrt/source_document.py store LOCK-DIR TAG
        SOURCE.md of release TAG of the input store
    openwrt/source_document.py release LOCK-DIR VERSION PROFILE...
        source.md beside the images of release VERSION of Enkrnett, which holds those profiles

LOCK-DIR holds inputs.json, packages/*.json, source.json, image-parts.json, notices.json and
notices/ (and, for a release, patches/, empty when nothing is carried). The words are fixed by
work package 013 / input-store; the tables and names come from the lock and the record.

The document is plain text: UTF-8, line feeds, and no other control or format character of
Unicode. A notice's CR LF is written as LF; anything else of that kind stops the tool, which
takes nothing out.
"""
import glob
import json
import os
import sys
import unicodedata

PROJECT = "https://github.com/nabbisen/enkrnett"
NOT_STATED = "Not stated: see the notice below"
SEE_ALSO = "; see also the notice below"
# Why a package is passed on under a notice (notices.json, `reason`).
REASONS = {
    "states-none": "This package states no licence.",
    "firmware": "This package states the licence of its driver, {licence}. The firmware in it has\n"
    "conditions of its own, which are these. The archive holds that firmware in binary form only.",
    "as-stated": "This package installs a file among the firmware files. The file is under the\n"
    "licence the package states, {licence}, which is this.",
}
FROM_FEED = "The tree of the feed, or an earlier revision"
# Unicode's general categories of what plain text does not hold, the line feed excepted:
# controls, format characters, and the separators of lines and paragraphs.
NOT_PLAIN = ("Cc", "Cf", "Zl", "Zp")


def refuse(message):
    sys.exit(f"source document: {message}")


def read_json(path):
    if not os.path.isfile(path):
        refuse(f"no {path}")
    with open(path, encoding="utf-8") as f:
        return json.load(f)


class Lock:
    """The lock and the record of LOCK-DIR; `profiles`, when given, the only package locks read."""

    def __init__(self, lock_dir, profiles=None):
        self.dir = lock_dir
        self.inputs = read_json(os.path.join(lock_dir, "inputs.json"))["openwrt"]
        if profiles is None:
            paths = sorted(glob.glob(os.path.join(glob.escape(lock_dir), "packages", "*.json")))
        else:
            paths = [os.path.join(lock_dir, "packages", f"{p}.json") for p in sorted(set(profiles))]
        if not paths:
            refuse(f"no package lock under {lock_dir}/packages")
        self.locks = [read_json(p) for p in paths]
        for path, lock in zip(paths, self.locks):
            if "read_on" not in lock or any(
                "origin" not in p or "license" not in p for p in lock["packages"] + lock["from_image_builder"]
            ):
                refuse(f"{path} lacks read_on, or origin or license of a package")
        self.record = read_json(os.path.join(lock_dir, "source.json"))
        if any(not a.get("fetched_for") for a in self.record["archives"]):
            refuse("source.json has an archive that names no recipe it was fetched for")
        parts = read_json(os.path.join(lock_dir, "image-parts.json"))["profiles"]
        absent = [lock["profile"] for lock in self.locks if lock["profile"] not in parts]
        if absent:
            refuse(f"image-parts.json has no entry for {', '.join(sorted(absent))}")
        self.parts = sorted(
            {(lock["profile"], p["what"], p["recipe"]) for lock in self.locks for p in parts[lock["profile"]]["parts"]}
        )
        notices_path = os.path.join(lock_dir, "notices.json")
        self.notices = read_json(notices_path)["packages"] if os.path.isfile(notices_path) else {}
        for name, entry in sorted(self.notices.items()):
            if entry.get("reason") not in REASONS:
                refuse(f"the notice of {name} has no reason, or one that is none of {', '.join(REASONS)}")
            if not os.path.isfile(os.path.join(lock_dir, "notices", f"{name}.txt")):
                refuse(f"the package {name} has a notice in notices.json and not its file")
        self.read_on = ", ".join(sorted({lock["read_on"] for lock in self.locks}))
        self.branch = self.one("branch")
        self.target_revision = self.one("target_revision")
        short = self.target_revision.rsplit("-", 1)[-1]
        bound = self.one("feed_revision_not_later_than")
        trees = self.record["trees"]
        release = [t for t in trees if t["commit"].startswith(short)]
        feed = [t for t in trees if t["commit"] == bound]
        if len(release) != 1 or len(feed) != 1:
            refuse(f"source.json lacks the tree of {self.target_revision} or of {bound}: run openwrt/lock-source.sh")
        if release == feed:
            refuse("its words speak of two source trees, and this lock names one revision: stop and report")
        self.trees = [release[0], feed[0]]

    def one(self, key):
        values = sorted({lock["source"][key] for lock in self.locks})
        if len(values) != 1:
            refuse(f"the package locks do not agree on {key}: {', '.join(values)}")
        return values[0]

    def packages(self):
        """(name, version, recipe directory, licence or None, built at), sorted, each once."""
        at_release = f"The tree of OpenWrt {self.inputs['release']}"
        rows = set()
        for lock in self.locks:
            for package in lock["packages"] + lock["from_image_builder"]:
                # Read from the series' feed, or from a target's tree; a package inside an Image
                # Builder was read from neither, it came with the archive.
                where = package.get("read_from", "")
                built = FROM_FEED if where and "/targets/" not in where else at_release
                rows.add((package["name"], package["version"], package["origin"], package["license"], built))
        return sorted(rows, key=lambda r: (r[0], r[1], r[2], r[3] or "", r[4]))

    def inside_image_builder(self):
        """(name, version, recipe directory) of the packages that come with an Image Builder."""
        return sorted({(p["name"], p["version"], p["origin"]) for lock in self.locks for p in lock["from_image_builder"]})

    def noticed(self):
        """The names of the locked packages that are passed on under a notice."""
        rows = self.packages()
        unlicensed = {name for name, _, _, licence, _ in rows if not licence}
        for name in sorted(unlicensed - set(self.notices)):
            refuse(f"the package {name} states no licence and has no notice")
        return sorted({name for name, *_ in rows if name in self.notices})

    def notice(self, name):
        """(the sentence of its reason, members, archive file name, its SHA-256, the text)."""
        entry = self.notices[name]
        stated = sorted({licence for n, _, _, licence, _ in self.packages() if n == name and licence})
        unlicensed = any(not licence for n, _, _, licence, _ in self.packages() if n == name)
        # The sentence has to be true of the package: it states a licence, or it does not.
        if (entry["reason"] == "states-none") != unlicensed or (unlicensed and stated):
            refuse(f"the notice of {name} says {entry['reason']}, and the lock says otherwise: stop and report")
        sha = entry["archive"]
        files = [a["file"] for a in self.record["archives"] if a["sha256"] == sha]
        if not files:
            refuse(f"the notice of {name} names an archive that source.json does not: {sha}")
        sentence = REASONS[entry["reason"]].format(licence=" and ".join(stated))
        with open(os.path.join(self.dir, "notices", f"{name}.txt"), "rb") as f:
            data = f.read()
        try:
            text = data.decode("utf-8")
        except UnicodeDecodeError:
            refuse(f"the notice of {name} is not UTF-8")
        # Printed with the document's line endings. The file beside the lock stays the archive's.
        return sentence, entry["members"], files[0], sha, text.replace("\r\n", "\n")


def cell(text):
    return text.replace("|", "\\|")


def table(head, rows):
    return ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)] + ["| " + " | ".join(r) + " |" for r in rows]


def tree_names(lock):
    """What each of the two trees is, as both documents call them, in the order of lock.trees."""
    release, (released, feed) = lock.inputs["release"], lock.trees
    return (
        f"**The tree of OpenWrt {release}:** OpenWrt's source tree at the revision of OpenWrt {release}, "
        f"commit `{released['commit']}`",
        "**The tree of the feed:** OpenWrt's source tree at the revision that bounds the feed's packages, "
        f"commit `{feed['commit']}`",
    )


def how_exact(lock, when):
    return [
        "## How exact this is",
        "",
        "OpenWrt records the revision that built the packages of the targets and what is inside an",
        f"Image Builder: `{lock.target_revision}`. The tree of OpenWrt {lock.inputs['release']} is that revision.",
        "",
        "OpenWrt records no revision for a package of the feed. Each was built at the revision of the",
        f"tree of the feed, or at an earlier one of the branch `{lock.branch}`. When {when} was made,",
        "the version of each package of the feed was compared with the version that its recipe states in",
        "the tree of the feed, and the two were equal for every package. A recipe that was changed",
        "without a change of its version would not have been noticed.",
    ]


def licence_cell(lock, name, licence):
    if not licence:
        return NOT_STATED
    return cell(licence) + (SEE_ALSO if name in lock.notices else "")


def listed(words):
    return words[0] if len(words) == 1 else f"{', '.join(words[:-1])} and {words[-1]}"


def every_package(lock, in_store):
    rows = [
        (cell(name), f"`{cell(version)}`", f"`{cell(origin)}`", licence_cell(lock, name, licence), built)
        for name, version, origin, licence, built in lock.packages()
    ]
    head = ("Package", "Version", "Recipe directory", "Licence, as the package states it", "Built at")
    out = ["## Every package", ""]
    inside = sorted({name for name, _, _ in lock.inside_image_builder()})
    if in_store and inside:
        out += [
            f"The packages {listed([f'`{n}`' for n in inside])} are in this",
            "table for their source. They are not files of this release: an image takes them out of",
            "OpenWrt's Image Builder, as the next part says.",
            "",
        ]
    return out + table(head, rows)


def taken_out(lock, in_store):
    release = lock.inputs["release"]
    where = "this release" if in_store else "the store"
    out = [
        "## What an image takes out of OpenWrt's Image Builder",
        "",
        "Enkrnett builds its images with OpenWrt's Image Builder, and its own package with OpenWrt's",
        f"SDK. Those archives are not in {where}: Enkrnett does not pass them on. Its lock names",
        "each by its address at OpenWrt and its SHA-256 (`openwrt/lock/inputs.json` in",
        f"{PROJECT}).",
        "",
    ]
    if in_store:
        out += [
            "An image takes the following out of the Image Builder. None of it is a file of this release.",
            "Its source is here, like that of every package.",
        ]
    else:
        out += [
            "An image takes the following out of the Image Builder. Its source is in the store, like that of",
            "every package.",
        ]
    rows = [("The kernel of the image", "`target/linux`", f"The tree of OpenWrt {release}, and the kernel's archive")]
    rows += [
        (f"The package `{cell(name)}` `{cell(version)}`", f"`{cell(origin)}`", "As for every package: the table above")
        for name, version, origin in lock.inside_image_builder()
    ]
    rows += [
        (
            f"In an image of `{profile}`: {cell(what)}",
            f"`{cell(recipe)}`",
            f"The tree of OpenWrt {release}, and the archive that OpenWrt's build fetches for this recipe",
        )
        for profile, what, recipe in lock.parts
    ]
    return out + [""] + table(("What", "Recipe directory", "Source"), rows)


def notices_part(lock):
    out = ["## Packages passed on under a notice", ""]
    names = lock.noticed()
    if not names:
        return out + ["None."]
    out += [
        "Each of these packages is passed on under the notice printed with it. The notice is given in",
        "full, as it stands in the source archive named with it. Its line endings are written as those",
        "of this document.",
    ]
    for name in names:
        sentence, members, archive, sha, text = lock.notice(name)
        fence = "```"
        while fence in text:
            fence += "`"
        out += [
            "",
            f"### {name}",
            "",
            sentence,
            "",
            f"From {' and '.join(f'`{m}`' for m in members)} in `{archive}` (SHA-256 `{sha}`):",
            "",
            fence,
            text[:-1] if text.endswith("\n") else text,
            fence,
        ]
    return out


IF_WRONG = [
    "## If something is missing or wrong",
    "",
    "If a file named here is missing, or is not what this document says it is, tell the Enkrnett",
    f"project: {PROJECT}/issues. Nothing private is needed to do so.",
]


def store_document(lock_dir, tag):
    lock = Lock(lock_dir)
    release, series = lock.inputs["release"], lock.inputs["baseline"]
    out = [
        "# The source of the files in this release",
        "",
        f"This is release `{tag}` of the Enkrnett input store. It holds packages of OpenWrt's {series}",
        f"series, unchanged: packages of the targets of OpenWrt {release}, and packages of the series'",
        f"feed as OpenWrt served them on {lock.read_on} (UTC). They are the packages that the firmware images",
        "of Enkrnett are built with. It holds their source as well, and the source of what such an image",
        "takes out of OpenWrt's Image Builder. This document says where each part of that source is.",
        "",
        f"Enkrnett ({PROJECT}) built none of OpenWrt's files and changed",
        "none. The two archives of OpenWrt's source tree were made from OpenWrt's repository, in the way",
        "shown below. Every other file is as OpenWrt, or the author of the original source, published",
        "it.",
        "",
        "## Where the source is",
        "",
        "Here, in this release. Every file of the release is named by its SHA-256, and `INDEX.tsv`",
        "lists each one with its size and its file name.",
        "",
    ]
    rows = [(what, f"`{tree['file']}`", f"`{tree['sha256']}`") for what, tree in zip(tree_names(lock), lock.trees)]
    for target, records in sorted(lock.record["targets"].items()):
        by_name = {r["file"]: r["sha256"] for r in records}
        for name, what in (
            ("config.buildinfo", f"OpenWrt's record of its build for {target}: the configuration"),
            ("feeds.buildinfo", "The same: the other feeds and their revisions"),
            ("version.buildinfo", "The same: the revision"),
        ):
            rows.append((what, f"`{name}`", f"`{by_name[name]}`"))
    out += table(("What", "File name", "SHA-256"), rows)
    out += [
        "",
        "Each tree holds the recipe of each package of the table below, in the directory the table",
        "names, with `feeds/base/` read as `package/`. Beside a recipe lie the patches OpenWrt applies.",
        "",
        "Where a package is built from an archive of original source, the archive that OpenWrt's build",
        "fetches for it is in this release, under the SHA-256 by which its recipe names it (`PKG_HASH`",
        "or `PKG_MIRROR_HASH`). `INDEX.tsv` names, beside each archive, the recipe it was fetched for.",
        "The other packages are built from files of the tree itself; or from the kernel, whose archive",
        "is named in the same way in `target/linux/generic/`; or from the compiler and the C library,",
        "whose archives are named in `toolchain/`. The headers of `toolchain/fortify-headers` are",
        "compiled into programs that are built with them, and their archive is here too. A recipe can",
        "name further archives, for packages that are not in the table below. Those are not in this",
        "release.",
        "",
        "A tree archive can be made again from OpenWrt's repository and compared. The repository is",
        f"`{lock.record['repository']}`.",
        "",
        "```",
        "git -c tar.umask=0022 archive --format=tar --prefix=openwrt-<commit>/ <commit> | sha256sum",
        "```",
        "",
    ]
    out += how_exact(lock, "this release") + [""] + every_package(lock, True) + [""]
    out += taken_out(lock, True) + [""] + notices_part(lock) + [""] + IF_WRONG
    return "\n".join(out) + "\n"


def release_document(lock_dir, version, profiles):
    lock = Lock(lock_dir, profiles)
    address = lock.inputs.get("store")
    if not address:
        refuse("the lock names no store (openwrt.store of inputs.json), and the source is to be found there")
    address = address.rstrip("/")
    tag = address.rsplit("/", 1)[-1]
    release, series = lock.inputs["release"], lock.inputs["baseline"]
    if not os.path.isdir(os.path.join(lock_dir, "patches")):
        refuse(f"no {lock_dir}/patches: an assembled release has one, empty when nothing is carried")
    patches = sorted(glob.glob(os.path.join(glob.escape(lock_dir), "patches", "*.patch")))
    changes = (
        "Enkrnett changes OpenWrt's files only by the patches listed under *Carried patches*."
        if patches
        else "Enkrnett changes none of OpenWrt's files."
    )
    out = [
        f"# The source of Enkrnett {version}",
        "",
        f"The firmware images of Enkrnett {version} contain Enkrnett itself and files of OpenWrt's",
        f"{series} series: the kernel and packages of the targets of OpenWrt {release}, and packages of",
        f"the series' feed as OpenWrt served them on {lock.read_on} (UTC). {changes}",
        "This document says where the source of each is.",
        "",
        "## Where the source is",
        "",
    ]
    out += table(
        ("Of", "Where"),
        [
            ("Enkrnett", f"{PROJECT}, tag `{version}`. Licence: Apache-2.0 (`LICENSE`, `NOTICE`)"),
            (
                "The OpenWrt files",
                f"Release `{tag}` of the Enkrnett input store. Its document names every file of the source, each "
                f"under its SHA-256, beside the packages the images were built from: {address}/SOURCE.md",
            ),
            *(
                (what, f"In that release of the store: {address}/{tree['sha256']}")
                for what, tree in zip(tree_names(lock), lock.trees)
            ),
            (
                "The record",
                "`lock/` of this release names every file the images were built from, and `lock/source.json` every "
                "file of their source, by SHA-256. Each package and each file of the source has the address of the "
                "store's document above, with its SHA-256 in the place of `SOURCE.md`. OpenWrt's Image Builder and "
                "SDK are not in the store: `lock/inputs.json` gives the address of each at OpenWrt",
            ),
        ],
    )
    out += [""] + how_exact(lock, f"release `{tag}` of the store") + [""] + every_package(lock, False)
    out += [""] + taken_out(lock, False)
    out += [""] + notices_part(lock) + ["", "## Carried patches", ""]
    if patches:
        out += [
            "Applied to the files of the locked packages at image build (`openwrt/build-image.sh`); each",
            "header names its upstream commit and removal condition:",
            "",
        ]
        out += [f"- `lock/patches/{os.path.basename(p)}`" for p in patches]
    else:
        out.append("None.")
    out += [
        "",
        "## Enkrnett",
        "",
        f"- Source: `{PROJECT}`, tag `{version}`; licence Apache-2.0 (`LICENSE`, `NOTICE`).",
        "- Every other input (Image Builder archive, Rust toolchain, Cargo and npm locks) is in `lock/`;",
        "  `docs/src/contributors/releasing.md` says how the images are rebuilt from it.",
        "",
    ]
    return "\n".join(out + IF_WRONG) + "\n"


def plain(document):
    """The document, when it is plain text. The line it names is shown with every character
    that is not ASCII escaped, so that the message itself can be read in a terminal."""
    heading = None
    for number, line in enumerate(document.split("\n"), 1):
        if line.startswith("#"):
            heading = line
        found = next((c for c in line if unicodedata.category(c) in NOT_PLAIN), None)
        if found:
            refuse(
                f"line {number} of the document, under {ascii(heading)}, would hold U+{ord(found):04X}: {ascii(line)}. "
                "The document is plain text: a person reads what this is before it is printed"
            )
    return document


def main():
    if len(sys.argv) == 4 and sys.argv[1] == "store":
        document = store_document(sys.argv[2], sys.argv[3])
    elif len(sys.argv) >= 5 and sys.argv[1] == "release":
        document = release_document(sys.argv[2], sys.argv[3], sys.argv[4:])
    else:
        sys.exit(f"usage: {sys.argv[0]} store LOCK-DIR TAG | release LOCK-DIR VERSION PROFILE...")
    sys.stdout.buffer.write(plain(document).encode("utf-8"))


if __name__ == "__main__":
    main()
