# Work package 013 / input-store — implementation handoff

**RFC.** [`013-build-release-update`](../../../accepted/013-build-release-update.md),
ENK-BUILD-008; the design is the owner's decision D-25 of 2026-12-29, written down in
[RFC 018](../../../proposed/018-amendments-from-implementation.md) §1.9. Read §1.9 first: this
package says how, that section says what and why.
**For release.** 0.3.1. It is the first package of all: it repairs the trunk.
**Written against.** Commit `cd1089f` for code (no code or test has changed since). Line numbers
below are of that commit.
**Size.** M, in five steps, with one hand-over in the middle that is not the team's.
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
| Packages only | Every OpenWrt file a build reads: the packages, the Image Builders, the SDKs |
| An option, with the live tree as the default | The only source of a build. No fallback |
| The lock's source record: the revision of the point release's tag, for every package | What each package states of itself, and the branch as it was on the day the feed was read |

**What must not change.** No `name`, `version` or `sha256` of any entry of any lock. The device
daemon's bytes: the `mips` job's figure stays 300 KiB and its hash stays the same from step to
step. If a step changes either, stop and report.

**The trunk during this package.** Rule 3 of the folder (every step leaves both workflows
green) cannot be kept until step 3, and this package is the reason it can be kept afterwards.

| After | `ci` | `vm` |
|---|---|---|
| Step 1 | `images` red for the known cause; every other job green | Green |
| Step 2 | The same | Its successor step may turn red: the lock files change, the cache key with them, and the cache is what has kept it green. Expected; name the run in the report |
| Step 3 and later | Green | Green |

Steps 2 and 3 are best pushed close together.

## 2. The steps

### Step 1 — The store tool

One script (suggested: `openwrt/store.sh`), sourced from nothing but `openwrt/lib.sh`.

A **store** is either a directory, or an `https://` address. In both, the file with SHA-256
`H` is at `<store>/H`, `H` in lower case. "The lock" below means every archive of
`openwrt/lock/inputs.json` and every package of `openwrt/lock/packages/*.json`.

| Command | Does | Never |
|---|---|---|
| `add STORE-DIR FILE…` | Copies each file to `STORE-DIR/<its SHA-256>`. A file already there with the same bytes is left alone | Overwrites. A file at that name with other bytes is an error that names it: the store is damaged |
| `check STORE` | For every hash of the lock: the store answers, and what it returns has that hash. Prints each failure with the hash and the file name the lock gives it. Exit status 0 only when there is none | Stops at the first failure; passes on a file it could not read |
| `index` | Prints, for every file of the lock, one line: hash, size, file name, where it was read from. Sorted by hash; no time, no host path | — |
| `publish STORE-DIR REPOSITORY TAG` | Runs `check STORE-DIR`. Creates the release `TAG` in `REPOSITORY` as a **draft**. Uploads every file of the lock as an asset named by its hash, and two more: `INDEX.tsv` (the output of `index`) and `SOURCE-OFFER.md` (step 2). Downloads every asset of the draft again and checks it against the lock. Only then publishes the release, not marked as latest | Uploads to a tag that exists; deletes or replaces anything; publishes when one asset is missing or wrong |

`publish` uses `gh`. It prints the address that then goes into the lock:
`https://github.com/REPOSITORY/releases/download/TAG`.

Tests, run by CI: a store directory of three small files made by the test. `check` passes;
with one file removed it fails and names the hash; with one byte changed it fails and names the
hash; `add` of other bytes under an existing name fails and leaves the file as it was.
`publish` cannot run in CI. Show it once by hand against a private scratch repository of your
own with the three small files, and delete that repository afterwards; the output goes into the
report.

### Step 2 — The lock's record of where its packages came from

Additive: the three files `openwrt/lock/packages/*.json` gain fields, and nothing that reads
them today breaks.

