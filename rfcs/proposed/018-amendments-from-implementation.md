# RFC 018 — Amendments from implementation, 0.1.0 to 0.3.0

**Status.** Proposed
**Tracks.** The deviations recorded by releases 0.1.0 to 0.3.0 and by the design documents, and
the review of the project at 0.3.0 (2026-12-28). Owner's decisions D-21 and D-22 of that date,
and D-25 and D-26 of 2026-12-29, and D-27 and D-28 of 2026-12-30.
**Touches.** RFC 002, 003, 004, 005, 010, 011, 012, 013, 014, 015, 017. Specification chapters
2, 5, 6, 8, 9, 11 and 14, and the requirement tables. Identifiers keep their numbers; new
requirements continue each area's numbering.

Terms are defined in [RFC 001](../done/001-scope-people-vocabulary.md) as amended.

## Summary

Three releases were built from the accepted RFCs. Where the work departed from the text, the
release notes said so and promised an amendment RFC. This is that RFC. It does three things.

1. It settles each recorded deviation: the text is changed to what was built, or the deviation
   is **reverted** and the requirement is built as written (§1).
2. It adds or changes the requirements that the review of 0.3.0 found missing or wrong, where
   the correction is a decision and not only a repair (§2).
3. It makes the documents say what exists: chapter 14, the repository layout, the size budgets
   (§3).

Two subjects are left to their own RFCs because each is a design, not an amendment: the boundary
between the daemon's user and root (RFC 019), and what a device image contains at first boot
(RFC 020). §4 lists what this RFC hands to them.

Nothing here is in force until the owner accepts it. On acceptance the specification is
rewritten in the same commit (ENK-SCOPE-006) and the work packages that build §1 and §2 may
start.

## 1. The recorded deviations

*Accept* changes the text to what was built. *Revert* keeps the text and schedules the work.

| # | Accepted text | What was built | Decision |
|---|---|---|---|
| 1 | The daemon serves the UI on port 80 of the management address (RFC 003; ENK-CFG-025) | The daemon listens on port 8080; an owned firewall redirect brings port 80 to it, because the platform grants the capability to bind a low port only inside a jail | **Accept.** §1.1 |
| 2 | The setup network has `enk_setup` network and DHCP sections of its own (RFC 011 §3, as amended by RFC 016) | The setup Wi-Fi is a `wifi-iface` on the management network: two interfaces cannot hold one address, and ENK-MGMT-007 asks for the same address in both states | **Accept.** §1.2 |
| 3 | A snapshot of the owned sections' previous content (ENK-CFG-006) | The previous settings document; the sections are a pure function of it (ENK-CFG-001) | **Accept.** §1.3 |
| 4 | The change state `validating` (RFC 015) | Validation is complete before the answer is sent; the state is never seen | **Accept, and remove the word.** §1.4 |
| 5 | "A port scan of the device from the guest network" in the health check (ENK-CFG-025) | The kernel's tables of bound sockets; the scan from a guest station is a test | **Accept.** §1.1 |
| 6 | Every `wifi-device` section is owned (chapter 6 §6.3); channel, width and bands are chosen by the daemon (§6.2) | The daemon adds the country to every radio section and leaves the platform's channel and width; a change to them by hand is not drift | **Accept.** §1.5 |
| 7 | The health check verifies the effective state, PMF and mode included (ENK-CFG-007, ENK-OWE-009) | The health check asks whether a network of each expected name exists. PMF and the mode are not read back | **Revert.** §1.6 |
| 8 | `update/check` takes `{}` (RFC 015) | It also takes `{"enable_checks": …}`, the owner's switch of ENK-UPD-008 | **Accept, narrowed.** §1.7 |
| 9 | The reasons of a failed update (RFC 015) | One more: `install_failed` | **Accept.** §1.7 |
| 10 | The daemon verifies the image (ENK-UPD-003) | The root side verifies it a second time from a copy the daemon cannot reach | **Accept**; RFC 019 extends it |
| 11 | What a device profile declares (ENK-TIER-002) | Also an `update` block: the free memory an installation needs and how long it takes | **Accept.** §1.8 |
| 12 | Packages come from the project's pinned mirror (ENK-BUILD-008) | They are read from OpenWrt's download tree by the path and hash the lock names | **Revert, and designed again.** The download tree moved under the lock in 2026-12; a mirror cannot be built of a tree that moves. An input store addressed by hash, for the packages and their source; OpenWrt's Image Builder and SDK are read from OpenWrt by hash and are not passed on (owner, D-25 to D-28). §1.9 |
| 13 | One guide in every language of the UI (ENK-INST-001) | English only; Japanese is a future plan (owner, 2026-11-27) | **Accept.** §1.10 |
| 14 | The setup network's name ends with four characters of the label address (ENK-OWN-004) | The name is `Enkrnett Setup XXXX` | **Accept**, with §2.6 |
| 15 | The Japanese sentence of `update.failed.wrong_baseline` (RFC 017 §5.6) | Corrected in the catalogue: the RFC's sentence used a word its own list forbids | **Accept.** §1.11 |
| 16 | The browser harness runs an iOS Simulator and an Android emulator (roadmap, M1) | Playwright with Chromium and WebKit at phone size, against the mock daemon | **Accept.** §3.1 |
| 17 | The device reports for each hardening item whether it is met (ENK-HARD-006) | Two items are reported "not met" always, because the daemon cannot observe them | **Not accepted.** Left to RFC 020, §4 |
| 18 | Bands follow the device profile and the country (chapter 6 §6.2) | The first 2.4 GHz radio only | **Accept as the state of 0.3.x**, with its reason (owner, D-22). §1.5 |
| 19 | The device chooses again when the uplink's subnet changes (ENK-TOPO-003) | A network that was moved stays where it is until it collides again | **Accept.** §1.12 |
| 20 | No listener but on the management address (ENK-CFG-025) | During a move of the management network, the daemon's own listener on the address it is leaving is not counted | **Accept.** §1.1 |

