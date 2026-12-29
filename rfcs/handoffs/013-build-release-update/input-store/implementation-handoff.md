# Work package 013 / input-store — implementation handoff

**RFC.** [`013-build-release-update`](../../../accepted/013-build-release-update.md),
ENK-BUILD-008; the design is the owner's decision D-25 of 2026-12-29, written down in
[RFC 018](../../../proposed/018-amendments-from-implementation.md) §1.9. Read §1.9 first: this
package says how, that section says what and why.
**For release.** 0.3.1. It is the first package of all: it repairs the trunk.
**Written against.** Commit `cd1089f` for code (no code or test has changed since). Line numbers
below are of that commit.
**Revised.** 2026-12-29, after the development team's questions on it and before any work: the
order of the steps on the trunk, `publish`, where the tests run, the caches of CI, and the
details the tables below now carry. Again the same day, after the review of steps 1 and 2: the
branch is proven by both workflows before it reaches `main`; what the relock does with a
package of another feed.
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
| A cache in CI that could stand in for the source | No cache of these files in CI: every run reads the store itself |
| The lock's source record: the revision of the point release's tag, for every package | What each package states of itself, and the branch as it was on the day the feed was read |

**What must not change.** No `name`, `version` or `sha256` of any entry of any lock. The device
daemon's bytes: the `mips` job's figure stays 300 KiB and its hash stays the same from step to
step. If a step changes either, stop and report.

**The trunk during this package.** The lock files change on the trunk once, in one push, and
only after the store is public (ENK-BUILD-014). Until then the trunk stays as it is.

| Work | Where | `ci` afterwards | `vm` afterwards |
|---|---|---|---|
| Step 1 | `main` | `images` red for the known cause; every other job green, the new job included | Green |
| Steps 2 and 3 | A local branch. They cannot be made in steps that each leave the trunk working: a change of the lock files alone would cost `vm` its cache, and with it the last green workflow | — | — |
| The hand-over | The branch, as it stands after step 2 | — | — |
| The branch proven | The branch, pushed once the store is public and its address is in the lock | Green, on a pull request | Green, started by hand on the branch |
| Steps 2 and 3, brought to `main` in one push | `main` | Green | Green |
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

### Step 2 — The lock's record, the offer, and `publish`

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
`r8169-firmware`). They stay in this lock, with `null`. The report lists them.

**The offer.** `openwrt/release-assemble.sh:98–137` writes `source-offer.md`. It is rewritten
to the new record.

| # | The offer |
|---|---|
| 1 | Its part about OpenWrt is produced by one function, used both for a release's `source-offer.md` and for the store's `SOURCE-OFFER.md` |
| 2 | It no longer says that the packages were built from the tag. It names the branch; the revision of the point release for the target files and the three of the Image Builder; the bound for the feed's packages; and a table of every package, those three included, with name, version, recipe directory and licence. "Not stated by the package" where the lock has `null` |
| 3 | A part of its own for the archives: each with its file name and hash, as OpenWrt's own build output for its target at the revision of the point release, unchanged. It says that an SDK holds a compiler toolchain and build tools, and an Image Builder build output and tools, under the GNU General Public License and other licences (the SDK names them in its `LICENSES/` directory), and that their source is the same tree at that revision |
| 4 | It names the input store's address as the place where each binary file is, by its hash, when the lock names a store. Before step 3 no lock does, and the line about the binary files stays as it is today |
| 5 | The store's `SOURCE-OFFER.md` is the OpenWrt part (rows 2 and 3), the store's own address, and the last section. Nothing of a release's other parts: no carried patches, no part on Enkrnett |
| 6 | The last section, *How to obtain the source*, stays word for word as it is today (`release-assemble.sh:132–136`). The store's copy differs in two places only: "these images" reads "these files", and "of this release" reads "of these files". The text lives in one place in the script. Its wording is the owner's and is not yet confirmed: if it changes before the first publication, the architect brings it, as one commit |

**`publish`.** `store.sh publish STORE-DIR REPOSITORY TAG [--resume]`, with `gh`.

