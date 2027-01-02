# Work package 013 / input-store — implementation handoff

**RFC.** [`013-build-release-update`](../../../accepted/013-build-release-update.md),
ENK-BUILD-008; the design is the owner's decisions D-25 and D-26 of 2026-12-29 and D-27 and
D-28 of 2026-12-30, written down in [RFC 018](../../../proposed/018-amendments-from-implementation.md) §1.9. Read §1.9 first:
this package says how, that section says what and why.
**For release.** 0.3.1. It is the first package of all: it repairs the trunk.
**Written against.** Commit `cd1089f` for code (no code or test has changed since). Line numbers
below are of that commit.
**Revised.** 2026-12-29, after the development team's questions on it and before any work: the
order of the steps on the trunk, `publish`, where the tests run, the caches of CI, and the
details the tables below now carry. Again the same day, after the review of steps 1 and 2: the
branch is proven by both workflows before it reaches `main`; what the relock does with a
package of another feed. And after the owner's decision D-26: the store holds the source of its
files and the project makes no written offer; step 2a is new, and the rows of step 2 about the
offer are gone.
**Revised 2026-12-30,** after the owner's decision D-27, which came of the reading of the first
source set: the public store holds the packages and their source, and not OpenWrt's Image
Builder and SDK. Changed by it: the table of section 1 and the three kinds of file below it;
what `check`, `index` and `publish` cover, and the source tool, which fetches for the locked
packages only (step 2a, built again, measured first); how a build reads the two archives
(step 3); the checks of steps 4 and 5. Steps 1 and 2 stand as they were accepted. And after
D-28 of the same day: a package that installs a file among the firmware files needs a notice
as one that states no licence does; four more notices (step 2a). And after the team's
measurement of the same day, which showed a sentence of this package to be wrong: what a recipe
fetches beside its own source is recorded and held only for a locked package; the hardening
headers of the toolchain are part of the source (step 2a). And before the first publication:
what people read is plain text, whatever a file of somebody else holds (step 2a; step 4). And
after the branch's workflows met a slow host at OpenWrt (2026-12-31): a transfer that breaks off
is continued, and the step that fetches has a time limit of its own (step 3). And after the
owner's decisions D-29 and D-30 of 2027-01-01: what CI keeps between runs, and what it keeps of
a build (step 6).
**Size.** L, in seven steps, with one hand-over in the middle that is not the team's.
**Report.** [report-template.md](./report-template.md). **Accepted when.**
[acceptance-qa-checklist.md](./acceptance-qa-checklist.md).

## 1. Why

The `images` job of `ci` fails since 2026-12-28 on a lock nobody changed. OpenWrt has one
package feed for a whole series, and it moves: 50 of the 317 package files the lock names are
gone from it, and one has other bytes under the same name and version
(`docs/src/contributors/upstream-watch.md`, the entries of 2026-12-28 and 2026-12-29).

The build was meant to read the project's own copy (ENK-BUILD-008). It never did:
`ENKRNETT_MIRROR` was an option, and unset. The copy is now built, and built differently from
what the accepted text describes.

| Was | Becomes |
|---|---|
| A *mirror*: the same tree under the same paths, in a second place | An **input store**: given a SHA-256, it returns the bytes that have it. `<store>/<64 hexadecimal digits>`, and nothing else |
| Packages, and nothing that says what they were built from | The packages, and their source beside them |
| An option, with the live tree as the default | The only place a build reads a package from. No fallback |
| The Image Builders and SDKs, read from OpenWrt by address and hash | The same. They are OpenWrt's tools: the project uses them and does not pass them on (D-27). The offline place keeps them |
| A cache in CI that could stand in for the source | No cache of a package in CI: every run reads the store itself. The Image Builders and SDKs are kept by their hash (step 6, D-30) |
| The lock's source record: the revision of the point release's tag, for every package | What each package states of itself, and the branch as it was on the day the feed was read |
| A written offer to send the source to whoever asks, for three years | The source itself, in the store beside the packages, and a document that says where each part is |

**Three kinds of file.** The words are used in this sense from here on.

| Kind | Named in | A build reads it | In the public store | In a whole store |
|---|---|---|---|---|
| A **package** | `openwrt/lock/packages/*.json` | From the store | Yes | Yes |
| A **build archive**: an Image Builder or an SDK | `openwrt/lock/inputs.json` | From OpenWrt, at the address the lock names | No | Yes |
| A **source file** | `openwrt/lock/source.json` (step 2a) | Never | Yes | Yes |

The **public files** are the packages and the source files: what the project passes on. A
**whole store** holds the build archives as well. The relock fills one, the offline place is
one, and a build can be pointed at one (step 3).

**What must not change.** No `name`, `version` or `sha256` of any entry of any lock. The device
daemon's bytes: the `mips` job's figure stays 300 KiB and its hash stays the same from step to
step. If a step changes either, stop and report.

**The trunk during this package.** The lock files change on the trunk once, in one push, and
only after the store is public (ENK-BUILD-014). Until then the trunk stays as it is.

| Work | Where | `ci` afterwards | `vm` afterwards |
|---|---|---|---|
| Step 1 | `main` | `images` red for the known cause; every other job green, the new job included | Green |
| Steps 2, 2a and 3 | A local branch. They cannot be made in steps that each leave the trunk working: a change of the lock files alone would cost `vm` its cache, and with it the last green workflow | — | — |
| The hand-over | The branch, as it stands after step 2a | — | — |
| The branch proven | The branch, pushed once the store is public and its address is in the lock | Green, on a pull request | Green, started by hand on the branch |
| Steps 2, 2a and 3, brought to `main` in one push | `main` | Green | Green |
| Steps 4 and 5 | `main` | Green | Green |

When `main` has moved under the branch, rebase the branch.

## 2. The steps

### Step 1 — The store tool

One script (suggested: `openwrt/store.sh`). It sources `openwrt/lib.sh` and nothing else.

A **store** is either a directory, or an `https://` address. In both, the file with SHA-256
`H` is at `<store>/H`, `H` in lower case. "The lock" below means every archive of
`openwrt/lock/inputs.json` and every package of `openwrt/lock/packages/*.json`.

| Command | Does | Never |
|---|---|---|
| `add STORE-DIR FILE…` | Copies each file to `STORE-DIR/<its SHA-256>`. A file already there with the same bytes is left alone | Overwrites. A file at that name with other bytes is an error that names it: the store is damaged |
| `check STORE` | For every hash of the lock: the store answers, and what it returns has that hash. Prints each failure with the hash and the file name the lock gives it. Exit status 0 only when there is none. For an address it always fetches; it takes nothing from a local cache | Stops at the first failure; passes on a file it could not read |
| `index STORE-DIR` | Prints one line for every hash of the lock and every place the lock says it was read from: hash, size (of the file in `STORE-DIR`), file name, where it was read from. A place that two locks name is printed once. Sorted by hash, then by place; no time, no host path. A hash that `STORE-DIR` lacks is an error | — |