Rows 16 to 18 were in no release's list of deviations; row 18 was written nowhere.

### 1.1 The listener (rows 1, 5, 20)

**ENK-CFG-025, new text.** The daemon shall bind its HTTP listener to the management address
only, on an unprivileged port, never to all addresses. An owned firewall redirect shall bring
port 80 of that address to it. The health check shall read the kernel's tables of bound sockets,
IPv4 and IPv6, and fail on any listener on port 80 or on the daemon's port that is bound to
another address; while the management network moves (ENK-TOPO-006), the daemon's own listener
on the address it is leaving is not counted. *Verification:* test; the scan from a guest station
is the isolation suite, M-8 row 3.

### 1.2 The setup network (row 2)

Chapter 6 §6.3 and RFC 011 §3: the setup Wi-Fi is the `wifi-iface` section `enk_setup`, attached
to the management network `enk_mgmt`. There are no `enk_setup` network or DHCP sections. The
consequence is stated where it matters, in §2.5: the two networks cannot be told apart by
address.

### 1.3 The snapshot (row 3)

**ENK-CFG-006, new text.** Before writing the owned sections the daemon shall persist the
previous settings document and a pending marker, both on flash, each written to a temporary file
and renamed into place.

### 1.4 `validating` (row 4)

A state that no client can ever observe is a word that means nothing. `validating` is removed
from the `change.state` enumeration, from chapter 9 and from the catalogue. ENK-CFG-005 is
unchanged: validation is complete before anything is written.

### 1.5 Radios and bands (rows 6, 18)

Chapter 6 §6.2, new sentence: *The country is set by the daemon on every radio (ENK-CFG-003).
The channel and the width are the platform's. The band is named by the device profile.*

Chapter 6 §6.3: a `wifi-device` section is not owned. The daemon sets its `country` and nothing
else in it; another change to it is not drift.

**ENK-TIER-002** gains: *…the radios with their bands and interface limits, and the band
Enkrnett uses…*. The code no longer takes "the first 2.4 GHz radio it finds".

**The state of 0.3.x, recorded:** every shipped profile names 2.4 GHz, and a second radio stays
off. The reason: part of the 5 GHz band is for indoor use only and part needs radar detection;
a device that turns it on by itself, in a place it cannot know, is a regulatory question, and
the legal answer for the first market is outstanding (ENK-RF-005). Dual band is decided by an
RFC when the device measurements (M-4) and that answer exist. Nothing built meanwhile may assume
one radio.

### 1.6 The health check (row 7): reverted

The review found what follows from this deviation (review finding F-5): the check runs before
the radio has changed and never asks whether a network that should be gone is gone. A new
management Wi-Fi password can be confirmed with the old one, and the status can say "Encrypted
only" while an open network is on the air.

**ENK-CFG-007 stays as accepted** and is built as written, in two steps:

| Step | What | Where |
|---|---|---|
| 1 | The check starts when `network.wireless status` reports the reload finished. It compares the complete set of running networks, by interface, with the settings: every expected one present, nothing else present. The reported mode comes from what runs. A failed disconnection of the management stations is a failed health check. | The daemon; work package `011 / transactions` |
| 2 | PMF and the key management of each network are read from the running access point's own configuration. The platform does not offer them over ubus to an unprivileged caller. | The root side of RFC 019 |

**ENK-API-022** gains one sentence: *"Accepted" is the moment the connection was accepted by the
operating system, not the moment the daemon began to serve it.*

### 1.7 The update shapes (rows 8, 9)

`update/check` takes `{}` or `{"enable_checks": true}`. With the field, the device first turns
its own checks on (ENK-UPD-008) and then checks. `false` is refused as `invalid`: the UI offers
no way to turn checks off, and an API should not have a switch position nobody can reach. Erase
returns the device to its default.

`last_result.reason` gains `install_failed`: the root side did not write the verified image;
nothing changed.

### 1.8 The profile's `update` block (row 11)

**ENK-TIER-002** gains: *…and, for updates, the free memory an installation needs and the time
it takes on that device.*

### 1.9 Where a build's files come from (row 12): reverted, and designed again (owner, D-25 to D-28)

**What was found.** The deviation assumed that a release's download tree stands still. It does
not, and not by accident: the package directories under `releases/25.12.5/`, under
`releases/25.12.7/` and `releases/packages-25.12/` are one directory, the feed of the series,
and it moves with every point release and between them. Of the 317 files the lock of 0.3.0
names, 123 come from that feed. Since 2026-12-17, 50 of them are gone, and at least one was
replaced by other bytes under the same name and version. The hash check did what it is for and
stopped the build; since 2026-12-28 the `images` job of CI fails for this reason, and release
0.3.0 can be rebuilt only from the copy a workstation happened to keep
(`docs/src/contributors/upstream-watch.md`, the entries of 2026-12-28 and 2026-12-29).

Three more things follow from the same fact.

| # | Found | Follows |
|---|---|---|
| 1 | A build reads archives besides the packages, the Image Builders and SDKs, from upstream only. The lock of 0.3.0 names six; one of them no script reads. All six still have the hashes of the lock: the directory of a point release's targets has not changed since OpenWrt wrote it | They are OpenWrt's tools, and they stand still. A build goes on reading them from OpenWrt, by the hash in the lock (*What the project passes on*, below). The one no script reads leaves the lock |
| 2 | The revision the lock records for the offer of source is the tag's. It did not build at least 14 of the base packages of each image | The record is made from the packages themselves |
| 3 | An image is the point release in its kernel and target files, and the series as read on the lock day in its base packages | The lock says so |