| # | Does |
|---|---|
| 1 | Runs `check STORE-DIR`. Refuses when a published release or a git tag named `TAG` exists in `REPOSITORY`. Refuses when a draft named `TAG` exists, unless `--resume` is given |
| 2 | Creates the release `TAG` as a **draft**. Uploads every file of the lock as an asset named by its hash, not faster than one a second. Then `INDEX.tsv` (the output of `index`) and `SOURCE-OFFER.md`, last |
| 3 | With `--resume`, in a draft: an asset that is complete and whose name is a hash of the lock stays. An asset that is incomplete, or whose bytes do not have the hash it is named by, is removed and uploaded again. The two named files are always made again. An asset that is none of these stops the run, which names it |
| 4 | Downloads every asset of the draft and checks it against the lock |
| 5 | Only then publishes the release, not marked as latest, and prints the address that goes into the lock: `https://github.com/REPOSITORY/releases/download/TAG` |
| 6 | When the host refuses for the moment (a rate limit), it stops with the draft as it is and says that `--resume` goes on |

It never touches a published release, and removes nothing but a wrong or incomplete asset of a
draft.

**Shown once by hand,** at the end of this step, whole: `publish` of the three small files of
step 1's test to a scratch repository; a second run that is refused; a run that was interrupted
and went on with `--resume`. The scratch repository is made for you, with the owner's consent,
and with immutable releases switched on if the account offers that; you are told its name. You
do not create it, change its settings or delete it: the report says when it may be deleted.
Report what the host did where this text only expects it: whether a draft makes a git tag,
whether a draft's assets can be downloaded, whether the published release can still be changed.

**No lock entry changed.** Show, in the report, a comparison of the three files before and
after, entry by entry: `name`, `version`, `path`, `sha256`.

### Hand-over — the first store is published (not the team's)

Hand back steps 1 and 2 for review; the branch is read where it is. Go on with step 3 against
a local store directory meanwhile.

When steps 1 and 2 are accepted, the architect arranges the first publication with the owner:
the store repository is the owner's to create, and the only complete copy of the 318 files is
on the owner's workstation. The publication is made from the branch, with `publish` as you
built it. The text of that repository's front page is [store-readme.md](./store-readme.md).

You then receive the store's address. Run `store.sh check ADDRESS` yourself and put the output
in the report.

### Step 3 — A build reads the store, and only the store

On the local branch, on top of step 2.

**The lock.** `openwrt/lock/inputs.json` becomes format 2.