| Field | Where | Content | Read from |
|---|---|---|---|
| `origin` | Every package | The directory of the package's recipe, as the package states it (for example `feeds/base/libs/libubox`) | The package file itself, with the `apk` of the pinned Image Builder |
| `license` | Every package | As the package states it | The same |
| `read_on` | The head of the file | The day the feed was read. For the three existing locks that is the day they were written, 2026-11-27 (commit `63c3dac`) | — |
| `source` | The head of the file, replacing the present block | `branch` (`openwrt-25.12`); `target_revision`, the revision of the point release, which is right for the archives and for every file read from `targets/…`; `feed_revision_not_later_than`, the commit of the branch that was its head on `read_on`, which bounds every file read from `packages/…`; `feeds`, only those a locked file comes from | The present block for `target_revision`. The branch's history for the other; the report says which commit and how it was found |

If a package does not state its recipe directory or its licence, list it in the report; do not
invent the value.

`openwrt/release-assemble.sh:98–137` writes `source-offer.md`. It is rewritten to the new
record.

| # | The offer |
|---|---|
| 1 | Its part about OpenWrt is produced by one function, used both for a release's `source-offer.md` and for the store's `SOURCE-OFFER.md` (`store.sh publish`) |
| 2 | It no longer says that the packages were built from the tag. It names the branch; the revision of the point release for the target files; the bound for the feed's packages; and a table of every package with name, version, recipe directory and licence |
| 3 | It names the input store's address as the place where each binary file is, by its hash |
| 4 | Its last section, *How to obtain the source*, is not reworded here. Its wording is the owner's; the architect brings the confirmed text before the hand-over below |

Show, in the report, that no `name`, `version`, `path` or `sha256` changed: a comparison of the
three files before and after, entry by entry.

### Hand-over — the first store is published (not the team's)

When steps 1 and 2 are accepted, the architect arranges the first publication with the owner:
the store repository is the owner's to create, and the only complete copy of the 322 files is
on the owner's workstation. The text of that repository's front page is
[store-readme.md](./store-readme.md).

You then receive the store's address. Before step 3, run `store.sh check ADDRESS` yourself and
put the output in the report.

### Step 3 — A build reads the store, and only the store

**The lock.** `openwrt/lock/inputs.json` becomes format 2.