**Why not the mirror of the accepted text.** A mirror is a second place for the same tree under
the same paths. The tree is not a fixed thing, and a path does not name bytes. And the accepted
design made the mirror an option of the build, with the live tree as the default: the unsafe
path was the one taken when nothing was set.

**What is built instead: the input store.** Its contract is one sentence. *Given a SHA-256, the
store returns the bytes that have it:* `<store>/<64 hexadecimal digits>`. It has no tree, no
index, no names and no versions. A directory of files named by their hash is a store; so is any
address that serves one. Where a store is published, two files for people lie beside it: a list
of what it holds, and a document that says where the source of each file is. No build reads
them.

| # | Rule | Reason |
|---|---|---|
| 1 | The lock stays the only authority: a file is what its SHA-256 in the repository says | The store is never trusted. Whoever controls it can withhold a file, never alter one |
| 2 | The store is addressed by hash and by nothing else | It cannot hold two things under one name, cannot be out of date, cannot disagree with the lock |
| 3 | Only the relock reads OpenWrt's feed. A build reads its packages from the store and from nowhere else; there is no fallback | "Never from the live feeds" holds by construction, not by a setting. A missing file stops the build and names the hash |
| 4 | The store holds every package a build reads. It does not hold OpenWrt's Image Builder and SDK: a build reads those from OpenWrt, at the address and under the SHA-256 the lock names | Rule 3 could not hold otherwise for the packages. The two archives are another matter (*What the project passes on*, below) |
| 5 | A lock and its store are made together; the commit that changes the lock reaches the trunk after the store answers for it | A lock that cannot be built cannot reach the trunk |
| 6 | Nothing is removed | No rule is needed about which release is still installed somewhere |
| 7 | Public; reading needs no credential | By rule 1 there is nothing to protect. The images contain these files, so whoever receives an image is owed them and their source in any case |
| 8 | Two places: the public one, and one offline with the owner, which a build can be pointed at. The offline place holds the Image Builder and SDK archives as well | Neither an account nor a disk is a single point; the second copy is tested by use. With the offline place a release can be built again with no network, and without OpenWrt |
| 9 | The store holds the source of what the project passes on, public from its first file (*The source*, below) | Publishing the store distributes the programs in it. Whoever distributes a program must be able to give its source, and must not need another's server for that |
| 10 | The word is *input store*. In the lock, the upstream address of a package is kept as where it was read from, and is no longer where it is fetched. The address of an Image Builder or an SDK is where a build fetches it | A reader of the lock sees the two as two things |

Files named by hash and without an index cannot serve as a package feed. Nobody can point a
device's package manager at the store by mistake.

**What the project passes on, and what it only uses (owner, D-27).** The first design of the
store, and the first measurement of its source, put the Image Builders and SDKs into it beside
the packages. Before the first publication that was weighed against what it obliges, and it did
not hold.

| # | Found | Why it cannot stay |
|---|---|---|
| 1 | Of the 3.16 GB measured, the packages are 13 MB. The six archives are 1.02 GB, and 0.99 GB more is source that is there only because of them | The store exists for the packages: they are what moved under the lock |
| 2 | Nobody can say what exactly an Image Builder or an SDK was built from. The rule had to take every archive that OpenWrt's build fetches for a target, 135 in all | Among them: one that carries no licence and is the source of no file of the store; a second firmware collection; vendor drivers; the source of a compiler of which nothing is in any file of the store. A store that calls all of that "the source" says more than is true |
| 3 | An Image Builder holds some 2,600 files and an SDK some 36,500. One file found inside an Image Builder, a part of boot loaders for other devices, has no licence | To publish an archive is to answer for all of it. Nobody has read these, and nobody reasonably can |
| 4 | The directory of a point release's targets stands still. OpenWrt writes it once, with a signed list of its files; the archives of every release back to 17.01 are still served at their first address (asked 2026-12-30) | The reason for the store, a feed that moves, does not apply to these files |

So the project draws one line, the line it already draws for every other tool it builds with.

| | What an image is made of | What a build only uses |
|---|---|---|
| Of OpenWrt | The packages; the kernel and the three packages that an image takes out of the Image Builder | The Image Builder and the SDK, as archives |
| The project | Passes it on: in its images, and the packages in the store | Does not pass it on |
| A build reads it | The packages from the store, by hash | From OpenWrt, at the address the lock names, checked against the lock's SHA-256 before use |
| Its source | In the store, and exactly that (*The source*, below) | OpenWrt's to give |
| Kept by the project | In the public store and in the offline place | In the offline place only |
| Treated like | — | The Rust toolchain, the crates and the UI's packages, which are read from their makers under a lock |

What this gives up is said plainly. A build reads files from OpenWrt's server again: five, fixed
and checked, where it was 312 that moved. A day on which that server does not answer is a red
day in CI. A stranger who builds an old release depends on OpenWrt still serving its archives;
the project does not, having the offline place. If OpenWrt's keeping of its release files ever
fails, the store can take them in then: it returns a file given its hash, whatever the file.
The other direction is closed, because a release of the store cannot be taken back.

**What CI keeps between runs (owner, D-30).** The paragraph above was written before its cost
was measured. With the first push after it, on 2026-12-30 and 31, OpenWrt's download host gave
CI's runners 50 to 150 KB/s. A run reads 795 MB of archives. The trunk needed five attempts to
turn green and then stayed red on a commit with nothing wrong in it. A trunk whose colour tells
how another project's server is doing says nothing of the commit, and every run asked OpenWrt's
volunteers for 795 MB again.