A fetch from an address is tried again a few times when the transfer fails. A file with the
wrong hash is never tried again into being accepted: it is an error at once.

**Tests.** A script under a new folder, `tests/build/` (suggested: `tests/build/store.sh`), and
a new job `tools` in `ci.yml` that runs every script of that folder. It needs no network. The
test makes a store directory of three small files and a lock that names them (`lib.sh` honours
`ROOT`). `check` passes; with one file removed it fails and names the hash; with one byte
changed it fails and names the hash; with two files wrong it names both; `add` of other bytes
under an existing name fails and leaves the file as it was; `index` gives the same bytes twice.
`tests/traceability.py` gains the folder in `TEST_GLOBS`, and `tests/README.md` a row.

After this step the three existing locks pass `check` against a directory filled from the files
the architect points you to. The first store holds **318 files**: the 317 package paths of the
locks are 312 different contents, and the lock of 0.3.0 names six archives. The sixth, the SDK
of `ramips/mt76x8`, is read by no script, but it is named, so the store holds it
(ENK-BUILD-013).

*Changed by D-27, in step 2a:* `check` and `index` cover the public files, and `check --whole`
the build archives as well. The directory of 318 files is a whole store.

### Step 2 — The lock's record, and `publish`

On the local branch.

**The record.** The three files `openwrt/lock/packages/*.json` gain fields.

| Field | Where | Content | Read from |
|---|---|---|---|
| `origin` | Every entry of `packages` and of `from_image_builder` | The directory of the package's recipe, as the package states it (for example `feeds/base/libs/libubox`) | The package file itself, with the `apk` of the pinned Image Builder (`apk adbdump`); for the three of `from_image_builder`, the files inside the unpacked archive |
| `license` | The same | As the package states it. Where a package states none, the field is `null`; nothing is invented | The same |
| `read_on` | The head of the file | The day the feed was read, in UTC. For the three existing locks: **2026-11-26** (their files were fetched between 22:56 and 23:01 UTC that day; the commit, `63c3dac`, followed) | — |
| `source` | The head of the file, replacing the present block | `branch` (`openwrt-25.12`); `target_revision`, the revision of the point release, which is right for the archives, for every file read from `targets/…` and for the three of `from_image_builder`; `feed_revision_not_later_than`, which bounds every file read from `packages/…`; `feeds`, only those a locked file comes from (none today: the list is empty) | See below |

`feed_revision_not_later_than` is the last commit of the branch whose committer date is not
after the end of `read_on`, UTC. On a branch without merges the head on that day is that commit
or one of its ancestors, so every package of the feed was built from it or from something
before it. For cross-checking only, as OpenWrt's repository on GitHub gave it on 2026-12-29:
`b96479146011e778e634a4fb6dd27d1573aead4a`, committed 2026-11-25T10:55:00+01:00. The
repository is the source, not this line; if they differ, stop and report. A history-only clone
of the branch is about 1 MB.

Three packages of `x86_64_generic` state no licence (`bnx2-firmware`, `i915-firmware-dmc`,
`r8169-firmware`). They stay in this lock, with `null`. The report lists them. Step 2a gives
each its notice.

**The document about the source.** This step first rewrote `source-offer.md` of
`openwrt/release-assemble.sh` to the new record, as a written offer, and made the store's copy
from the same function (commits `fd836eb`, `e3d5b5e`). The owner's decision D-26 replaced the
offer before anything was published. What the document is now is said in step 2a; of this
step's work the one function and the table of every package stay.

**`publish`.** `store.sh publish STORE-DIR REPOSITORY TAG [--resume]`, with `gh`.

| # | Does |
|---|---|
| 1 | Runs `check STORE-DIR`. Refuses when a published release or a git tag named `TAG` exists in `REPOSITORY`. Refuses when a draft named `TAG` exists, unless `--resume` is given |
| 2 | Creates the release `TAG` as a **draft**. Uploads every public file (section 1) as an asset named by its hash, one after the other and not faster than the host allows (below). Then `INDEX.tsv` (the output of `index`) and `SOURCE.md`, last |
| 3 | With `--resume`, in a draft: an asset that is complete and whose name is the hash of a public file stays. An asset that is incomplete, or whose bytes do not have the hash it is named by, is removed and uploaded again. The two named files are always made again. An asset that is none of these stops the run, which names it |
| 4 | Downloads every asset of the draft and checks it against the lock |
| 5 | Only then publishes the release, asking the host not to mark it as latest, and prints the address that goes into the lock: `https://github.com/REPOSITORY/releases/download/TAG`. The host shows the newest published release as the latest when none is marked (seen at the first publication); with one release for each lock that is the newest lock's, and no lock reads "latest" |
| 6 | When the host refuses (an answer of the 400s: a limit, a right that is missing, a name that is taken), it stops at once with the draft as it is, prints what the host said, and says that `--resume` goes on. It never sends a refused request again by itself |
| 7 | When an upload fails by the host's or the connection's fault (an answer of the 500s, or none), it removes what that try left in the draft under the file's name, whatever its state, waits, and tries again: three tries in all, then it stops as in row 6 |
| 8 | When the request that publishes fails in that way, the tool does not know whether the release is published. It reads the release and says what is true: published, with the address, ending well; or still a draft, with `--resume`. It never says "nothing is published" of a release it has not read (added 2026-12-30) |

It never touches a published release, and removes nothing but a wrong or incomplete asset of a
draft. It never sends a build archive: before it creates anything it stops when a file it is
about to send has the hash of one, and an asset of a draft that has such a name stops the run
like any asset it does not know (D-27).

**How fast.** The host documents two limits on requests that create content: "in general" 80 a
minute and 500 an hour, counted for the account and not for the tool, and subject to change. It
does not say whether the upload of an asset is such a request. The tool takes it as one, and
puts at least 8 seconds between the start of one request that creates or removes something and
the start of the next: at most 450 an hour, in one run or over several. A publication of some
370 files then takes about an hour. That is the price of a run that does not
depend on a limit nobody can read off, and nobody waits for a publication. A lock of more than
500 files could not be published in one run at any other pace.

*Added 2026-12-30, after the rehearsal: row 7, row 6 said of every refusal, and the pace. One
upload in 142 was answered with HTTP 502 there, and the team found the limit of 500 an hour in
the host's documentation.*

