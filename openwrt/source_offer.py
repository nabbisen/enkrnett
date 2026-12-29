#!/usr/bin/env python3
"""The written offer of source (ENK-BUILD-012; RFC 018 §1.9), made from a lock.

    openwrt/source_offer.py release LOCK-DIR VERSION    a release's source-offer.md
    openwrt/source_offer.py store LOCK-DIR ADDRESS      the input store's SOURCE-OFFER.md

LOCK-DIR holds inputs.json and packages/*.json (and, for a release, patches/*.patch). The part
about OpenWrt is the same function for both.
"""
import glob
import json
import os
import sys

# The last section. Its wording is the owner's (RFC 018, open question 3): it lives here only,
# and the store's copy differs from a release's in the two places filled in below.
HOW_TO_OBTAIN = """## How to obtain the source

Everything above is public at the addresses given. Anyone who received {these} and cannot
reach those addresses may ask the project (the repository's issue tracker) for a copy on a physical
medium at the cost of the medium and its shipping; the offer stands for three years from the
publication of {this}."""

NOT_STATED = "Not stated by the package"


def load(lock_dir):
    """inputs.json and the package locks of LOCK-DIR, by file name."""
    with open(os.path.join(lock_dir, "inputs.json"), encoding="utf-8") as f:
        inputs = json.load(f)
    locks = []
    for path in sorted(glob.glob(os.path.join(glob.escape(lock_dir), "packages", "*.json"))):
        with open(path, encoding="utf-8") as f:
            locks.append(json.load(f))
    if not locks:
        sys.exit(f"source offer: no package lock under {lock_dir}/packages")
    return inputs, locks


def all_of(locks, key):
    """The distinct values the locks' source records give for `key`."""
    return sorted({lock["source"][key] for lock in locks})


def code(values):
    return ", ".join(f"`{v}`" for v in values)


def cell(text):
    return text.replace("|", "\\|")


def openwrt_part(inputs, locks, address, for_store):
    """The part about OpenWrt: where its source is, at which revisions, every package with its
    recipe directory and licence, and the archives. `address` is the input store's, when known."""
    release = inputs["openwrt"]["release"]
    revisions = all_of(locks, "target_revision")
    read_on = sorted({lock["read_on"] for lock in locks})
    bounds = all_of(locks, "feed_revision_not_later_than")
    feeds = sorted({feed for lock in locks for feed in lock["source"]["feeds"]})

    out = ["## OpenWrt", ""]
    out += [
        f"- Release: OpenWrt {release}.",
        "- Source: `https://git.openwrt.org/openwrt/openwrt.git` (also on GitHub, `openwrt/openwrt`),",
        f"  branch {code(all_of(locks, 'branch'))}.",
        f"- Revision of the point release: {code(revisions)}, as OpenWrt's `version.buildinfo` gives it.",
        f"  OpenWrt's tag `v{release}` contains it and adds the release's own commit. The archives below,",
        "  the files read per target (from `targets/`) and the packages inside the Image Builder were",
        "  built at this revision.",
        f"- The packages of the series' package feed (from `packages/`) were read on {', '.join(read_on)} (UTC).",
        f"  Each was built from commit {code(bounds)} of the branch, or from an earlier one. OpenWrt",
        "  records no exact revision for a package; its version and recipe directory, below, identify",
        "  its source.",
    ]
    if feeds:
        out.append("- Other package feeds that a package here comes from:")
        out += [f"  - `{feed}`" for feed in feeds]
    if for_store:
        out += [
            f"- Each binary file is at `{address}/<its SHA-256>`; `INDEX.tsv` there lists every file's",
            "  hash, size, name and where it was read from.",
            "- Build configuration: `config.buildinfo` beside each target's images in OpenWrt's download",
            "  tree of the release.",
        ]
    elif address:
        out += [
            f"- Each binary file is at `{address}/<its SHA-256>`, the SHA-256 being the one the lock",
            "  gives it (`lock/`).",
            "- Build configuration: `config.buildinfo` beside each target's images in OpenWrt's download",
            "  tree of the release.",
        ]
    else:
        downloads = inputs["openwrt"]["downloads"]
        out += [
            "- Binary packages as installed: listed per device in `lock/packages/*.json` with version and SHA-256;",
            f"  the files were taken from `{downloads}/` (or the project's mirror of it).",
            "- Build configuration: `config.buildinfo` beside each target's images at the address above.",
        ]

    rows = set()
    for lock in locks:
        for package in lock["packages"] + lock["from_image_builder"]:
            # A package inside the Image Builder has no path: it came with the archive.
            where = package.get("path", "")
            built_from = "feed: not later than the bound" if where.startswith("packages/") else "point release"
            rows.add((package["name"], package["version"], package["origin"], package["license"] or NOT_STATED, built_from))
    out += [
        "",
        "### Every package",
        "",
        "A recipe directory `feeds/base/…` is `package/…` in the source tree named above.",
        "",
        "| Package | Version | Recipe directory | Licence | Revision |",
        "|---|---|---|---|---|",
    ]
    out += [f"| {cell(n)} | `{cell(v)}` | `{cell(o)}` | {cell(lic)} | {b} |" for n, v, o, lic, b in sorted(rows)]

    archives = []
    for target, of_target in sorted(inputs["openwrt"]["targets"].items()):
        for kind, label in (("image_builder", "Image Builder"), ("sdk", "SDK")):
            entry = of_target[kind]
            archives.append((entry["url"].rsplit("/", 1)[-1], entry["sha256"], f"{label}, {target}"))
    out += [
        "",
        "## The archives",
        "",
        f"Each is OpenWrt's own build output for its target at revision {code(revisions)}, unchanged. An SDK",
        "holds a compiler toolchain and build tools; an Image Builder holds build output and tools. These",
        "programs are under the GNU General Public License and other licences (an SDK names them in its",
        "`LICENSES/` directory). Their source is the same tree at that revision.",
        "",
        "| File | SHA-256 | What it is |",
        "|---|---|---|",
    ]
    out += [f"| `{name}` | `{sha}` | {what} |" for name, sha, what in archives]
    return "\n".join(out)