So CI may keep the five archives between runs, as it has always kept the other tools this section
sets beside them, the Rust toolchain, the crates and the UI's packages.

| | |
|---|---|
| Kept | Each Image Builder and SDK archive of the lock, under its SHA-256, as soon as it has that hash |
| Used | Only when its bytes still have that hash. A copy that has not is fetched again from OpenWrt |
| Never kept | A package, and anything unpacked. That the store answers for the packages is what every run proves, and a kept package is what hid the hole of 2026-12 |
| A run reads OpenWrt | Only for an archive CI holds no copy of: the first run after a lock names a new one, which is the proof ENK-BUILD-014 asks of that commit, or after CI's host dropped its copy |
| Looked after | CI's host drops a copy that no run took for more than seven days, and writes no key twice. So a scheduled run, more often than that, takes each copy, fetches one that is gone, and fails on one whose bytes have not its hash, naming it. A quiet week then does not leave the next commit to read 795 MB from OpenWrt, and a wrong copy is not fetched over in silence for ever |
| Who can read the copies | Whoever can open a pull request. They are OpenWrt's public files, and nothing of the project's |
| Who can write one the trunk reads | Only a run on the trunk. And a copy is never trusted: the hash is checked on every use |
| What the runs no longer show | That OpenWrt still has each archive. A scheduled reading stands in for it: OpenWrt's own list of hashes beside the archive names the file with the lock's hash. That shows the directory stands and the file is unchanged by OpenWrt's own account. It does not fetch the file: asked for one byte of an archive, the host was as slow and uneven as for the whole (2027-01-02) |

Nothing else of the line above moves. The archives are in no public store and are published
nowhere; a copy in CI is a working copy at the project's service provider. A build outside CI
reads them from OpenWrt, or from a whole store.

**What CI keeps of a build (owner, D-29).** From 2026-11-26 the job that builds the images
uploaded the whole release directory as an artifact of the run, the images in it. An artifact of
a public repository can be fetched by anyone with an account at the host, for 90 days. That was a
second door beside the signed release, which nobody had decided, while the project says that no
image is published (ENK-RF-005). It was found on 2026-12-31, and the artifacts were deleted on
2027-01-01.

| | |
|---|---|
| CI keeps of a build | Its record: the documents of the release directory, which are the hashes, the manifests, the reports, the lock and the document about the source |
| CI does not keep | Any file whose hash the record lists: no image, and not the project's own package |
| Why that is enough | The lock builds every image again, byte for byte. A release is signed from a rebuild on a second host whose hashes equal the record's |
| A file that one job hands to the next | Kept for the shortest time the host allows, one day. It is the project's own program and nothing of a device |

*How a build is pointed.* Without a setting it does what the lock says: the packages from the
lock's store, the two archives from OpenWrt. Pointed at a store of one's own (a directory or an
address), it reads everything there, the two archives as well, and nothing anywhere else: that
is the offline place, and it is a store the relock has just filled. In neither way is there a
second place to fall back on.

*What an image takes out of the Image Builder.* The kernel, with its device tree and its
loader; the packages `base-files`, `kernel` and `libc`; and, in an image for x86, GRUB's boot
images. Each has its recipe in OpenWrt's tree, and its source is held like a package's. A
profile whose image would take anything more, a boot loader of a device for one, is admitted
only when the recipe of that part is named with the profile and its source and licence have
been read: the unlicensed file of row 3 sits in exactly such a part.

**The source (owner, D-26).** The accepted text asks for a *written offer* of source: a promise
to send the source to whoever asks, for three years. Before the store's first publication the
promise was checked against what stood behind it, and it did not hold.

| # | Found | Why it cannot stay |
|---|---|---|
| 1 | The project held none of the source it promised | To keep the promise it would have needed OpenWrt's servers for three years: the dependence this section removes for the files themselves |
| 2 | A request needs a postal address and a payment, and the only place to ask was a public issue tracker | Nobody should have to post those in public |
| 3 | The offer was made to those who "cannot reach" the public addresses | The licence asks for an offer to any third party, without a condition |

So nothing is promised. The project keeps the source of what it distributes, by the same rule
as the files: by hash, in the store, public.

| | The source of a lock |
|---|---|
| OpenWrt's source tree | One archive for each revision the lock names: the revision of the point release, and the bound for the feed's packages. Each is made from OpenWrt's repository by a command the document states, so that anyone can make the same bytes and compare |
| The build configuration | OpenWrt's own record of the build of each target: `config.buildinfo`, `feeds.buildinfo`, `version.buildinfo` |
| The source archives | For every locked package, and for what an image takes out of the Image Builder: the source archive of its recipe, fetched by OpenWrt's own build in the tree it was built at. Each recipe is fetched by itself, under a configuration that selects the lock's packages and nothing more, and the record says which recipe fetched which archive. With them the kernel's archive, and those parts of the toolchain whose code is compiled or linked into every program: the compiler, the C library and the hardening headers |
| What a recipe fetches beside its own source | Some recipes fetch a further archive for single packages of theirs, whatever is selected: the recipe of the wireless stack fetches two archives of another maker's firmware, for two drivers. For each such archive the lock records which packages it is for, from a reading of the recipe. It is held when one of them is locked, and not otherwise. The tool stops at a further archive that has no such record |
| What is not held | An archive that is the source of nothing the project passes on |
| Where | In the input store, each file under its SHA-256. A release of the store holds the packages and their source side by side |
| The record | `openwrt/lock/source.json`, beside the lock: every source file with its name and its SHA-256. The store's tool treats these files as it treats every other: it checks them, lists them and publishes them |
| Who reads upstream | The relock, as for the files (rule 3). No build reads a source file |

