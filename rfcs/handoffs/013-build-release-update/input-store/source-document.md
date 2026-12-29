# The document about the source

**Entry point.** [The folder's README](../README.md) ·
**Belongs to.** [implementation-handoff.md](./implementation-handoff.md), step 2a ·
**Design.** [RFC 018](../../../proposed/018-amendments-from-implementation.md) §1.9, *The
source* (owner, D-26).

The fixed words of the two documents that say where the source is: `SOURCE.md` in a release of
the input store, and `source.md` beside the images of a release of Enkrnett. One function makes
both. The words below are the architect's and are taken over as they stand; a slot in braces is
filled from the lock and the record of the source files. If a sentence turns out not to be true
of what the tool finds, stop and report: the sentence is corrected here first.

**Corrected 2026-12-29,** after the document was first read with the real record. The two trees
have names, and "first" and "second" are gone. The paragraph on recipes said that every recipe
of a tree has its archive in the release; that is true only of the packages the release holds,
and not all of those are built from an archive.

## Rules for both

| # | Rule |
|---|---|
| 1 | A sentence claims only what the lock and the record show. Nothing is said about what licences the programs inside an archive carry beyond what each package states of itself |
| 2 | One spelling: "licence". The GNU licences are called by their own names where they are named at all |
| 3 | The words "offer", "on request", a number of years, a medium and a shipment do not occur |
| 4 | Every address is written out in full. "The project" has an address the first time it is named |
| 5 | The document is not made while a package that states no licence lacks its notice. It says which package |
| 6 | A part whose table would be empty is left out with its heading, except *Packages that state no licence*: there the document says "None." |

## `SOURCE.md`, in a release of the store

````markdown
# The source of the files in this release

This is release `{tag}` of the Enkrnett input store. It holds files of OpenWrt's {series}
series, unchanged: the Image Builders and SDKs of OpenWrt {release}, packages of that release's
targets, and packages of the series' feed as OpenWrt served them on {read_on} (UTC). It holds
their source as well. This document says where each part of that source is.

Enkrnett (https://github.com/nabbisen/enkrnett) built none of OpenWrt's files and changed
none. The two archives of OpenWrt's source tree were made from OpenWrt's repository, in the way
shown below. Every other file is as OpenWrt, or the author of the original source, published
it.

## Where the source is

Here, in this release. Every file of the release is named by its SHA-256, and `INDEX.tsv`
lists each one with its size and its file name.

| What | File name | SHA-256 |
|---|---|---|
| **The release's tree:** OpenWrt's source tree at the revision of OpenWrt {release}, commit `{release commit}` | `openwrt-{release commit}.tar` | `{sha256}` |
| **The feed's tree:** OpenWrt's source tree at the revision that bounds the feed's packages, commit `{bound commit}` | `openwrt-{bound commit}.tar` | `{sha256}` |
| OpenWrt's record of its build for {target}: the configuration | `config.buildinfo` | `{sha256}` |
| The same: the other feeds and their revisions | `feeds.buildinfo` | `{sha256}` |
| The same: the revision | `version.buildinfo` | `{sha256}` |

A tree holds the recipe of each package of the table below, in the directory the table names,
with `feeds/base/` read as `package/`. Beside a recipe lie the patches OpenWrt applies.

Where a package is built from an archive of original source, its recipe names that archive by
its SHA-256 (`PKG_HASH` or `PKG_MIRROR_HASH`), and the archive is in this release under that
number. The other packages are built from files of the tree itself; or from the kernel, whose
archive is named in the same way in `target/linux/generic/`; or from the compiler and the C
library, whose archives are named in `toolchain/`.

A tree archive can be made again from OpenWrt's repository and compared. The repository is
`{repository}`.

```
git -c tar.umask=0022 archive --format=tar --prefix=openwrt-<commit>/ <commit> | sha256sum
```

## How exact this is

OpenWrt records the revision that built the Image Builders, the SDKs and the packages of the
targets: `{target revision}`. The release's tree is that revision.

OpenWrt records no revision for a package of the feed. Each was built at the revision of the
feed's tree, or at an earlier one of the branch `{branch}`. When this release was made, the
version that each recipe states in the feed's tree was compared with the version of the package
here, and they were equal for every package. A recipe that was changed without a change of its
version would not have been noticed.

## Every package

| Package | Version | Recipe directory | Licence, as the package states it | Built at |
|---|---|---|---|---|
| {name} | `{version}` | `{origin}` | {licence, or "Not stated: see below"} | {"The release's tree" or "The feed's tree, or an earlier revision"} |

## The Image Builders and SDKs

Each is OpenWrt's own build output for its target at revision `{target revision}`. Its source
is the release's tree, and the archives that OpenWrt's build fetches for that tree under the
target's configuration. All of them are in this release.

| File name | SHA-256 | What it is |
|---|---|---|
| `{file}` | `{sha256}` | {Image Builder or SDK}, {target} |

## Packages that state no licence

Each of these packages is passed on under the notice printed with it. The notice is given in
full, as it stands in the source archive named with it.

### {package}

From `{member}` in `{archive file name}` (SHA-256 `{sha256}`):

```
{the notice}
```

## If something is missing or wrong

If a file named here is missing, or is not what this document says it is, tell the Enkrnett
project: https://github.com/nabbisen/enkrnett/issues. Nothing private is needed to do so.
````

## `source.md`, beside the images of a release of Enkrnett

The title and the opening are its own. *How exact this is*, *Every package* (the packages of
the released images only), *Packages that state no licence* and the last part are as above,
with "this release" of the store read as the store's release it names. The parts *Carried
patches* and *Enkrnett* stay as they are today, without the sentence of the offer.

````markdown
# The source of Enkrnett {version}

The firmware images of Enkrnett {version} contain Enkrnett itself and files of OpenWrt's
{series} series: packages of the targets of OpenWrt {release}, and packages of the series' feed
as OpenWrt served them on {read_on} (UTC). {"Enkrnett changes none of OpenWrt's files." or,
when the release carries patches: "Enkrnett changes OpenWrt's files only by the patches listed
under *Carried patches*."} This document says where the source of each is.

## Where the source is

| Of | Where |
|---|---|
| Enkrnett | https://github.com/nabbisen/enkrnett, tag `{version}`. Licence: Apache-2.0 (`LICENSE`, `NOTICE`) |
| The OpenWrt files | Release `{tag}` of the Enkrnett input store: {store address}. Its `SOURCE.md` names every file of the source, each under its SHA-256, beside the files the images were built from |
| The record | `lock/` of this release names every file the images were built from, and `lock/source.json` every file of their source, by SHA-256 |
````

## What the tool is given, and what it must refuse

| Given | Refused |
|---|---|
| The lock directory, with `source.json` and the notices | A package lock without `origin` or `read_on`; a missing `source.json`; a tree the package locks name that `source.json` lacks |
| For the store: the release's tag | A package whose `license` is `null` and that has no notice |
| For a release of Enkrnett: the version, and the store's address from the lock | A lock that names no store |