**Shown once by hand,** at the end of this step, whole: `publish` of the three small files of
step 1's test to a scratch repository; a second run that is refused; a run that was interrupted
and went on with `--resume`; and, after the whole run, one attempt to add a file to the
published release and one to delete a file of it. The scratch repository is made for you, with
the owner's consent, and with immutable releases switched on; you are told its name. You do not
create it, change its settings or delete it: the report says when it may be deleted.
Report what the host did where this text only expects it: whether a draft makes a git tag,
whether a draft's assets can be downloaded, whether the published release can still be changed.

**No lock entry changed.** Show, in the report, a comparison of the three files before and
after, entry by entry: `name`, `version`, `path`, `sha256`.

### Step 2a — The source of what the project passes on

On the local branch, directly after step 2; step 3 is rebased onto it. The design is RFC 018
§1.9, *What the project passes on* and *The source*: the store holds the packages and the
source of every program of OpenWrt that the project passes on, by hash, and the project makes
no written offer. Nothing of a lock entry changes in this step either.

**Built once already.** This step was first built to the rule that the store holds the build
archives too, and that their source is everything OpenWrt's build fetches for a target. That
work was right by its text, and was read as such on 2026-12-30. The owner's decision D-27
changed the rule before anything was published.

| Stays as built | Built again |
|---|---|
| The trees and the targets' records (rows 1 and 2 of the tool) | Which archives the tool fetches, and under which configuration (rows 3 and 4) |
| The notices, their record and their check | What the record says of an archive |
| The function of the document, and `publish` | What `check`, `index` and `publish` cover |
| Every test of these | The words of the document that changed; the record of what an image takes |

**What the commands cover.**

| Command | Covers |
|---|---|
| `check STORE`, `index STORE-DIR`, `publish` | The public files (section 1): the packages and the source files, with no option to leave either out |
| `check --whole STORE` | The public files and the build archives |

A build still fetches only what it reads.

In the output of `index`, the fourth field of a source file is: for a tree, OpenWrt's
repository and the commit; for a target's record, its `read_from`; for a source archive, the
commit of the tree and the recipe directory that fetched it, one line for each.

**What the source is of.** Every program of OpenWrt that the project passes on, in the store or
in an image, and nothing else.

| Of | The recipes whose archives are fetched |
|---|---|
| Every locked package | Its `origin`, in the tree it was built at: the tree of the release for a file read from `targets/…`, the tree of the feed for a file read from `packages/…` |
| The three packages of `from_image_builder` | Their `origin`, in the tree of the release |
| The kernel of an image, and every package built from the kernel's own source | `target/linux`, in the tree of the release, for each target |
| `libc` and the other packages of `package/libs/toolchain`, a recipe with no archive of its own; and every program, into which these are compiled or linked | The parts of the toolchain whose code ends in a program: `toolchain/gcc/final`, `toolchain/musl` and `toolchain/fortify-headers`, in the tree of the release. Not the others: the linker and the assembler put no code of their own into a program |
| What else an image takes out of the Image Builder | The recipe directories recorded for the profile (next) |

**What else an image takes.** `openwrt/lock/image-parts.json`, written by hand from a reading,
as `notices.json` is: for each profile of the lock, `parts`, the programs that its image
contains and that are neither the kernel nor a package, each with `recipe` (its recipe
directory, in the form of `origin`) and `what` (a few words for the document); and `read_at`,
the revision of OpenWrt whose image recipe was read. The architect has
read the recipes of the three profiles at the release's revision.

| Profile | Its image takes, besides the kernel and packages | `parts` |
|---|---|---|
| `elecom_wrc-1167gst2` | Nothing. The kernel with its loader, and the root file system; the factory image adds a header | `[]` |
| `buffalo_wcr-1166ds` | Nothing. Kernel and root file system in one container; the factory image is the same, encoded | `[]` |
| `x86_64_generic` | GRUB's boot images, out of `staging_dir/…/image/grub2` of the Image Builder | One: `recipe` `feeds/base/boot/grub2`, `what` "GRUB's boot images" |

The tool refuses a lock with a profile that has no entry: an empty list is an answer, a missing
one is not. Whoever adds a profile reads its image recipe for what it takes out of the Image
Builder's `staging_dir`, and the architect reads it again. A device's boot loader is where a
file without a licence was found (RFC 018 §1.9).

**What people read is plain text.** `SOURCE.md`, a release's `source.md` and `INDEX.tsv` are
read by people, often in a terminal, and parts of them come from files the project did not
write: a notice out of an archive, a name or a licence out of OpenWrt's index. A control
character in such a text can hide or change what a terminal shows.

| | |
|---|---|
| The documents | Rule 8 of [source-document.md](./source-document.md): line feeds only, no other control character, no format character of Unicode. A notice's line endings are written as the document's; the tool refuses everything else of that kind and names the line |
| `INDEX.tsv` | The same, with the tab between its four fields and nowhere else. The store tool refuses a file name or a place of the lock that holds a tab, a line ending or any other such character, in every command: the field is looked at where the lock is read, while it is still one |
| The notice files | Unchanged: byte for byte the archive's member, and checked against it as before. Only what is printed is plain |
| Never | Taking such a character out without a word, a carriage return before a line feed in a notice excepted, which the document says of itself |

Found before the first publication: the notice of `i915-firmware-dmc` ends its 39 lines with a
carriage return and a line feed, as Intel's file does. Nothing else in the documents of the
present lock is touched by the rule.

**What a recipe fetches beside its own source.** OpenWrt's download of a recipe fetches the
recipe's own source, which OpenWrt's metadata of the tree states for it. A few recipes fetch
more, for single packages of theirs, and they do so whatever is selected. Such a file is the
source of those packages and of no other.

| | |
|---|---|
| The record | `openwrt/lock/further-downloads.json`, written by hand from a reading of the recipe, as `image-parts.json` is. For each file: `recipe`, `file`, `sha256`, `for` (every package of the recipe whose rules read the file, under any configuration), `read_at` (the revision of the recipe that was read) |
| Who reads | The architect reads the recipe; the team writes the file from that reading. Which packages a file is for is a fact of the recipe that anyone can read there. Nothing is said in it of a licence |
| The tool | A file that a recipe's download leaves and that is not the recipe's stated source needs an entry with that recipe, name and SHA-256: without one the tool stops and names the file. With one: when a package of `for` is locked, the file is a source archive like any other; when none is, it is not added to the store and not written into `source.json`, and the run says so |
| Also stops the tool | An entry whose file no download left; a name in `for` that is no package of that recipe in OpenWrt's metadata. A record that has gone stale is read again, not passed over |
| Not for | `target/linux` and the recipes under `toolchain/`: they are no packages, OpenWrt's metadata states no source for them, and what their download leaves is their source |
| In a release | `release-assemble.sh` puts it into the release's `lock/` with the other records of the lock: whoever holds a release can see why an archive that a recipe names is not among its source |