A recipe names its archive by SHA-256, OpenWrt's build checks that number as it fetches, and
the store keeps the file under the same number. Whoever reads a recipe in the tree holds the
address of its source.

*How exact it is.* For what was built at the point release, OpenWrt records the revision, and
the first tree is that revision. For a package of the feed OpenWrt records none: it was built
at the bound or before it. The relock therefore compares the version each such recipe states in
the second tree with the version of the locked file, and stops when they differ; what the
source of that package then is gets decided with the package at hand. A recipe that was changed
without a change of its version is not seen this way. The document says so, in those words.

*A package that needs a notice (owner, D-26 and D-28).* Three packages of the test VM's image
are firmware and state no licence. Each may be passed on only with a notice that accompanies
it. For such a package the repository holds the notice, word for word as it stands in the
source archive the package was built from (`openwrt/lock/notices/`), with the archive and the
file it was read from. A person writes it, having read the conditions; no tool judges a
licence, and a package that may not be passed on is not locked. The document prints every
notice in full and is not made while one is missing.

That rule asked what a package states, and so it did not reach three packages of the two device
images: drivers that state their own licence and carry the maker's firmware, which has other
conditions and exists in binary form only. They were found when every package file was opened
(2026-12-30), before anything was published. The rule is therefore put where a tool can find
its case without judging anything.

| A package needs a notice when | Found by |
|---|---|
| It states no licence | The lock: the field is empty |
| It installs a file among the firmware files (`/lib/firmware`), whatever licence it states | The package's own list of files |

The second line has no exception. A package whose file there is under the licence it states has
that licence as its notice, printed like the others: the database of radio rules is one. The
relock stops at a package of either kind that has no notice, and names it.

*The document.* `SOURCE.md` in a release of the store, and `source.md` beside the images of a
release of Enkrnett, made by one function from the lock and the record. It says what the files
are and of which day; names the licence each package states; says where each part of the source
is; says how exact that is; prints the notices; and names the project's issue tracker for the
one thing a reader may have to say, that something is missing or wrong. It promises nothing
that is still to be done, and asks nobody for an address.

**The requirements.** Each is due at 0.3.1.

**ENK-BUILD-007 (changed).** *The repository shall contain a lock of every input of a release:
the Image Builder and SDK archives with their addresses at OpenWrt and their hashes; the list of
OpenWrt packages with versions and hashes; the address of the input store; the Rust toolchain and the Cargo lock; the UI
package lock; the carried patches (RFC 011 ENK-CFG-004). The lock shall name no input that no
build reads, and shall state the day on which the series' package feed was read. The source
files of ENK-BUILD-016 shall be listed beside the lock, apart from the inputs.*
*Verification:* inspection.

**ENK-BUILD-008 (changed).** *Every package of OpenWrt that a build reads shall be taken from
the project's input store by its SHA-256, and from nowhere else. Of OpenWrt's own servers a
build shall read only the Image Builder and SDK archives that the lock names, and shall use
none before it has the lock's SHA-256. No build shall read a package feed. CI shall keep no
copy of a package between runs. It may keep the Image Builder and SDK archives that the lock
names, each under its SHA-256, and shall use one only when its bytes have that hash.*
*Verification:* CI: the build jobs bring the archives into place, then run with OpenWrt's
download host unreachable, and fail when it answers; on a schedule, a reading of OpenWrt's list of
hashes for every archive of the lock, and of CI's copies.

**ENK-BUILD-012 (changed).** *Every release shall publish, beside the images: the lock, the
hashes, the signatures, and a document that says where the source of every program in the
images is. The document shall be made from what each locked package states of itself (name,
version, the directory of its recipe, licence) and from the record of the source files. It
shall print in full the notice of every package that is locked with one, and shall not be made
while one is missing. It shall promise nothing that is still to be done. The same document
shall be published with the input store, from its first file.* *Verification:* release
checklist; the store.

**ENK-BUILD-013 (new).** *The input store shall return a file given its SHA-256, and shall be
addressed in no other way. It shall hold the packages of every lock that has reached the trunk
and the source files of ENK-BUILD-016, and no other file of OpenWrt. Nothing shall be removed
from it. It shall be public, and reading it shall need no credential.* *Verification:* CI, which holds no credential for it; inspection.

**ENK-BUILD-014 (new).** *Only the relock shall read OpenWrt's package feed, its repository
and the archives its recipes name. It shall verify OpenWrt's signatures on what it reads, write
the lock and the record of the source files, and place every file they name in a store. A
commit that changes the lock shall reach the trunk only after the public store answers for
every package of the lock and every source file, and OpenWrt's server for every Image Builder
and SDK archive.* *Verification:* CI on the commit that changes the lock; inspection of the
tool.

**ENK-BUILD-015 (new).** *The input store shall exist in two places: the public one, and one
offline with the owner, which shall hold the Image Builder and SDK archives of every lock as
well. A release shall not be signed until the public place answers for every package and every
source file of its lock, and the offline place for every file the lock names.* *Verification:* release checklist.

**ENK-BUILD-016 (new).** *For every lock, the input store shall hold the source of every
program of OpenWrt that the project passes on, in the store or in an image: OpenWrt's source
tree at each revision the lock names, OpenWrt's record of the build configuration of each
target, and the archives that OpenWrt's build fetches as the source of a locked package, of the
kernel, of the parts of the toolchain that are compiled or linked into programs, and of
whatever else an image takes out of the Image Builder, each under its SHA-256. It shall hold no
archive that is the source of none of these. The source shall be
public with the store's first file. A package that states no licence, or that installs a file
among the firmware files, shall be locked only with its notice in the repository.*
*Verification:* the store's check; inspection.

