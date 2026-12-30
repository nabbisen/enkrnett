# The document about the source

**Entry point.** [The folder's README](../README.md) ·
**Belongs to.** [implementation-handoff.md](./implementation-handoff.md), step 2a ·
**Design.** [RFC 018](../../../proposed/018-amendments-from-implementation.md) §1.9, *What the
project passes on* and *The source* (owner, D-26, D-27 and D-28).

The fixed words of the two documents that say where the source is: `SOURCE.md` in a release of
the input store, and `source.md` beside the images of a release of Enkrnett. One function makes
both. The words below are the architect's and are taken over as they stand; a slot in braces is
filled from the lock and the record of the source files. If a sentence turns out not to be true
of what the tool finds, stop and report: the sentence is corrected here first.

**Corrected 2026-12-29,** after the document was first read with the real record. The two trees
have names, and "first" and "second" are gone. The paragraph on recipes said that every recipe
of a tree has its archive in the release; that is true only of the packages the release holds,
and not all of those are built from an archive.

**Corrected 2026-12-30,** after both documents were read as a stranger reads them. Three
releases meet in them: OpenWrt's, the store's and Enkrnett's. "The release's tree" could be read
as any of them, so the trees are now named after what they are. A release's `source.md` used
the two names without saying what they name; it now names both trees itself. It gave the
store's address as the lock holds it, which is the first part of a file's address and answers
"not found" by itself; it now gives addresses of files. Rule 3 is said of the project's own
words: a notice is printed as it stands.

**Added 2026-12-30, before the first publication.** One notice ends its lines with a carriage
return and a line feed, as its file in the archive does, and the document printed them so: a
text with two kinds of line ending, and with control characters that came from somebody else's
file. Rule 8 is new, and one sentence of *Packages passed on under a notice* says what it does
to a notice.

**Changed 2026-12-30 by the owner's decision D-27.** A release of the store holds no Image
Builder and no SDK. The opening says what the release holds. The paragraph on archives says
that the archive OpenWrt's build fetches for a package is here, and that a recipe can name
others. The part on the Image Builders and SDKs became the part on what an image takes out of
the Image Builder. `source.md` names the kernel, and says where the two archives are named.

**Changed 2026-12-30 by the owner's decision D-28.** A package needs a notice when it states no
licence, and also when it installs a file among the firmware files. The part *Packages that
state no licence* is now *Packages passed on under a notice*, and says of each why it is there.
The table of every package points to it. And one sentence above that table of `SOURCE.md` says
which rows are no files of the release.

**Added 2026-12-30, after the second measurement.** The set holds the archive of the toolchain's
hardening headers. One sentence of *Where the source is* says what it is doing there.

## Rules for both

| # | Rule |
|---|---|
| 1 | A sentence claims only what the lock and the record show. Nothing is said about what licences the programs inside an archive carry beyond what each package states of itself |
| 2 | One spelling: "licence". The GNU licences are called by their own names where they are named at all |
| 3 | The project's own words do not contain "offer", "on request", a number of years, a medium or a shipment. A notice is printed as it stands, whatever its words: this rule is not applied to it |
| 4 | Every address is written out in full, and is one that answers: the address of a file or of a page. The store's address as the lock holds it is the first part of a file's address and is never written alone. "The project" has an address the first time it is named |
| 5 | The document is not made while a package that states no licence lacks its notice, or while a notice of `notices.json` lacks its file. It says which package |
| 6 | A part whose table would be empty is left out with its heading, except *Packages passed on under a notice*: there the document says "None." |
| 7 | "Release" alone is the release the document belongs to: the store's in `SOURCE.md`, Enkrnett's in `source.md`. Every other release is called by its name: "OpenWrt {release}", "release `{tag}` of the store" |
| 8 | The document is plain text: UTF-8, every line ended by a line feed, and no other control character or format character of Unicode (general categories Cc, Cf, Zl, Zp). A notice's line endings are written as the document's, a carriage return with a line feed becoming a line feed; nothing else of a notice is changed, and its file beside the lock stays byte for byte the archive's. The tool does not take such a character out: it refuses to write the document and names the line. What is printed comes from other people's files, and a person reads an unusual one first |

## `SOURCE.md`, in a release of the store

````markdown
# The source of the files in this release

This is release `{tag}` of the Enkrnett input store. It holds packages of OpenWrt's {series}
series, unchanged: packages of the targets of OpenWrt {release}, and packages of the series'
feed as OpenWrt served them on {read_on} (UTC). They are the packages that the firmware images
of Enkrnett are built with. It holds their source as well, and the source of what such an image
takes out of OpenWrt's Image Builder. This document says where each part of that source is.

Enkrnett (https://github.com/nabbisen/enkrnett) built none of OpenWrt's files and changed
none. The two archives of OpenWrt's source tree were made from OpenWrt's repository, in the way
shown below. Every other file is as OpenWrt, or the author of the original source, published
it.

## Where the source is

Here, in this release. Every file of the release is named by its SHA-256, and `INDEX.tsv`
lists each one with its size and its file name.

| What | File name | SHA-256 |
|---|---|---|
| **The tree of OpenWrt {release}:** OpenWrt's source tree at the revision of OpenWrt {release}, commit `{release commit}` | `openwrt-{release commit}.tar` | `{sha256}` |
| **The tree of the feed:** OpenWrt's source tree at the revision that bounds the feed's packages, commit `{bound commit}` | `openwrt-{bound commit}.tar` | `{sha256}` |
| OpenWrt's record of its build for {target}: the configuration | `config.buildinfo` | `{sha256}` |
| The same: the other feeds and their revisions | `feeds.buildinfo` | `{sha256}` |
| The same: the revision | `version.buildinfo` | `{sha256}` |

Each tree holds the recipe of each package of the table below, in the directory the table
names, with `feeds/base/` read as `package/`. Beside a recipe lie the patches OpenWrt applies.

Where a package is built from an archive of original source, the archive that OpenWrt's build
fetches for it is in this release, under the SHA-256 by which its recipe names it (`PKG_HASH`
or `PKG_MIRROR_HASH`). `INDEX.tsv` names, beside each archive, the recipe it was fetched for.
The other packages are built from files of the tree itself; or from the kernel, whose archive
is named in the same way in `target/linux/generic/`; or from the compiler and the C library,
whose archives are named in `toolchain/`. The headers of `toolchain/fortify-headers` are
compiled into programs that are built with them, and their archive is here too. A recipe can
name further archives, for packages that are not in the table below. Those are not in this
release.

A tree archive can be made again from OpenWrt's repository and compared. The repository is
`{repository}`.

```
git -c tar.umask=0022 archive --format=tar --prefix=openwrt-<commit>/ <commit> | sha256sum
```

## How exact this is

OpenWrt records the revision that built the packages of the targets and what is inside an
Image Builder: `{target revision}`. The tree of OpenWrt {release} is that revision.

OpenWrt records no revision for a package of the feed. Each was built at the revision of the
tree of the feed, or at an earlier one of the branch `{branch}`. When this release was made,
the version of each package of the feed was compared with the version that its recipe states in
the tree of the feed, and the two were equal for every package. A recipe that was changed
without a change of its version would not have been noticed.

## Every package

The packages {names of the packages inside the Image Builder, each in backticks} are in this
table for their source. They are not files of this release: an image takes them out of
OpenWrt's Image Builder, as the next part says.

| Package | Version | Recipe directory | Licence, as the package states it | Built at |
|---|---|---|---|---|
| {name} | `{version}` | `{origin}` | {licence; or "Not stated: see the notice below"; or, for a package with a notice that states one, the licence and "; see also the notice below"} | {"The tree of OpenWrt {release}" or "The tree of the feed, or an earlier revision"} |

## What an image takes out of OpenWrt's Image Builder

Enkrnett builds its images with OpenWrt's Image Builder, and its own package with OpenWrt's
SDK. Those archives are not in this release: Enkrnett does not pass them on. Its lock names
each by its address at OpenWrt and its SHA-256 (`openwrt/lock/inputs.json` in
https://github.com/nabbisen/enkrnett).

An image takes the following out of the Image Builder. None of it is a file of this release.
Its source is here, like that of every package.

| What | Recipe directory | Source |
|---|---|---|
| The kernel of the image | `target/linux` | The tree of OpenWrt {release}, and the kernel's archive |
| The package `{name}` `{version}` | `{origin}` | As for every package: the table above |
| In an image of `{profile}`: {what} | `{recipe}` | The tree of OpenWrt {release}, and the archive that OpenWrt's build fetches for this recipe |

## Packages passed on under a notice

Each of these packages is passed on under the notice printed with it. The notice is given in
full, as it stands in the source archive named with it. Its line endings are written as those
of this document.

### {package}

{One sentence, by the notice's `reason`. `states-none`: "This package states no licence."
`firmware`: "This package states the licence of its driver, {licence}. The firmware in it has
conditions of its own, which are these. The archive holds that firmware in binary form only."
`as-stated`: "This package installs a file among the firmware files. The file is under the
licence the package states, {licence}, which is this."}

From `{member}` in `{archive file name}` (SHA-256 `{sha256}`):

```
{the notice}
```

## If something is missing or wrong

If a file named here is missing, or is not what this document says it is, tell the Enkrnett
project: https://github.com/nabbisen/enkrnett/issues. Nothing private is needed to do so.
````

## `source.md`, beside the images of a release of Enkrnett

The title, the opening and *Where the source is* are its own. *How exact this is*, *Every
package* (the packages of the released images only), *What an image takes out of OpenWrt's
Image Builder* (the rows of the released images only), *Packages passed on under a notice* and
the last part are as above, with these changes. The parts *Carried patches* and *Enkrnett* stay as
they are today, without the sentence of the offer.

| `SOURCE.md` says | `source.md` says |
|---|---|
| "When this release was made" | "When release `{tag}` of the store was made" |
| The sentence above the table of every package | Nothing: the images contain those packages |
| "Those archives are not in this release: Enkrnett does not pass them on." | "Those archives are not in the store: Enkrnett does not pass them on." |
| "None of it is a file of this release. Its source is here, like that of every package." | "Its source is in the store, like that of every package." |

Its table names the two trees, because the parts below it use their names, and gives each
address whole: `{store address}` is the address the lock holds, and a file of the store is at
that address, a stroke and the file's SHA-256, the two named files at their names. Where every
file's address is meant, it is said in words: the store's address with a stroke after it is an
address too, in a page that makes links, and answers "not found" (corrected 2026-12-30, found
by the development team).

````markdown
# The source of Enkrnett {version}

The firmware images of Enkrnett {version} contain Enkrnett itself and files of OpenWrt's
{series} series: the kernel and packages of the targets of OpenWrt {release}, and packages of
the series' feed as OpenWrt served them on {read_on} (UTC). {"Enkrnett changes none of OpenWrt's files." or,
when the release carries patches: "Enkrnett changes OpenWrt's files only by the patches listed
under *Carried patches*."} This document says where the source of each is.

## Where the source is

| Of | Where |
|---|---|
| Enkrnett | https://github.com/nabbisen/enkrnett, tag `{version}`. Licence: Apache-2.0 (`LICENSE`, `NOTICE`) |
| The OpenWrt files | Release `{tag}` of the Enkrnett input store. Its document names every file of the source, each under its SHA-256, beside the packages the images were built from: {store address}/SOURCE.md |
| **The tree of OpenWrt {release}:** OpenWrt's source tree at the revision of OpenWrt {release}, commit `{release commit}` | In that release of the store: {store address}/{sha256} |
| **The tree of the feed:** OpenWrt's source tree at the revision that bounds the feed's packages, commit `{bound commit}` | In that release of the store: {store address}/{sha256} |
| The record | `lock/` of this release names every file the images were built from, and `lock/source.json` every file of their source, by SHA-256. Each package and each file of the source has the address of the store's document above, with its SHA-256 in the place of `SOURCE.md`. OpenWrt's Image Builder and SDK are not in the store: `lock/inputs.json` gives the address of each at OpenWrt |
````

## What the tool is given, and what it must refuse

| Given | Refused |
|---|---|
| The lock directory, with `source.json`, `image-parts.json` and the notices | A package lock without `origin` or `read_on`; a missing `source.json`; a tree the package locks name that `source.json` lacks; an archive of `source.json` that names no recipe it was fetched for; a profile without an entry in `image-parts.json` |
| Whatever the lock and the notices give to be printed | A document that would hold a control character other than the line feed, or a format character of Unicode, after the line endings of the notices are written as the document's (rule 8). The refusal names the line |
| For the store: the release's tag | A package whose `license` is `null` and that has no notice; a notice without `reason`, or with a word that is none of the three |
| For a release of Enkrnett: the version, and the store's address from the lock | A lock that names no store. A lock directory without `patches/`: an assembled release has one, empty when nothing is carried, and without it the document would say that nothing of OpenWrt's is changed |