Today, read at the release's revision (`package/kernel/mac80211/broadcom.mk`):

| `file` | `sha256` | `recipe` | `for` | Read where |
|---|---|---|---|---|
| `broadcom-wl-4.150.10.5.tar.bz2` | `a9f4e276a4d8d3a1cd0f2eb87080ae89b77f0a7140f06d4e9e2135fc44fdd533` | `feeds/base/kernel/mac80211` | `kmod-b43` | The download `b43`; unpacked only in the install rule of `kmod-b43` |
| `broadcom-wl-5.100.138.tar.bz2` | `f1e7067aac5b62b67b8b6e4c517990277804339ac16065eb13c731ff909ae46f` | `feeds/base/kernel/mac80211` | `kmod-brcmsmac`, `kmod-b43` | The download `brcmsmac`, unpacked only in the install rule of `kmod-brcmsmac`; and the download `b43` names the same file when `kmod-b43` is selected with its default firmware |

Neither package is locked, so neither archive is held.

**Measure first.** Make the set once, into a scratch directory, before anything is written to
last. Put the figures in the report (*The source set*), with every archive and the recipes that
fetched it, and hand them to the architect. Nothing is published before the architect has read
each archive for what it is: the first set was checked by number and hash only, and an archive
without any licence was found late. Go on with the rest of the step meanwhile, unless one of
these is met. Then stop and report.

| Stop when | Why |
|---|---|
| The public files and the two documents number more than 1000, or one file is 2 GiB or larger | The host's limits for one release |
| The version a recipe states in the bound's tree differs from the version of a locked package of the feed | That tree is then not the package's source; which revision is, gets decided with the package at hand |
| A fetched archive for which the recipe it was fetched for gives no SHA-256 | It was not checked against anything |
| `version.buildinfo` of a target does not state the lock's `target_revision`, or that short form abbreviates no commit of the branch, or more than one | The first tree would not be the right one |
| The configuration cannot be made to select the lock's packages and no others | The set would again be more than the source |
| A recipe's download leaves a file that is not the recipe's stated source and has no entry in `further-downloads.json` | Nobody has read what it is the source of |

Measured by the team on 2026-12-30: 49 archives, 368 public files, 1.15 GB; the configuration
selected the lock's packages and no others; of the four archives of the first set that were
expected to be absent, three were, and `broadcom-wl-5.100.138.tar.bz2` was not. With the record
of further downloads and the hardening headers the set is expected to be: 48 archives (the two
Broadcom archives out, `fortify-headers-1.1.tar.zst` in), 367 public files. The report says
whether it is.

**The record.** `openwrt/lock/source.json`, written by the tool and never by hand.

| Part | Content |
|---|---|
| `repository` | The address of OpenWrt's repository the trees were read from |
| `trees` | One entry for each revision the package locks name (`target_revision`, `feed_revision_not_later_than`): `commit`, the whole commit id; `file`, `openwrt-<commit>.tar`; `sha256` |
| `targets` | For each target of `inputs.json`: OpenWrt's three records of its build (`config.buildinfo`, `feeds.buildinfo`, `version.buildinfo`), each with `file`, `sha256` and `read_from` |
| `archives` | Every source archive: `file`, as the recipe names it; `sha256`; `fetched_for`, each tree (its commit) and recipe directory whose download fetched it. Sorted by file name; a file that several recipes fetch is one entry |

**The tool.** One script (suggested: `openwrt/lock-source.sh`). A person runs it; no build and
no workflow does. With the relock it is the only thing that reads OpenWrt's repository and the
places its recipes name (ENK-BUILD-014).

| # | Does |
|---|---|
| 1 | **The trees.** Fetches each commit from OpenWrt's repository and writes it with `git -c tar.umask=0022 archive --format=tar --prefix=openwrt-<commit>/ <commit>`. Made twice, the bytes are the same: show it. (Tried by the architect with the two commits of the present lock: about 64 MB each) |
| 2 | **The targets' records.** Fetches the three files of each target from the release's download tree and checks `version.buildinfo` against the lock |
| 3 | **The configuration.** In each tree, unpacked, for each target: a configuration made by the tool, which selects the target, the lock's profiles of that target and the packages the lock names for them, and no other package. After OpenWrt's own completion of it, the tool compares what is selected with the lock, and stops at a package the lock does not name. It is **not** OpenWrt's `config.buildinfo`: that one selects every package there is, and under it a recipe fetches archives for packages the lock does not hold. `config.buildinfo` stays in the record, as how OpenWrt built the files |
| 4 | **The archives.** For each recipe of the table *What the source is of*: for a package of the feed, first the comparison of versions, in the form the package file carries, as OpenWrt's own metadata of the tree gives it; then OpenWrt's own download of that one recipe, into a download directory that is empty before it, with its exit status checked. The recipe's stated source is a source archive of that recipe, and the record says so; any other file it leaves goes by the record of further downloads. There is no download of everything. A few programs of the host are compiled first (`flock`, `zstd` and what they need, and what the configuration step builds); nothing for a target |
| 5 | **The notices.** For every locked package that needs a notice (below): it has an entry in `notices.json`. For every entry: the archive it names is in the record, and the notice file is byte for byte the named files of that archive. Stops otherwise, naming the package |
| 6 | Adds every file to the store directory with `store.sh add` and writes `source.json`. A second run over the same lock writes the same file |

The first tool ran OpenWrt's download of everything, and the team found that it joins four
steps so that only the last one's exit status is left: a run ended well with an archive of
152 MB missing. That download is not used any more. Its lesson stays in row 4: every download
is checked by its own exit status, and an archive counts only with the SHA-256 its recipe gives.

*Corrected 2026-12-30.* This paragraph said that the recipe of the wireless stack does not
fetch another maker's firmware under the configuration of row 3. The architect had read that
recipe wrongly: only the choice of the firmware's version depends on what is selected, the
download does not. The team's measurement showed it, and the record of further downloads above
is what follows from it. Do not take an archive because a recipe names it, and do not take one
only because a download left it: the recipe's stated source, and beside it what the record
says is for a locked package.

OpenWrt's build checks each archive against the SHA-256 of its recipe as it fetches. Do not
replace that check by one of your own, and do not fetch an archive in any other way.