**ENK-BUILD-017 (new).** *No workflow shall publish an image of a device, or keep one where it
can be fetched after the run. What a workflow keeps of a release build shall be the documents
of the release directory, without any file whose hash they list. A file that one job hands to
the next shall be kept no longer than the shortest time the host allows.* *Verification:* a
test of the tool that writes the record; inspection of the workflows.

**One build is not yet under ENK-BUILD-008.** The image of the test VM is assembled from the
feed of the day (`tests/vm/image.sh`), so the VM tests run on the series' packages as they are
that day, which need not be the locked ones. It comes under the lock with the move of the
baseline (package `005 / baseline-25-12-7`), where every package is read on one day. Until then
it is an entry of the open-requirements register.

**The first place.** A repository of its own beside the project's, used only for its releases:
one release per lock, named by the OpenWrt point release of its archives and a serial
(`25.12.5-1`), each asset named by its hash, published as an immutable release. The project's
own releases are not used for it: the devices' update address is
`releases/latest/download/index.json` of the project's repository (§2.2), and a store release
that became "latest" by a slip would make the update check of every installed device fail. The
place is one address in the lock. It can change without a change of this design.

That host takes up to 1000 files in one release, and none of 2 GiB or more. The tool counts
before it creates anything, and refuses a lock that does not fit. Where such a lock's store
goes is decided when one is met. The host also limits how fast an account creates content, "in
general" to 80 requests a minute and 500 an hour, and does not say whether the upload of a
file counts. The tool takes it that it does and keeps below both, so that a publication takes
longer than its transfer and does not depend on the answer.

RFC 008 prefers OpenBSD for the mirror's host, and asks for the reason when it is not used. The
reason: the project has no host of its own yet (open question 2 of RFC 013 is unanswered), and
the trunk needs the store now. The preference is not given up. A store is a directory of files,
which `httpd` serves as it is; moving it there costs one address. The signing host is not
touched by this.

**What carries it.** Package `013 / input-store`, before every other package: it is the repair
of the trunk. It rests on ENK-BUILD-008 as accepted, whose purpose it keeps, and on the owner's
decision; it does not wait for the acceptance of this RFC. The verification of OpenWrt's
signatures (ENK-BUILD-014) and the test VM come with package `005 / baseline-25-12-7`.

### 1.10 The guides (row 13)

**ENK-INST-001, new text.** For every Tier 1 device the project shall provide one installation
file and one guide in English. A guide in each other language of the management UI follows as
the roadmap's *Future plans* say; until then the release notes state which languages exist.

### 1.11 The catalogue is the consolidated text (row 15)

The two catalogue files are to the sentences what the specification is to the requirements: the
consolidated text. A sentence still changes only by RFC; the RFC's table is the record of the
decision, the catalogue is what the product says. The differences between RFC 017 and the
catalogue at 0.3.0 are adopted as they stand:

| Difference | |
|---|---|
| `update.failed.wrong_baseline` (ja) | As the catalogue has it |
| `notice.p3` (en) | "the shop's or venue's own network" |
| `change.undone.health_check_failed` | The detail is appended by the code, not through a placeholder |
| `update.failed.health_check_failed` (en) | No placeholder and nothing appended: the sentence is complete without a reason |
| The menu | Four entries, not three |
| Twelve keys RFC 017 does not list | Adopted; RFC 022 reviews their wording |
| Three keys nothing refers to (`common.close`, `common.seconds`, `state.changed`) | Removed |

### 1.12 Renumbering (row 19)

Chapter 2, added to ENK-TOPO-003: *A network that was moved keeps its new subnet when the
collision ends.* An address that changes back by itself would cost the operator a second
surprise for no gain.

## 2. Corrections that are decisions

Each of these is a requirement that the review of 0.3.0 found missing or wrong. Plain repairs,
where the accepted text is right and the code is not, need no RFC and are not listed.

### 2.1 A download ends (ENK-UPD-010, new)

*The daemon shall abandon a check of the release index that has not finished within 60 seconds,
and a download of an image that has not finished within 120 seconds plus one second for every
32 KiB of the size the index states. An abandoned download is a failed update with the reason
`download_failed`; the device returns to `idle` and writes nothing.* *Verification:* test with a
server that stalls and one that trickles.

There is no *Stop* on the screen. The limit ends what a *Stop* would end, and one thing fewer
can be pressed at the wrong moment.

### 2.2 The address of the release index (ENK-UPD-011, new)

*The address of the release index is part of the release: it shall come from a file that the
release installs and that an update replaces. An option in the device's kept configuration may
override it and is absent by default.* *Verification:* test: after an update the address is the
new release's.

Today the address sits in a file that an update keeps, so no release could ever move an
installed device to another address. The address itself, the project's own site, remains the
owner's act (RFC 013, open question 2) and is due before anything is published.

### 2.3 Two names (ENK-CFG-027, new; ENK-CFG-016 changed)

**ENK-CFG-027.** *The management network's name shall differ from the guest network's name, and
from the guest network's name followed by `OWE`. Names are compared after normalisation
(NFC).* *Verification:* test; a field error on the name that was changed.

Phones would show one name with two kinds of security, and the hidden network of *Open to every
device* carries the guest name with that suffix.

**ENK-CFG-016**, changed part: *…no white space at either end (any character Unicode classes as
white space, which includes the full-width space); no control characters; none of U+200B,
U+2060, U+FEFF.* The joiners U+200C and U+200D stay allowed: some scripts and many emoji need
them.

### 2.4 The first start after an update (ENK-UPD-005, ENK-CFG-014 changed)

**ENK-UPD-005** gains: *Before the health check, the owned sections shall be written again from
the carried settings, so that a release that writes them differently takes effect with the
update and is not reported as drift.*

