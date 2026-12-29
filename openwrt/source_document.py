#!/usr/bin/env python3
"""The document that says where the source is (ENK-BUILD-012; RFC 018 §1.9, The source).

    openwrt/source_document.py store LOCK-DIR TAG
        SOURCE.md of release TAG of the input store
    openwrt/source_document.py release LOCK-DIR VERSION PROFILE...
        source.md beside the images of release VERSION of Enkrnett, which holds those profiles

LOCK-DIR holds inputs.json, packages/*.json, source.json and, when a package states no licence,
notices.json and notices/ (and, for a release, patches/*.patch). The words are fixed by work
package 013 / input-store; the tables and names come from the lock and the record.
"""
import glob
import json
import os
import sys

PROJECT = "https://github.com/nabbisen/enkrnett"
NOT_STATED = "Not stated: see below"
FROM_FEED = "The tree of the feed, or an earlier revision"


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
                # A package inside an Image Builder has no path: it came with the archive.
                built = FROM_FEED if package.get("path", "").startswith("packages/") else at_release
                rows.add((package["name"], package["version"], package["origin"], package["license"], built))
        return sorted(rows, key=lambda r: (r[0], r[1], r[2], r[3] or "", r[4]))

    def notice(self, name):
        """(members, archive file name, its SHA-256, the text) of the package's notice."""
        notices_path = os.path.join(self.dir, "notices.json")
        notices = read_json(notices_path)["packages"] if os.path.isfile(notices_path) else {}
        text_path = os.path.join(self.dir, "notices", f"{name}.txt")
        if name not in notices or not os.path.isfile(text_path):
            refuse(f"the package {name} states no licence and has no notice")
        sha = notices[name]["archive"]
        files = [a["file"] for a in self.record["archives"] if a["sha256"] == sha]
        if not files:
            refuse(f"the notice of {name} names an archive that source.json does not: {sha}")
        with open(text_path, encoding="utf-8", newline="") as f:
            return notices[name]["members"], files[0], sha, f.read()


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
        "OpenWrt records the revision that built the Image Builders, the SDKs and the packages of the",
        f"targets: `{lock.target_revision}`. The tree of OpenWrt {lock.inputs['release']} is that revision.",
        "",
        "OpenWrt records no revision for a package of the feed. Each was built at the revision of the",
        f"tree of the feed, or at an earlier one of the branch `{lock.branch}`. When {when} was made,",
        "the version of each package of the feed was compared with the version that its recipe states in",
        "the tree of the feed, and the two were equal for every package. A recipe that was changed",
        "without a change of its version would not have been noticed.",
    ]


def every_package(lock):
    rows = [
        (cell(name), f"`{cell(version)}`", f"`{cell(origin)}`", cell(licence) if licence else NOT_STATED, built)
        for name, version, origin, licence, built in lock.packages()
    ]
    head = ("Package", "Version", "Recipe directory", "Licence, as the package states it", "Built at")
    return ["## Every package", ""] + table(head, rows)


def no_licence(lock):
    out = ["## Packages that state no licence", ""]
    names = sorted({name for name, _, _, licence, _ in lock.packages() if not licence})
    if not names:
        return out + ["None."]
    out += [
        "Each of these packages is passed on under the notice printed with it. The notice is given in",
        "full, as it stands in the source archive named with it.",
    ]
    for name in names:
        members, archive, sha, text = lock.notice(name)
        fence = "```"
        while fence in text:
            fence += "`"
        out += [
            "",
            f"### {name}",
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
        f"This is release `{tag}` of the Enkrnett input store. It holds files of OpenWrt's {series}",
        f"series, unchanged: the Image Builders and SDKs of OpenWrt {release}, packages of its targets,",
        f"and packages of the series' feed as OpenWrt served them on {lock.read_on} (UTC). It holds their",
        "source as well. This document says where each part of that source is.",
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
        "Where a package is built from an archive of original source, its recipe names that archive by",
        "its SHA-256 (`PKG_HASH` or `PKG_MIRROR_HASH`), and the archive is in this release under that",
        "number. The other packages are built from files of the tree itself; or from the kernel, whose",
        "archive is named in the same way in `target/linux/generic/`; or from the compiler and the C",
        "library, whose archives are named in `toolchain/`.",
        "",
        "A tree archive can be made again from OpenWrt's repository and compared. The repository is",
        f"`{lock.record['repository']}`.",
        "",
        "```",
        "git -c tar.umask=0022 archive --format=tar --prefix=openwrt-<commit>/ <commit> | sha256sum",
        "```",
        "",
    ]
    out += how_exact(lock, "this release") + [""] + every_package(lock) + [""]
    archives = []
    for target, of_target in sorted(lock.inputs["targets"].items()):
        for kind, label in (("image_builder", "Image Builder"), ("sdk", "SDK")):
            if kind in of_target:
                entry = of_target[kind]
                archives.append((f"`{entry['url'].rsplit('/', 1)[-1]}`", f"`{entry['sha256']}`", f"{label}, {target}"))
    if archives:
        out += [
            "## The Image Builders and SDKs",
            "",
            f"Each is OpenWrt's own build output for its target at revision `{lock.target_revision}`. Its source",
            f"is the tree of OpenWrt {release}, and the archives that OpenWrt's build fetches for that tree",
            "under the target's configuration. All of them are in this release.",
            "",
        ]
        out += table(("File name", "SHA-256", "What it is"), archives) + [""]
    out += no_licence(lock) + [""] + IF_WRONG
    return "\n".join(out) + "\n"


def release_document(lock_dir, version, profiles):
    lock = Lock(lock_dir, profiles)
    address = lock.inputs.get("store")
    if not address:
        refuse("the lock names no store (openwrt.store of inputs.json), and the source is to be found there")
    address = address.rstrip("/")
    tag = address.rsplit("/", 1)[-1]
    release, series = lock.inputs["release"], lock.inputs["baseline"]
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
        f"{series} series: packages of the targets of OpenWrt {release}, and packages of the series' feed",
        f"as OpenWrt served them on {lock.read_on} (UTC). {changes} This document says where the source of each is.",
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
                f"under its SHA-256, beside the files the images were built from: {address}/SOURCE.md",
            ),
            *(
                (what, f"In that release of the store: {address}/{tree['sha256']}")
                for what, tree in zip(tree_names(lock), lock.trees)
            ),
            (
                "The record",
                "`lock/` of this release names every file the images were built from, and `lock/source.json` every "
                f"file of their source, by SHA-256. A file of the store is at {address}/ followed by its SHA-256",
            ),
        ],
    )
    out += [""] + how_exact(lock, f"release `{tag}` of the store") + [""] + every_package(lock)
    out += [""] + no_licence(lock) + ["", "## Carried patches", ""]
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


def main():
    if len(sys.argv) == 4 and sys.argv[1] == "store":
        sys.stdout.write(store_document(sys.argv[2], sys.argv[3]))
    elif len(sys.argv) >= 5 and sys.argv[1] == "release":
        sys.stdout.write(release_document(sys.argv[2], sys.argv[3], sys.argv[4:]))
    else:
        sys.exit(f"usage: {sys.argv[0]} store LOCK-DIR TAG | release LOCK-DIR VERSION PROFILE...")


if __name__ == "__main__":
    main()