**The notices.** Some packages are passed on under a notice, and the notice has to go with
them (RFC 018 §1.9, owner's decisions D-26 and D-28).

| | |
|---|---|
| Which packages | One that states no licence (`license` is `null`). One that installs a file or a link under `/lib/firmware`, whatever licence it states: read from the package file's own list, with the `apk` of the pinned Image Builder, as `origin` was read in step 2. A directory there alone is not a file. No other case, and no exception to these two |
| Who finds them | The tool of this step and the relock (step 4), each by itself. Neither judges anything: it stops at a package that needs a notice and has none, and names it |
| The text | `openwrt/lock/notices/<package>.txt`: the notice, word for word, as it stands in the source archive the package was built from. Nothing added, nothing left out |
| Where it was read | `openwrt/lock/notices.json`: for each package the `archive` (its SHA-256, as in `source.json`), the `members` (the files in it that the text is, in order), `read_on`, the day of the decision, and `reason`, one of the three words below |
| Who decides | The owner, on the architect's reading of the conditions: that the package may be passed on, and which files of the archive are its notice. No tool decides either, and neither does the team |
| Who writes | The team, from that decision: the named files are taken out of the archive by a command, unchanged, and `notices.json` is written from the decision. The tool then compares them byte for byte, so nothing rests on the copying |
| When the answer is no | The package is not to be in the lock. Stop and report |
| Today | Seven, in the table below |

| Package | Image | `reason` | The notice | Decided |
|---|---|---|---|---|
| `bnx2-firmware`, `i915-firmware-dmc`, `r8169-firmware` | x86 | `states-none` | Of the collection `linux-firmware` in the version the lock names. Its file `WHENCE` says which licence file belongs to which firmware file; the report quotes the lines that were followed | 2026-12-29 |
| `kmod-mt7615-firmware` | WRC-1167GST2 | `firmware` | `firmware/LICENSE` of the archive `mt76-2026.03.19~39c960c3.tar.zst` (SHA-256 `7a9f8ea21eee5324e6638ace627dd305b3650ae6ca86109317d9ee83702140eb`); the file's own SHA-256 is `77c0eb6b7915fdb17b328c1eff3d2074bff2025e88603ac59e01ffc07ba0b541` | 2026-12-30 |
| `kmod-mt7603`, `kmod-mt76x2-common` | WCR-1166DS | `firmware` | The same file. Each package has its own copy under its own name | 2026-12-30 |
| `wireless-regdb` | All three | `as-stated` | `LICENSE` of the archive `wireless-regdb-2026.09.03.tar.xz` (SHA-256 `b22e0901227b820cd1c280abe681a15b773a5103a5e10dc442e94ebb34cbf58d`); the file's own SHA-256 is `678b0df753c86198fc496d1f1033429bbd57f101472132ee7eaaf9f5e0a7fae1` | 2026-12-30 |

| `reason` | Means | The document says |
|---|---|---|
| `states-none` | The package states no licence | See the fixed words |
| `firmware` | The package states a licence, its driver's, and carries firmware that has conditions of its own | The same |
| `as-stated` | The file among the firmware files is under the licence the package states; the notice is that licence | The same |

The archive of each new notice has to be in the record of the source, or the tool stops: both
are the source of locked packages, so the measurement will show them. If the set that is
measured differs in a package that installs under `/lib/firmware` from the seven named here,
stop and report: the architect opened the package files of the present lock and found these.

**The document.** [source-document.md](./source-document.md) has its fixed words, for the store
and for a release. `SOURCE-OFFER.md` becomes `SOURCE.md`; a release's `source-offer.md` becomes
`source.md`; the script is named for what it makes. The sentence about an SDK's `LICENSES/`
directory goes: it was the architect's and is not true (that directory holds the licences of
OpenWrt's build system, not of the programs in the archive). With D-27 the words changed where
they spoke of the Image Builders and SDKs and of the archives a recipe names; the document's
file says where.

A release's `source.md` names the store as the place of the source, so it is refused for a lock
that names no store, and `release-assemble.sh` with it. No lock names one before step 3. That
is right for a branch that reaches `main` only together with step 3; the tests of this step
give the function a lock that names a store.

**`publish`,** besides the new name of the document: before it creates anything it counts the
public files and refuses more than 998, or a file of 2 GiB or more, saying which limit.
It keeps the pace and tries a failed upload again, as rows 6 and 7 of its table in step 2 say.

**Tests,** under `tests/build/`, without a network: the document from a lock with a record and
a notice; the refusal without the notice, naming the package, for a package that states no
licence and for one that states one and installs a file under `/lib/firmware`; no refusal for a
package with only a directory there; the refusal when the notice file
differs from the archive's member by one byte; the refusal of `publish` at the limit; `check`
failing on a missing source file as on a missing package, and passing without a build archive;
`check --whole` failing without one; a further download without its entry, which stops the
tool; one for a locked package, which is recorded; one for no locked package, which is in
neither the store nor the record; an entry whose file no download left; `publish` of a lock
that names a build archive, after
which no asset has its hash, and its stop when it is handed one to send; the refusal of a
profile without an entry in `image-parts.json`; the record naming, for each archive, the recipe
that fetched it. For `publish`: an upload answered with
a 500 once, which leaves an unfinished asset, is made again and the publication ends; one that
fails three times stops the run; an answer of the 400s stops it with no second request; the
pace is kept. And both documents are made from the lock of the repository itself and held
against rules 3, 4 and 7 of the fixed words, the printed notices left out: the fixtures have
no notice with the words of a real one.

### Hand-over — the first store is published (not the team's)

Hand back steps 1, 2 and 2a for review; the branch is read where it is. Go on with step 3
against a local store directory meanwhile.

When they are accepted, the architect arranges the first publication with the owner. The store
repository is the owner's to create. The owner reads `SOURCE.md` as the tool makes it before
anything is published: a release of the store cannot be changed afterwards. The publication is
made from the branch as it stands after step 2a, with `publish` as you built it. The text of
that repository's front page is [store-readme.md](./store-readme.md).

**Rehearsed first.** The showing of step 2 was made with three small files. Before the real
publication the same command is run once, whole, with the real files, against a private
repository the architect names. It shows what the small showing could not: a listing of more
than 100 files, files of hundreds of megabytes, the time, and whether the host refuses for a
rate limit. The report gives each. A fault found there is repaired on the branch, and the
rehearsal is made again under another tag.

The rehearsal was made on 2026-12-29 and ended published, every file read back, after one
`--resume`. What it found is in rows 6 and 7 of `publish`. Those rows change how a file is
sent, and nothing of what is checked before a release is published, so the whole rehearsal is
not made again for them. They are shown on the same repository with the small files of step 2:
one publication by the tool as it then is, whole; and one refusal by the real host, an upload
under a name the draft already holds, at which the tool stops at once and sends nothing again.

The set of D-27 is a part of the rehearsed one, sent by the same command; the rehearsal is not
made again for it either. New is which files `publish` takes. That is shown on the same
repository with small files: one whole publication of a lock that names a build archive, after
which the release holds every public file and no asset with the archive's hash.

**Made on 2026-12-30.** The first release of the store is `25.12.5-1` in
`nabbisen/enkrnett-inputs`, published by `publish` in one run from the branch as it stood after
step 2a: the 367 public files, `INDEX.tsv` and `SOURCE.md`, which the owner had read as the tool
makes it. It was published while the repository was still private, every file was read back and
compared by the architect, and the repository was made public only then. The address for the
lock is `https://github.com/nabbisen/enkrnett-inputs/releases/download/25.12.5-1`. That name is
spent: a fault in the release is not repaired in place, and the next release of this lock would
be `25.12.5-2`.

You then receive the store's address. Run `store.sh check ADDRESS` yourself and put the output
in the report.

### Step 3 — A build reads its packages from the store, and only from the store

On the local branch, on top of step 2a.

**The lock.** `openwrt/lock/inputs.json` becomes format 2.

| Today | Becomes |
|---|---|
| — | `openwrt.store`: the address you were given |
| `openwrt.downloads` | `openwrt.read_from`. Only the relock reads it |
| Each build archive: `url`, `sha256` | Unchanged. `url` is where a build fetches it (D-27); a package's `read_from` is where the relock once read it. Two words for two things |
| The SDK of `ramips/mt76x8` | Removed: no script reads it (the daemon is built once, with the SDK of `ramips/mt7621`) |
| The comments that speak of a mirror and of fetching by URL | Say what happens now |

The package locks become format 2 as well: `path` becomes `read_from` and holds the whole URL
the file was read from. The file name the Image Builder needs is its last part.

**The scripts.**

| # | Today | Becomes |
|---|---|---|
| 1 | Three copies of "fetch an archive and check it": `openwrt/lib.sh:28–51`, `openwrt/build-mips.sh:51–61`, `tests/vm/package.sh:20–30` | One function in `lib.sh`, used by all: given a hash, it returns a local file with that hash. Where it reads is in the table below this one |
| 2 | The local cache `openwrt/.cache/mirror/<path>`, and archives under several names | `openwrt/.cache/store/<hash>` for every file. A file in it is used only when its hash matches |
| 3 | An unpacked archive is "the first directory that matches `openwrt-sdk-*`" (`build-mips.sh:52`, `tests/vm/package.sh:23`, `tests/vm/successor.sh:38`, `lib.sh:42`) | Unpacked under a directory named by the archive's hash. A tree from another archive cannot be picked up |
| 4 | `ENKRNETT_SDK_DIR`, `ENKRNETT_SDK_DIR_X86`: a build can be pointed at any tree | Gone. `ENKRNETT_CACHE_DIR` moves the whole cache, and is the one variable for that |
| 5 | `openwrt/build-image.sh:75–90`: packages by path from `ENKRNETT_MIRROR` or the download tree | Each package by its hash from the store, placed in the Image Builder under its file name |
| 6 | `openwrt/build-image.sh --live` (lines 36, 64–70, 106, 172) and the refusal of such a build in `release-assemble.sh:51` | Gone. A package is added to a profile by a relock, not by a build that reads the feed |
| 7 | `ENKRNETT_MIRROR`, and the word "mirror" for the project's copy | Gone from scripts, comments, workflows, the two contributor pages and `docs/src/design/build.md`. The note of `tests/traceability.py:137` is rewritten to what the build does now, and the table generated again |

**Where a build reads.**

| | A package | A build archive |
|---|---|---|
| `ENKRNETT_STORE` is not set | The lock's store, `openwrt.store` | OpenWrt, at the entry's `url` |
| `ENKRNETT_STORE` is set, to a directory or an address | That store | That store |

In each cell there is one place and no second. A file the place does not return stops the
build, which names the hash, the file and the place. When `ENKRNETT_STORE` is set and lacks a
build archive, the message also says that a store named there has to be a whole one, and that
the project's public store is not. Whatever the place, a file is used only when its SHA-256 is
the lock's. The build's report says which of the two ways it ran.

**A transfer that breaks off is continued.** Added 2026-12-31, after the branch's workflows met
OpenWrt's download host on two slow days: connections stopped giving bytes, and each new attempt
began a file of 200 to 285 MB again from its first byte.

| # | What |
|---|---|
| 1 | A transfer from an `https://` address into a file that breaks off is continued from the byte it reached, in the same call. Nothing is kept between calls: the partial file is the call's own and is removed when the call ends |
| 2 | The call gives up after as many attempts in a row that added no byte as a transfer is tried in all. An attempt counts as getting further when the file is longer afterwards than it has been at any time in the call; so a host that begins again each time and breaks off at the same place ends the call too |
| 3 | A host that answers a continued request with the whole file, or that cannot give the range, is asked for the file again from its first byte. Nothing is appended to bytes it does not continue |
| 4 | Unchanged: an answer that there is no such file ends the call at once; the SHA-256 decides at the end, and bytes with a wrong hash are not fetched again |
| 5 | Each continuation writes one line to standard error, with the file's name and the bytes it has |
| 6 | It is one function for "an address into a file": the function of row 1 of the scripts uses it, and the relock's own fetches. `check` with an address stays as it is: it hashes the stream and always reads the whole file |

This changes how often a file is asked for, and nothing of where it is read or of what is
accepted.

After this step no script but `openwrt/lock-packages.sh` and `tests/vm/image.sh` contains an
address from which a file of a build could be fetched: OpenWrt's download host, a feed, a copy
of either. The addresses of the build archives are in the lock, and a script reads them there. Where OpenWrt's *source* is to be found is not such an address: the
tool of step 2a reads it, and no build runs that tool. `tests/vm/image.sh` is the one exception
on record: the test VM's
image is still assembled from the feed of the day, and comes under the lock in package
`005 / baseline-25-12-7`. Do not change it here.

**CI.**

| # | What |
|---|---|
| 1 | In the jobs `mips` and `images` of `ci.yml`, a first step fetches the build archives the job needs, with the function of the scripts and no fetch of its own (suggested: one command that brings the build archives of the named targets into the cache and does nothing else). From the next step on OpenWrt's download host is unreachable, by a means that makes a fetch from it fail at once. In `vm.yml` the same holds from the step after `tests/vm/image.sh` on, and every build archive the workflow needs is fetched before that |
| 2 | In each of the three places a step follows that tries that host and **fails the job when it answers**. It stays: a block that is not in force must not pass unseen |
| 3 | The caches of OpenWrt's files and trees are removed (`ci.yml:110–114, 137–143`; `vm.yml:52–59`). Every run fetches what it reads, the packages from the store and the build archives from OpenWrt, and unpacks it. A cache is what hid the hole this package closes; without one, every push shows that the store answers for what a build reads. For the build archives there is a second reason, and ENK-BUILD-008 says it as a requirement: whoever can open a pull request against a repository can read the caches of its trunk (GitHub's documentation, read 2026-12-31), so a cache of an Image Builder or an SDK would hand on what the project does not pass on (D-27). **That second reason was withdrawn, and the row changed for the build archives, by step 6 (D-30)** |
| 4 | No job holds a credential for the store |
| 5 | Every package is read after the block of row 1 is in force. That is the proof that none comes from OpenWrt |
| 6 | Each step that fetches build archives has a time limit of its own (30 minutes, or another figure with its reason in the report). A slow host fails that step and no later one: a job cut in a later step reads as a fault of the commit |