| Today | Becomes |
|---|---|
| — | `openwrt.store`: the address you were given |
| `openwrt.downloads` | `openwrt.read_from`. Only the relock reads it |
| Each archive: `url`, `sha256` | `file` (the archive's file name), `sha256`, `read_from` (the URL it was read from) |
| The SDK of `ramips/mt76x8` | Removed: no script reads it (the daemon is built once, with the SDK of `ramips/mt7621`) |
| The comments that speak of a mirror and of fetching by URL | Say what happens now |

In the package locks, `path` becomes `read_from`; the file name the Image Builder needs is its
last part.

**The scripts.**

| # | Today | Becomes |
|---|---|---|
| 1 | Three copies of "fetch an archive and check it": `openwrt/lib.sh:28–51`, `openwrt/build-mips.sh:51–61`, `tests/vm/package.sh:20–30` | One function in `lib.sh`, used by all: given a hash, it returns a local file with that hash, from the store. The store is `ENKRNETT_STORE` when set (a directory or an address), else `openwrt.store` of the lock |
| 2 | The local cache `openwrt/.cache/mirror/<path>`, and archives under several names | `openwrt/.cache/store/<hash>` for every file. A file in it is used only when its hash matches |
| 3 | An unpacked archive is "the first directory that matches `openwrt-sdk-*`" (`build-mips.sh:52`, `tests/vm/package.sh:23`, `lib.sh:42`) | Unpacked under a directory named by the archive's hash. A tree from another archive cannot be picked up |
| 4 | `openwrt/build-image.sh:75–90`: packages by path from `ENKRNETT_MIRROR` or the download tree | Each package by its hash from the store, placed in the Image Builder under its file name |
| 5 | `openwrt/build-image.sh --live` (lines 36, 64–70, 106, 172) and the refusal of such a build in `release-assemble.sh:51` | Gone. A package is added to a profile by a relock, not by a build that reads the feed |
| 6 | `ENKRNETT_MIRROR` | Gone, with every use of the word "mirror" in scripts, comments and the two contributor pages |

After this step no script but `openwrt/lock-packages.sh` and `tests/vm/image.sh` contains or
reads an address of OpenWrt. `tests/vm/image.sh` is the one exception on record: the test VM's
image is still assembled from the feed of the day, and comes under the lock in package
`005 / baseline-25-12-7`. Do not change it here.

**CI.**

| # | What |
|---|---|
| 1 | The jobs `mips` and `images` of `ci.yml` run with OpenWrt's download host unreachable, by a means that makes a fetch from it fail at once. In `vm.yml` the same holds from the step after `tests/vm/image.sh` on |
| 2 | The caches (`ci.yml:110–114, 137–143`; `vm.yml:52–59`) hold `openwrt/.cache/store` and nothing unpacked. Each run checks what it takes from the cache against the lock, which rows 2 and 3 above already do |
| 3 | No job holds a credential for the store |

Show the block working once: a deliberate fetch from OpenWrt's host in a job, failing, on a
branch that is not the trunk or in the report's own words if a branch run is not possible.

After this step both workflows are green.

### Step 4 — The relock fills a store

`openwrt/lock-packages.sh` writes the lock in the form of steps 2 and 3, and fills
`openwrt/.cache/store`.

| # | Today | Becomes |
|---|---|---|
| 1 | `lock-packages.sh:107–112`: a file already in the local folder under the right name is hashed into the lock without a download | Every file is fetched from the feed in this run and added to the store by its hash. Nothing is taken by name from an earlier run |
| 2 | The `source` block is the target's `version.buildinfo` and `feeds.buildinfo` | The record of step 2, read from the packages and the branch at the time of the run; `read_on` is the day of the run |
| 3 | The archives enter `inputs.json` by hand | They still do; `store.sh add` puts them into the same store directory |

The order of a relock, written into `docs/src/contributors/releasing.md` §1 in the same
commit: relock; `store.sh check` on the directory; `store.sh publish`; `store.sh check` on the
address; the address into `inputs.json`; only then the commit that changes the lock.

Verifying OpenWrt's signatures on what the relock reads is step 1 of package
`005 / baseline-25-12-7`. Not here.

This step moves no lock. Show the relock working without committing its result: run it for one
profile, and report how its output differs from the committed lock (it will: the feed has
moved).

### Step 5 — A release checks its store

| # | What |
|---|---|
| 1 | `openwrt/release-assemble.sh` runs `store.sh check` against the address in the lock before it assembles anything, and stops when it fails |
| 2 | With `--offline-store DIR` it runs the same check against a directory as well, and writes into the build report that both places answered. Without the option the report's line says "the offline place was not checked" |
| 3 | `docs/src/contributors/releasing.md` §3: nothing is signed until both checks passed (ENK-BUILD-015) |

## 3. Documents

Updated in the commits that change what they describe: `docs/src/contributors/
building-and-testing.md`, `docs/src/contributors/releasing.md`, `docs/src/design/build.md`,
`openwrt/README.md`. The specification's chapter 11 and the requirement tables are the
architect's: they change when RFC 018 is accepted.

## 4. What this package does not do

| Not here | Where |
|---|---|
| Creating the store repository; the first publication | The hand-over above: the owner and the architect |
| A lock that moves | Package `005 / baseline-25-12-7` |
| OpenWrt's signatures verified by the relock | The same, step 1 |
| The test VM's image from the lock | The same, step 5 |
| The source archives of the packages in the store | Not decided |
| The other gates of CI; the image build's dependence on its host | Package `013 / ci-and-build-gates`, next. Its step 5 was written before this package and is narrower now |