def release_offer(lock_dir, version):
    inputs, locks = load(lock_dir)
    release = inputs["openwrt"]["release"]
    patches = sorted(glob.glob(os.path.join(glob.escape(lock_dir), "patches", "*.patch")))
    out = [
        f"# Source offer for Enkrnett {version}",
        "",
        f"The firmware images of Enkrnett {version} contain OpenWrt {release} and packages from its feeds,",
        "most of them under the GNU General Public License (version 2 or later) and other free software",
        "licenses, together with Enkrnett itself (Apache License 2.0). This is the written offer of the",
        "corresponding source code for every component whose license requires one.",
        "",
        openwrt_part(inputs, locks, inputs["openwrt"].get("store"), for_store=False),
        "",
        "## Carried patches",
        "",
    ]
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
        f"- Source: `https://github.com/nabbisen/enkrnett`, tag `{version}`; license Apache-2.0 (`LICENSE`, `NOTICE`).",
        "- Every other input (Image Builder archive, Rust toolchain, Cargo and npm locks) is in `lock/`;",
        "  `docs/src/contributors/releasing.md` says how the images are rebuilt from it.",
        "",
        HOW_TO_OBTAIN.format(these="these images", this="this release"),
    ]
    return "\n".join(out) + "\n"


def store_offer(lock_dir, address):
    inputs, locks = load(lock_dir)
    release = inputs["openwrt"]["release"]
    out = [
        "# Source offer for the files of the Enkrnett input store",
        "",
        f"This release of the input store holds files of OpenWrt {release}: Image Builders, SDKs and",
        "packages, redistributed unchanged. Many of the programs in them are under the GNU General Public",
        "License (version 2 or later) and other free software licenses. This is the written offer of the",
        "corresponding source code for every file here whose license requires one.",
        "",
        openwrt_part(inputs, locks, address, for_store=True),
        "",
        HOW_TO_OBTAIN.format(these="these files", this="these files"),
    ]
    return "\n".join(out) + "\n"


def main():
    if len(sys.argv) == 4 and sys.argv[1] == "release":
        sys.stdout.write(release_offer(sys.argv[2], sys.argv[3]))
    elif len(sys.argv) == 4 and sys.argv[1] == "store":
        sys.stdout.write(store_offer(sys.argv[2], sys.argv[3]))
    else:
        sys.exit(f"usage: {sys.argv[0]} release LOCK-DIR VERSION | store LOCK-DIR ADDRESS")


if __name__ == "__main__":
    main()