**ENK-CFG-014**, first sentence: *At start-up and at least every 10 minutes the daemon shall
compare the owned sections with what the stored settings yield.*

### 2.5 When a claim is final (ENK-OWN-008, ENK-OWN-001 changed)

**ENK-OWN-008**, first sentence: *A claim shall become final only when the owner has logged in
after the setup Wi-Fi has stopped and the management Wi-Fi has passed its health check.* The
setup Wi-Fi and the management Wi-Fi share one network (§1.2), so "through the management
network" cannot be decided by address; this says what was meant.

**ENK-OWN-001**, second sentence: *Nothing else shall open it. The window is counted from the
start of the device; a restart of the daemon alone neither opens nor extends it.*

### 2.6 The setup name (ENK-OWN-004 changed)

**ENK-OWN-004** gains: *The name has the form `Enkrnett Setup XXXX`. A device that cannot read
that address shall not announce a setup network under an invented name; it shall report the
fault.* Today such a device announces `Enkrnett Setup 0000`, the same on every unit.

### 2.7 A profile without a fixed country (ENK-RF-006, new)

*A device profile that does not fix the country shall not be built into a release image until
ENK-RF-003 has been verified on that device.* Until the owner has chosen a country, such a
device gives its radios the code `00`, and measurement M-6 recorded that the access point refuses
to start with it: the setup Wi-Fi would not appear. All three shipped profiles fix `JP`, so
nothing shipped is affected. The form stays in the specification for the market that will need it.

### 2.8 An entry a device cannot read (ENK-RLS-006 changed)

**ENK-RLS-006** gains: *A device shall judge only the entries for its own profile. An entry for
another profile shall never make it refuse the index.*

## 3. Documents made true

### 3.1 Chapter 14, verification

Rewritten to what exists:

| Was | Is |
|---|---|
| `tests/api/` | `crates/enkrnettd/tests/` against the mock platform; `tests/vm/contract.sh` against the daemon on the VM |
| Browser harness on an iOS Simulator and an Android emulator | Playwright, Chromium and WebKit at phone size, against the mock daemon. The owner's own phones are the real browsers: measurement M-1 and the usability test M-7 |
| VM integration nightly; a MIPS VM in CI | The x86-64 VM chain on every push to the trunk and weekly; the MIPS VM was a measurement vehicle (M-2) and is not a suite |
| `tests/device/` | Not written. Scheduled with the device checks of M3 exit |
| A JSON Schema generated from the model | Not built; struck. The typed shapes and their tests are the contract |
| §14.4 "State on 2026-11-26" | Replaced by a pointer to the release notes and the open-requirements register |
| §14.5: device tests and the usability test as conditions of 0.3.0 | They are conditions of M3 exit; 0.3.0 was tagged without them and its notes say so |

**Rule 1 of the chapter, new text.** A requirement that is due is in exactly one of three
states: *verified by the method the table names*; *verified by another means, which the
traceability table states*; *open, deferred by the owner, with the record of that decision*.
The release gate fails on any other state, and it counts tests, not mentions of an identifier.

### 3.2 Chapter 11, repository layout

Lists `crates/enkrnett-release`; names the VM scripts that exist; lists `NOTICE` once the file
exists (work package `013 / ci-and-build-gates`).

### 3.3 The measurement reports

Five measurement reports and one contributors' page name a private folder as the source of their
scripts and raw outputs. No reader can open it. The pages are changed to say: *The scripts and
the raw outputs of this measurement are kept by the project and are not part of the
repository.* The owner may instead decide to publish them beside the reports; that is open
question 1.

### 3.4 The size budgets (owner, D-21)

| | Was | Is | Measured at 0.3.0 |
|---|---|---|---|
| ENK-FOOT-001, the daemon | ≤ 300 KiB | ≤ 350 KiB | 300 |
| ENK-FOOT-002, the UI | ≤ 150 KiB | ≤ 110 KiB | 48 |
| ENK-FOOT-003, everything else | ≤ 50 KiB | ≤ 40 KiB | 8 |

**ENK-FOOT-018, new.** *The three together shall not exceed 500 KiB, for both device classes.
This sum is the figure that follows from the flash of the constrained class (ENK-FOOT-005); the
three shares are re-derived only by RFC, from measured figures.* The new room in the daemon's
share is for the root side of RFC 019 and for the corrections of this RFC. The three gates stay.

### 3.5 Smaller corrections of text

| Where | Was | Is |
|---|---|---|
| `design/platform.md`; a comment in the daemon | The reload trigger restarts the service | On this baseline a `reload` without a `reload_service` is `start`; the design works because the daemon ends itself first |
| `design/build.md` | An ACL with a `led` object and without `service event`; package `0.1.0-r1`; no `update_index` | What the files contain |
| `releasing.md` | The sums cover "every image" | Every image and the package |
| `openwrt/profiles/README.md` | "both profiles" | Three |
| `building-and-testing.md` | Examples with 0.2.0 | The current version |

Chapter 5 §5.3, OpenWrt's support policy, is wrong since 2026-12-08. It is not corrected here:
it is the subject of RFC 021.

## 4. Handed to other RFCs

| Subject | Requirements | RFC |
|---|---|---|
| What the daemon's user may touch; the hand-over of an update to root; the version check on the root side | ENK-CFG-019 to 021; ENK-UPD-003, 009 | 019 |
| What is read back of the firewall, and PMF (step 2 of §1.6) | ENK-CFG-026; ENK-OWE-009 | 019 |
| The image's base configuration; first boot; Erase on a device; the root account | ENK-TOPO-004; ENK-HARD-001, 003, 005; ENK-OWN-018 | 020 |
| A protection report that can tell (row 17) | ENK-HARD-006 | 020 |
| Who owns the firewall's defaults; the uplink's own subnet in the guest rule | ENK-ISO-001, 004 | 020 |
| The baseline policy; what version numbers mean before and from 1.0.0; the new milestone for the baseline upgrade and the numbers that move with it (owner, D-20) | ENK-BASE-002, 003, 006, 007; ENK-FOOT-005, 009 | 021 |
| New and changed sentences; the sentence that names the band | RFC 017 | 022 |