A job that fails at the step of row 1 has not judged the commit. RFC 018 §1.9 foresaw the day:
"A day on which that server does not answer is a red day in CI." The job is run again when the
host answers; nothing is changed or reverted for it. `building-and-testing.md` says so. Each such
day is recorded in the upstream watch, and whether the requirement should change is weighed on
that record, not on one day.

Show the step of row 2 failing once, locally: run it where the host is reachable. A job that
can run its build with no network at all once its files are fetched does more than row 1 asks,
and may; it is not required.

Shown once, locally, through the guard for heavy runs: `ENKRNETT_STORE` names a directory that
is a whole store, the network is off, and an image of one device profile builds. And the
message, once: the same with the Image Builder's file taken out of the directory.

**Before the branch reaches `main`.** Both workflows change in this step, and a workflow can
only be tried where it runs. So the branch is proven first, in this order.

| # | What |
|---|---|
| 1 | Locally, from a whole store directory, through the guard for heavy runs, one at a time: `openwrt/build-mips.sh --package --twice`; the images of all three profiles; the VM chain as `vm.yml` runs it. The daemon has the hash it had |
| 2 | The branch is pushed and a pull request opened for it, which runs `ci`. `vm` is started by hand on the branch. Nothing is pushed to `main` |
| 3 | Both are green on the same commit. If one is not, the fix goes onto the branch and both run again |
| 4 | `main` is moved to that commit in one push, without a merge commit. The pull request closes by that; the branch is removed from the public repository |