| Today | Becomes |
|---|---|
| — | `openwrt.store`: the address you were given |
| `openwrt.downloads` | `openwrt.read_from`. Only the relock reads it |
| Each archive: `url`, `sha256` | `file` (the archive's file name), `sha256`, `read_from` (the URL it was read from) |
| The SDK of `ramips/mt76x8` | Removed: no script reads it (the daemon is built once, with the SDK of `ramips/mt7621`). The store keeps the file |
| The comments that speak of a mirror and of fetching by URL | Say what happens now |

The package locks become format 2 as well: `path` becomes `read_from` and holds the whole URL
the file was read from. The file name the Image Builder needs is its last part.

**The scripts.**

| # | Today | Becomes |
|---|---|---|
| 1 | Three copies of "fetch an archive and check it": `openwrt/lib.sh:28–51`, `openwrt/build-mips.sh:51–61`, `tests/vm/package.sh:20–30` | One function in `lib.sh`, used by all: given a hash, it returns a local file with that hash, from the store. The store is `ENKRNETT_STORE` when set (a directory or an address), else `openwrt.store` of the lock |
| 2 | The local cache `openwrt/.cache/mirror/<path>`, and archives under several names | `openwrt/.cache/store/<hash>` for every file. A file in it is used only when its hash matches |
| 3 | An unpacked archive is "the first directory that matches `openwrt-sdk-*`" (`build-mips.sh:52`, `tests/vm/package.sh:23`, `tests/vm/successor.sh:38`, `lib.sh:42`) | Unpacked under a directory named by the archive's hash. A tree from another archive cannot be picked up |
| 4 | `ENKRNETT_SDK_DIR`, `ENKRNETT_SDK_DIR_X86`: a build can be pointed at any tree | Gone. `ENKRNETT_CACHE_DIR` moves the whole cache, and is the one variable for that |
| 5 | `openwrt/build-image.sh:75–90`: packages by path from `ENKRNETT_MIRROR` or the download tree | Each package by its hash from the store, placed in the Image Builder under its file name |
| 6 | `openwrt/build-image.sh --live` (lines 36, 64–70, 106, 172) and the refusal of such a build in `release-assemble.sh:51` | Gone. A package is added to a profile by a relock, not by a build that reads the feed |
| 7 | `ENKRNETT_MIRROR`, and the word "mirror" for the project's copy | Gone from scripts, comments, workflows, the two contributor pages and `docs/src/design/build.md`. The note of `tests/traceability.py:137` is rewritten to what the build does now, and the table generated again |

After this step no script but `openwrt/lock-packages.sh` and `tests/vm/image.sh` contains or
reads an address from which a file of a build could be fetched: OpenWrt's download host, a
feed, a copy of either. Where OpenWrt's *source* is to be found is not such an address, and the
offer goes on naming it. `tests/vm/image.sh` is the one exception on record: the test VM's
image is still assembled from the feed of the day, and comes under the lock in package
`005 / baseline-25-12-7`. Do not change it here.

**CI.**

| # | What |
|---|---|
| 1 | The jobs `mips` and `images` of `ci.yml` run with OpenWrt's download host unreachable, by a means that makes a fetch from it fail at once. In `vm.yml` the same holds from the step after `tests/vm/image.sh` on |
| 2 | In each of the three places a step follows that tries that host and **fails the job when it answers**. It stays: a block that is not in force must not pass unseen |
| 3 | The caches of OpenWrt's files and trees are removed (`ci.yml:110–114, 137–143`; `vm.yml:52–59`). Every run fetches what it reads from the store and unpacks it. A cache is what hid the hole this package closes; without one, every push shows that the store answers for what a build reads |
| 4 | No job holds a credential for the store |

Show the step of row 2 failing once, locally: run it where the host is reachable. A job that
can run its build with no network at all once its files are fetched does more than row 1 asks,
and may; it is not required.

Shown once, locally, through the guard for heavy runs: `ENKRNETT_STORE` names a directory, the
network is off, and an image of one device profile builds.

**Before the branch reaches `main`.** Both workflows change in this step, and a workflow can
only be tried where it runs. So the branch is proven first, in this order.

| # | What |
|---|---|
| 1 | Locally, from the store, through the guard for heavy runs, one at a time: `openwrt/build-mips.sh --package --twice`; the images of all three profiles; the VM chain as `vm.yml` runs it. The daemon has the hash it had |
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
| 3 | The archives enter `inputs.json` by hand | They still do; `store.sh add` puts them into the same store directory |
| 4 | — | A resolved package whose recipe directory is not under `feeds/base/` stops the relock, which names it. No locked file comes from another feed today; what `source.feeds` records for one is decided when one is wanted |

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
| 1 | `openwrt/release-assemble.sh` runs `store.sh check` against the store a build would read (`ENKRNETT_STORE`, else the address in the lock) before it assembles anything, and stops when it fails |
| 2 | With `--offline-store DIR` it runs the same check against that directory as well, stops when it fails, and writes into the build report that both places answered. Without the option the report's line says "the offline place was not checked" |
| 3 | `docs/src/contributors/releasing.md` §3: nothing is signed until both checks passed (ENK-BUILD-015) |

There is no option to leave the first check out. In CI it fetches the whole lock on every push;
that is accepted.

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
| The test VM's image from the lock; the three firmware packages out of its set | The same, step 5 |
| The source archives of the packages in the store | Not decided |
| The other gates of CI; the image build's dependence on its host | Package `013 / ci-and-build-gates`, next. Its step 5 was written before this package and is narrower now |
