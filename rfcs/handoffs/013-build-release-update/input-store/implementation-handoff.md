# Work package 013 / input-store — implementation handoff

**RFC.** [`013-build-release-update`](../../../accepted/013-build-release-update.md),
ENK-BUILD-008; the design is the owner's decisions D-25 and D-26 of 2026-12-29, written down
in [RFC 018](../../../proposed/018-amendments-from-implementation.md) §1.9. Read §1.9 first:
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
**Size.** L, in six steps, with one hand-over in the middle that is not the team's.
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
| A written offer to send the source to whoever asks, for three years | The source itself, in the store beside the files, and a document that says where each part is |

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
| 2 | Creates the release `TAG` as a **draft**. Uploads every file of the lock as an asset named by its hash, one after the other and not faster than the host allows (below). Then `INDEX.tsv` (the output of `index`) and `SOURCE.md`, last |
| 3 | With `--resume`, in a draft: an asset that is complete and whose name is a hash of the lock stays. An asset that is incomplete, or whose bytes do not have the hash it is named by, is removed and uploaded again. The two named files are always made again. An asset that is none of these stops the run, which names it |
| 4 | Downloads every asset of the draft and checks it against the lock |
| 5 | Only then publishes the release, not marked as latest, and prints the address that goes into the lock: `https://github.com/REPOSITORY/releases/download/TAG` |
| 6 | When the host refuses (an answer of the 400s: a limit, a right that is missing, a name that is taken), it stops at once with the draft as it is, prints what the host said, and says that `--resume` goes on. It never sends a refused request again by itself |
| 7 | When an upload fails by the host's or the connection's fault (an answer of the 500s, or none), it removes what that try left in the draft under the file's name, whatever its state, waits, and tries again: three tries in all, then it stops as in row 6 |
| 8 | When the request that publishes fails in that way, the tool does not know whether the release is published. It reads the release and says what is true: published, with the address, ending well; or still a draft, with `--resume`. It never says "nothing is published" of a release it has not read (added 2026-12-30) |

It never touches a published release, and removes nothing but a wrong or incomplete asset of a
draft.

**How fast.** The host documents two limits on requests that create content: "in general" 80 a
minute and 500 an hour, counted for the account and not for the tool, and subject to change. It
does not say whether the upload of an asset is such a request. The tool takes it as one, and
puts at least 8 seconds between the start of one request that creates or removes something and
the start of the next: at most 450 an hour, in one run or over several. A publication of the
present lock then takes about an hour and a half. That is the price of a run that does not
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

### Step 2a — The source of what the store holds

On the local branch, directly after step 2; step 3 is rebased onto it. The design is RFC 018
§1.9, *The source*: the store holds the source of its files, by hash, and the project makes no
written offer. Nothing of a lock entry changes in this step either.

"The files of the lock" means, from here on: the inputs (step 1) **and** the source files that
`openwrt/lock/source.json` names. `check`, `index` and `publish` cover both, with no new
command and no option to leave one out. A build still fetches only what it reads.

In the output of `index`, the fourth field of a source file is: for a tree, OpenWrt's
repository and the commit; for a target's record, its `read_from`; for a source archive, the
tree whose recipes name it, one line for each such tree.

**Measure first.** Make the set once, into a scratch directory, before anything is written to
last. Put the figures in the report (*The source set*) and hand them to the architect; nothing
is published before they are read. Go on with the rest of the step meanwhile, unless one of
these is met. Then stop and report.

| Stop when | Why |
|---|---|
| The files of the lock and the two documents number more than 1000, or one file is 2 GiB or larger | The host's limits for one release |
| The version a recipe states in the bound's tree differs from the version of a locked package of the feed | That tree is then not the package's source; which revision is, gets decided with the package at hand |
| A fetched archive for which no recipe gives a SHA-256 | It was not checked against anything |
| `version.buildinfo` of a target does not state the lock's `target_revision`, or that short form abbreviates no commit of the branch, or more than one | The first tree would not be the right one |

**The record.** `openwrt/lock/source.json`, written by the tool and never by hand.

| Part | Content |
|---|---|
| `repository` | The address of OpenWrt's repository the trees were read from |
| `trees` | One entry for each revision the package locks name (`target_revision`, `feed_revision_not_later_than`): `commit`, the whole commit id; `file`, `openwrt-<commit>.tar`; `sha256` |
| `targets` | For each target of `inputs.json`: OpenWrt's three records of its build (`config.buildinfo`, `feeds.buildinfo`, `version.buildinfo`), each with `file`, `sha256` and `read_from` |
| `archives` | Every source archive: `file`, as the recipe names it; `sha256`; `trees`, the commits whose recipes name it. Sorted by file name; a file that both trees name is one entry |

**The tool.** One script (suggested: `openwrt/lock-source.sh`). A person runs it; no build and
no workflow does. With the relock it is the only thing that reads OpenWrt (ENK-BUILD-014).