After the push both workflows are green on `main`.

### Step 4 — The relock fills a store

`openwrt/lock-packages.sh` writes the lock in the form of steps 2 and 3, and fills
`openwrt/.cache/store`.

| # | Today | Becomes |
|---|---|---|
| 1 | `lock-packages.sh:107–112`: a file already in the local folder under the right name is hashed into the lock without a download | Every file is fetched from the feed in this run and added to the store by its hash. Nothing is taken by name from an earlier run |
| 2 | The `source` block is the target's `version.buildinfo` and `feeds.buildinfo` | The record of step 2, read from the packages. `read_on` is the UTC day of the run; `feed_revision_not_later_than` is the head of the branch as the run reads it from OpenWrt's repository |
| 3 | The build archives enter `inputs.json` by hand | They still do; `store.sh add` puts them into the same store directory, which is then a whole store |
| 4 | — | A resolved package whose recipe directory is not under `feeds/base/` stops the relock, which names it. No locked file comes from another feed today; what `source.feeds` records for one is decided when one is wanted |
| 5 | — | A resolved package that needs a notice (step 2a: it states no licence, or installs a file under `/lib/firmware`) and has none stops the relock, which names it |
| 6 | — | A resolved package whose name, version, file name, recipe directory or licence holds a character outside the letters and digits of ASCII and `. _ ~ + / : -`, or outside those and the space in a licence, stops the relock, which names the package and the field. Every locked package is inside that set today. These fields are printed in the documents and the index; a person reads an unusual one before it is locked, and widens the set here if it is harmless |

The order of a relock, written into `docs/src/contributors/releasing.md` §1 in the same
commit: relock; the reading of what a new profile's image takes (`image-parts.json`); the
source of the new lock (the tool of step 2a); `store.sh check --whole` on the directory;
`store.sh publish`; `store.sh check` on the address; the address into `inputs.json`; only then
the commit that changes the lock. The directory is what the offline place receives.

Verifying OpenWrt's signatures on what the relock reads is step 1 of package
`005 / baseline-25-12-7`. Not here.

This step moves no lock. Show the relock working without committing its result: run it for one
profile, and report how its output differs from the committed lock (it will: the feed has
moved).

### Step 5 — A release checks its store

| # | What |
|---|---|
| 1 | `openwrt/release-assemble.sh` runs the check of the store a build would read before it assembles anything, and stops when it fails: `store.sh check` against the address in the lock, or `store.sh check --whole` against `ENKRNETT_STORE` when that is set |
| 2 | With `--offline-store DIR` it runs `store.sh check --whole` against that directory as well, stops when it fails, and writes into the build report that both places answered. Without the option the report's line says "the offline place was not checked" |
| 3 | `docs/src/contributors/releasing.md` §3: nothing is signed until both checks passed (ENK-BUILD-015) |

There is no option to leave the first check out. In CI it fetches every public file on every
push, the source included; that is accepted, and it shows on every push that the source
is still where the document says. The report gives the time it takes.

### Step 6 — What CI keeps between runs, and what it keeps of a build

**Built, on the trunk at `f22a286`, and accepted as built on 2027-01-02.** One addition follows it,
step 6a.

Written 2027-01-01 on the owner's decisions D-29 and D-30 (RFC 018 §1.9; ENK-BUILD-008 changed,
ENK-BUILD-017 new). It is also the repair of the trunk, which is red at `c4681dc` only where a job
reads from OpenWrt.

**Why.** Step 3 made every run read 795 MB from OpenWrt's download host. On 2026-12-30 and 31
that host gave the runners 50 to 150 KB/s; the first push needed five attempts and the second
stayed red. The continued transfer of step 3 kept every byte that came, and could not make them
come faster. And the `images` job has uploaded the firmware images since 2026-11-26, where
anyone with an account at the host could fetch them.

**The build archives are kept by their hash (D-30).**