## 5. Written at acceptance (ENK-SCOPE-006)

| RFC | Amended-by line | Pointer notes at |
|---|---|---|
| 002 | RFC 018 (renumbering stays; the names) | ENK-TOPO-003 |
| 003 | RFC 018 (the listener's port) | The port; ENK-MGMT-007 |
| 004 | RFC 018 (when a claim is final; the setup name) | ENK-OWN-001, 004, 008 |
| 005 | RFC 018 (the guides; the profile; a free country) | ENK-INST-001; ENK-TIER-002; ENK-RF |
| 010 | RFC 018 (the shares; the sum) | ENK-FOOT-001 to 003 |
| 011 | RFC 018 (the snapshot; the setup network; radios; names; drift) | §3; ENK-CFG-006, 014, 016 |
| 012 | RFC 018 (the read-back is built, in two steps) | ENK-OWE-009 |
| 013 | RFC 018 (the input store in place of the mirror; the source in place of the written offer; a download ends; the index address; the index entries; the first start) | The two tables that name the mirror; open question 2; ENK-BUILD-007, 008, 012; ENK-UPD-005; ENK-RLS-006 |
| 014 | RFC 018 (the listener check) | ENK-CFG-025 |
| 015 | RFC 018 (`validating`; the update shapes; "accepted") | The `change` and `update` shapes; ENK-API-022 |
| 017 | RFC 018 (the catalogue is the consolidated text) | §5.6; the tables |

RFC 003 moves to `done/` in the accepting commit: nothing it owns and that is due remains open
but ENK-MGMT-008, which waits for measurement M-1 and is deferred by the owner.

## Consequences

- The specification and the code agree again, except where §1 says *Revert* (rows 7 and 12) and
  §4 hands a subject on; those are listed in the open-requirements register until they are built.
- Three work packages may start: `018 / corrections` (§1.4, §1.7, §2), `011 / transactions`
  (§1.6 step 1) and, behind RFC 019 and 020, `002 / separation`.
- Package `013 / input-store` (§1.9) is already under way when this RFC is read: it repairs the
  trunk and rests on the owner's decisions D-25 to D-28.
- The project makes no written offer of source. It holds the source of every file it
  distributes, and says where.
- The API changes in three places before anyone outside depends on it: `validating` goes,
  `enable_checks: false` is refused, a new field error for the names.
- No release's stored data changes format.

## Alternatives considered

| Alternative | Why not |
|---|---|
| Accept deviation 7 and document the limits of the health check | The check then cannot do what it exists for; threat 39 ("states more protection than exists") would have no control |
| Keep `validating` "for the contract's sake" | A contract with a word that cannot occur misleads whoever writes a client |
| A *Stop* button for a download | §2.1 |
| Forbid every invisible character in a name | It would refuse names in scripts that need joiners |
| Keep the 300 KiB share and take code out | The sum has room; the design would get worse to satisfy a share |
| Fold RFC 019 and 020 into this RFC | They are designs with options and costs; an amendment table would hide the decision |
| §1.9: a mirror of the download tree, by path, as accepted | The tree moves and a path does not name bytes |
| §1.9: the copy in a Git repository | Four of the six archives are larger than one file may be there; binaries would stay in its history |
| §1.9: the copy as releases of the project's own repository | The devices' update address is that repository's latest release |
| §1.9: a private copy and a credential on CI | A secret to guard; a fork could not build; public at the first release in any case |
| §1.9: a container registry as the store | Addressed by hash by its nature, but with a token step and a tool the project has nowhere else |
| §1.9: no copy, and the lock moved to 25.12.7 | The feed moves between point releases; such a lock lasts days |
| §1.9: build the base packages from source | Hours for each build, package signing of our own, images that differ from OpenWrt's. Not now |
| §1.9: a written offer of source, as accepted | A promise for three years to send what the project does not hold. It rests on OpenWrt's servers, and asking needs a postal address in a public place |
| §1.9: the source kept offline only, under a corrected written offer | The promise could be kept, but the owner would owe shipments for three years and need a private way to be asked |
| §1.9: the store published first, its source afterwards | A release of the store cannot be changed. The first one would say for ever what was not true on its day |

## Open questions

| # | Question | Proposed |
|---|---|---|
| 1 | Do the measurement scripts and raw outputs enter the repository beside the reports (§3.3)? | No: they are experiments, and the handoff of RFC 006 kept them outside on purpose. The pages say where they are |
| 2 | The limit of §2.1 allows a download as slow as 32 KiB per second. Is that the right floor for the venues in mind? | Yes for now; the usability test (M-7) on a real line may correct it |
| 3 | The project makes no written offer and holds the source beside the files (§1.9, D-26). In a release of the store both are in one place. For a release of Enkrnett the images are in the project's repository and their source in the store's, on the same host, at an address `source.md` names. Version 2 of the GNU General Public License speaks of "equivalent access to copy the source code from the same place" (section 3); version 3 allows another server (section 6 d). And for a package of the feed the tree is the bound's, because OpenWrt records no revision. Is that enough for the licences? | Taken here: yes. It is the architect's reading of the two texts, not a lawyer's. The owner decides, before the first image is published, whether to have it read by one. The comparison of versions is the most that OpenWrt's record allows |