| # | Does |
|---|---|
| 1 | **The trees.** Fetches each commit from OpenWrt's repository and writes it with `git -c tar.umask=0022 archive --format=tar --prefix=openwrt-<commit>/ <commit>`. Made twice, the bytes are the same: show it. (Tried by the architect with the two commits of the present lock: about 64 MB each) |
| 2 | **The targets' records.** Fetches the three files of each target from the release's download tree and checks `version.buildinfo` against the lock |
| 3 | **The point release.** In the first tree, unpacked, for each target: OpenWrt's `config.buildinfo` as the configuration, then OpenWrt's own `make download`, **and after it each of its four steps by itself** (`tools/download`, `toolchain/download`, `package/download`, `target/download`), each with its exit status checked. Every file this leaves in the download directory is a source archive. A few programs of the host are compiled first (`flock`, `zstd` and what they need, and what the configuration step builds); nothing for a target |
| 4 | **The feed's packages.** In the second tree, unpacked: for each recipe directory that a package read from the feed states (`origin`; `feeds/base/X` is `package/X`), first the comparison of versions, in the form the package file carries, as OpenWrt's own metadata of the tree gives it; then OpenWrt's own download of that recipe |
| 5 | **The notices.** For every entry of `notices.json` (below): the archive it names is in the record, and the notice file is byte for byte the named files of that archive. Stops otherwise |
| 6 | Adds every file to the store directory with `store.sh add` and writes `source.json`. A second run over the same lock writes the same file |

Why each step by itself: OpenWrt's `make download` joins its four steps so that only the last
one's exit status is left, and it ends well although a fetch failed in an earlier one. The team
found this in the first measurement, where an archive of 152 MB was missing after a run that
had ended well. A record written on that status alone could lack a source.

In step 3 of this table the configuration names packages of other feeds (the web interface of
OpenWrt, for one). Those feeds are not there, so the lines fall away. That is right: no file of
the store comes from them, and the relock stops at one that would (step 4, row 4).

OpenWrt's build checks each archive against the SHA-256 of its recipe as it fetches. Do not
replace that check by one of your own, and do not fetch an archive in any other way.

**The notices.** A package that states no licence is passed on under a notice, and the notice
has to go with it.

| | |
|---|---|
| The text | `openwrt/lock/notices/<package>.txt`: the notice, word for word, as it stands in the source archive the package was built from. Nothing added, nothing left out |
| Where it was read | `openwrt/lock/notices.json`: for each package the `archive` (its SHA-256, as in `source.json`), the `members` (the files in it that the text is, in order), and `read_on`, the day of the decision |
| Who decides | The owner, on the architect's reading of the conditions: that the package may be passed on, and which files of the archive are its notice. No tool decides either, and neither does the team |
| Who writes | The team, from that decision: the named files are taken out of the archive by a command, unchanged, and `notices.json` is written from the decision. The tool then compares them byte for byte, so nothing rests on the copying |
| When the answer is no | The package is not to be in the lock. Stop and report |
| Today | Three: `bnx2-firmware`, `i915-firmware-dmc`, `r8169-firmware`, of the collection `linux-firmware` in the version the lock names. Its file `WHENCE` says which licence file belongs to which firmware file. The report quotes the lines of `WHENCE` that were followed |

**The document.** [source-document.md](./source-document.md) has its fixed words, for the store
and for a release. `SOURCE-OFFER.md` becomes `SOURCE.md`; a release's `source-offer.md` becomes
`source.md`; the script is named for what it makes. The sentence about an SDK's `LICENSES/`
directory goes: it was the architect's and is not true (that directory holds the licences of
OpenWrt's build system, not of the programs in the archive).

A release's `source.md` names the store as the place of the source, so it is refused for a lock
that names no store, and `release-assemble.sh` with it. No lock names one before step 3. That
is right for a branch that reaches `main` only together with step 3; the tests of this step
give the function a lock that names a store.

**`publish`,** besides the new name of the document: before it creates anything it counts the
files of the lock and refuses more than 998, or a file of 2 GiB or more, saying which limit.
It keeps the pace and tries a failed upload again, as rows 6 and 7 of its table in step 2 say.

**Tests,** under `tests/build/`, without a network: the document from a lock with a record and
a notice; the refusal without the notice, naming the package; the refusal when the notice file
differs from the archive's member by one byte; the refusal of `publish` at the limit; `check`
failing on a missing source file as on a missing input. For `publish`: an upload answered with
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

You then receive the store's address. Run `store.sh check ADDRESS` yourself and put the output
in the report.

### Step 3 — A build reads the store, and only the store

On the local branch, on top of step 2a.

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
feed, a copy of either. Where OpenWrt's *source* is to be found is not such an address: the
tool of step 2a reads it, and no build runs that tool. `tests/vm/image.sh` is the one exception
on record: the test VM's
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
| 5 | — | A resolved package that states no licence and has no notice (step 2a) stops the relock, which names it |

The order of a relock, written into `docs/src/contributors/releasing.md` §1 in the same
commit: relock; the source of the new lock (the tool of step 2a); `store.sh check` on the
directory; `store.sh publish`; `store.sh check` on the address; the address into `inputs.json`;
only then the commit that changes the lock.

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

There is no option to leave the first check out. In CI it fetches every file of the lock on
every push, the source included; that is accepted, and it shows on every push that the source
is still where the document says. The report gives the time it takes.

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