| # | What |
|---|---|
| 1 | One command prints the SHA-256 of each build archive a job names, read from the lock (suggested: an option of `fetch-archives.sh`). No hash is written into a workflow |
| 2 | In `mips`, `images` and `vm`, before the fetching step, each archive of the job is restored from the host's cache with `actions/cache/restore`: the key is `openwrt-archive-` and the hash, exact, without `restore-keys`; the path is the one file `openwrt/.cache/store/<hash>` |
| 3 | The fetching step runs as it does now, through the same function. A restored file is used only when its bytes have the hash, which that function already sees to; one that has not is fetched from OpenWrt again |
| 4 | Directly after the fetching step, each archive that was not restored is saved under its key with `actions/cache/save`. A failure later in the job then does not cost the archive |
| 5 | Nothing else of OpenWrt is kept: no package, no unpacked tree, no directory. Shown after a green run on the trunk: the host's list of caches holds the five keys, the caches of the tools (Rust, npm), and nothing else |
| 6 | The block of OpenWrt's host, the step that tests it, and "every package is read after the block" are unchanged. In `vm` the order becomes: restore, fetch, save, the test VM's image, the block, its test, the chain |
| 7 | The fetching steps get 90 minutes each: the largest archive at 60 KB/s. A run now reads OpenWrt seldom, and a slow day should then be a slow run and not a red one. The limit of the `vm` job grows by what its fetching step gained. The 20 minutes of the image step stay |
| 8 | No job gets a permission it has not today: `contents: read` |

**The weekly reading (D-30).** What the runs no longer show, that OpenWrt still serves each
archive, is read once a week.

| # | What |
|---|---|
| 9 | One command: for every build archive of the lock it reads `sha256sums` in the archive's directory at OpenWrt and fails, naming the archive, unless that list names the file with the lock's hash. It downloads no archive |
| 10 | A workflow of its own runs it on a schedule, once a week, and when started by hand; not on a push |
| 11 | Tests with the stand-in, each made to fail once: the right list passes; another hash, a list without the name, and no list each fail and name the archive |

**CI keeps the record of a build, not the build (D-29).**

| # | What |
|---|---|
| 12 | `release-assemble.sh` can write the **record** of a release directory into a directory of its own: every file of the release directory except those that `SHA256SUMS` lists. The rule is that definition, and not a list of file endings: an image of a kind nobody thought of is left out because its hash is listed |
| 13 | The `images` job uploads the record, and not the release directory, as the artifact `enkrnett-build-record`. The name `enkrnett-release-unsigned` is gone: there is no release in it |
| 14 | Test in `tests/build/release.sh`, made to fail once: the record holds `SHA256SUMS`, `SHA512SUMS`, the manifests, the reports, `source.md` and `lock/`; it holds no file that `SHA256SUMS` lists, shown also with a listed file of an unusual name |
| 15 | The two artifacts that hand a file from one job to the next, `ui-dist` and `enkrnett-mipsel_24kc`, are kept one day (`retention-days: 1`) |

**Documents, in the same commits.** `releasing.md` §2 and §3: the artifact's name and content;
the hashes of a rebuild are compared with the record's. `design/build.md`. And
`building-and-testing.md`: what CI keeps (five archives by hash, no package), the weekly
reading, and that a rerun of `images` alone more than a day after its run finds no package and
needs the whole run again.

**To the trunk.** `c4681dc` is not run again: a green `images` there would upload the images once
more. Step 6 is the fix forward. A branch on top of the commit that wrote this step, pushed, with
a pull request for `ci` and `vm` started by hand on it; both green on one commit; then `main`
moves there in one push, without a merge commit. The caches a pull request's run saves are its
own, so the first run on `main` reads OpenWrt once more: that is expected. The report says how
long each fetching step took in both.

### Step 6a — CI's copies are looked after

Written 2027-01-02, after step 6 was read on the trunk. An addition inside D-30; no requirement
changes (RFC 018 §1.9, the row *Looked after*).

**Why.** Two things the host of CI does with a cache, both from its documentation. It removes an
entry that was "not accessed in over 7 days": after a week without a push all five copies are gone,
nothing says so, and the next commit's run reads 795 MB from OpenWrt, which on 2027-01-01 still ran
two of six such reads out of their 90 minutes. And it writes no key twice: a copy whose bytes went
wrong would be fetched over in every run, for ever, without a word (the team's finding). Both put
back, for one commit or for all, what D-30 took away.

| # | What |
|---|---|
| 1 | The workflow `archives` runs every third day, and when started by hand. One run that did not start then still leaves six days |
| 2 | A second job in it looks after CI's copies: of every build archive the lock names, with no target and no hash written into the workflow (suggested: a first job prints them from the lock, and a matrix runs one job for each archive) |
| 3 | For each archive the copy is restored by its key, as in the other workflows. When none comes back, the archive is fetched from OpenWrt through the same function, and saved directly after |
| 4 | A copy that comes back with other bytes than its key says fails that archive's job, naming the key and the command that deletes it. It is not fetched over there: the wrong copy would stay. One command decides it, and has tests with the stand-in, each made to fail once: a copy with the hash passes, one with other bytes fails and names the key, no copy passes |
| 5 | The fetching step of this job has 240 minutes: the largest archive at 20 KB/s. No commit waits for it, so it may be slow |
| 6 | The reading of OpenWrt's lists stays a job of its own, unchanged, on the same schedule. Each job is named for what it shows: that OpenWrt's lists name each archive with the lock's hash; that CI holds each archive with the lock's hash. "Still serves", the name of today, says more than a list shows |
| 7 | No permission beyond `contents: read`. `ci` and `vm` are not changed: a wrong copy is still fetched over there, so that a commit's run is not red for it |
| 8 | Documents in the same commit: `building-and-testing.md` (what looks after the copies; what a red of each job means and what to do; that the host switches a schedule off after 60 days without activity in the repository, after which the copies go and the next run reads them again) and `design/build.md` |

**To the trunk.** The trunk is green and holds the copies, so a branch's run can take them. On a
branch: `archives` started by hand there, green, every copy restored, nothing fetched and nothing
saved; `ci` green by a pull request. Then one push. The report gives the host's list of caches
after a run by hand on the trunk: the same five keys, each with that run's time as its last access.

## 3. Documents

Updated in the commits that change what they describe: `docs/src/contributors/
building-and-testing.md`, `docs/src/contributors/releasing.md`, `docs/src/design/build.md`,
`openwrt/README.md`, `tests/README.md`. In `building-and-testing.md`, the sentence that names
a measurement VM in a private folder goes: no page of the repository names a private path, and
that VM no longer exists.

The specification's chapter 11 and the requirement tables are the architect's: they change
when RFC 018 is accepted, and still say "mirror" until then.

## 4. What this package does not do

| Not here | Where |
|---|---|
| Creating the store repository or the scratch repository; the first publication | The hand-over above: the owner and the architect |
| A lock that moves | Package `005 / baseline-25-12-7` |
| OpenWrt's signatures verified by the relock | The same, step 1 |
| The reading of the licences by a lawyer | The owner's, before the first image is published (RFC 018, open question 3) |
| The test VM's image from the lock; the three firmware packages out of its set | The same, step 5 |
| The other gates of CI; the image build's dependence on its host | Package `013 / ci-and-build-gates`, next. Its step 5 was written before this package and is narrower now |
