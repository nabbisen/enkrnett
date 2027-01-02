# Upstream watch

Enkrnett is built on things it does not control: OpenWrt and the components of its image, the
Rust crates, the npm packages, the tools of the build. This page says what is read, on which
occasions, and keeps a record of each reading. It exists because between 0.1.0 and 0.3.0 nothing
did this, and the baseline fell two point releases behind without anyone being told.

A reading produces no release by itself. It produces an entry here; if the entry names a
trigger, the release cycle of `ROADMAP.md` says what follows.

## 1. What is read

| Source | What to look for | Concerns |
|---|---|---|
| The download tree of the locked release: whether every file a lock names is still there with the same bytes | A changed or missing file. The tree of a release is not fixed: see the record of 2026-12-28 | The project's own copy of the locked files (ENK-BUILD-008) |
| OpenWrt's list of hashes (`sha256sums`) in the directory of every Image Builder and SDK archive the lock names, read on a schedule by a workflow | A file that is no longer listed, or is listed with another hash. CI keeps these archives between runs, so a run does not show it (RFC 018 §1.9, D-30) | The lock; the offline place of the input store |
| OpenWrt release notes of the baseline's series, and the `openwrt-announce` list | A new point release; a change of the support policy; the first release candidate of the next major release | The lock (`openwrt/lock/`); the baseline policy (chapter 5 §5.3) |
| GitHub Security Advisories of `openwrt/openwrt` | An advisory on a component the image contains. The image's components are the package locks, `openwrt/lock/packages/*.json` | A patch release |
| The history of `wifi-scripts` on the baseline's branch (`ap.uc`, `hostapd.uc`) | A change near the carried patch; whether the upstream fix has arrived | `openwrt/patches/`: the patch's removal condition |
| hostapd's security page | Advisories on AP mode, OWE, SAE, PMF | The Wi-Fi threats of the threat model (chapter 12) |
| The RustSec database, through `cargo audit` on `Cargo.lock` | An advisory or a yanked crate; then whether the affected code is reachable in the daemon | The daemon |
| The npm advisory database, through `npm audit` in `ui/` and `tests/browser/` | The same, for what ends up in the bundle and for the tools | The UI |
| The release notes of the pinned build tools: the Rust toolchain, Node, mdBook, the runner image, the actions | A change that alters what CI builds | `ci.yml`, `vm.yml` |

The two audits also run as a CI job once package `013 / ci-and-build-gates` is in; the job tells
that something was reported, and reading it is still done here.

## 2. On which occasions

| Occasion | Who |
|---|---|
| Before a work package is written | The architect |
| Before a tag is proposed: the release needs an entry of its own (rule 9 of the release cycle) | The architect |
| When the owner or the architect meets an OpenWrt announcement | Whoever met it |

## 3. What fires

| Found | Follows |
|---|---|
| A point release, or an advisory, that fixes a security flaw in a component the image contains | A patch release, next in the order of work |
| An advisory that is reachable in Enkrnett's own code | A patch release, next in the order of work |
| The first release candidate of OpenWrt's next major release | RFC 023 and the port; the owner places it |
| A change near the carried patch | The patch is re-read with the next move of the lock |
| Anything else | Recorded; nothing follows |

## 4. Record

Newest first. An entry says what was read, what was found, and what fired.

### 2027-01-02 — the first reads with CI's copies, and what a quiet week would do

**Read.** The runs of `ci`, `vm` and `archives` that brought CI's copies of the build archives to
the trunk (`f22a286`), on the branch and on the trunk, 2026-12-31 to 2027-01-02; the host's lists of
caches and artifacts; GitHub's documentation of caches and of scheduled workflows; one request
for the first byte of each archive from the maintainer's workstation on 2027-01-02.

| # | Found | Means | Fires |
|---|---|---|---|
| 1 | Six times a step read its archives from OpenWrt with nothing kept yet, with 90 minutes each: 44, 66, 75 and 89 minutes, and two ran out (2026-12-31 on the branch, two Image Builders of 234 MB; 2027-01-01 on the trunk, in `vm`, the x86-64 SDK at 191 of 285 MB after 27 continuations). Every archive that had arrived was kept, so each run after it was short (2.5 and 21 minutes). In the second runs on the trunk every such step took under a second and read nothing from OpenWrt | On some hours the host gives a runner under 40 KB/s. 90 minutes carry the largest archive only above 53 KB/s. With CI's copies that matters at a lock that names new archives, and when the host of CI has dropped a copy | No change of the limit on two days' figures. Looked at again with the move of the baseline (package `005 / baseline-25-12-7`), on that day's speed |
| 2 | GitHub removes a cache entry "not accessed in over 7 days" | After a week without a push all five copies are gone, nothing says so, and the next commit's run reads 795 MB from OpenWrt: row 1 again, on a commit with nothing wrong in it | Package `013 / input-store`, step 6a: a scheduled run takes each copy every third day |
| 3 | "You cannot change the contents of an existing cache" (the same documentation). A copy whose bytes went wrong is fetched over in the run and cannot be saved again under its key | Every run would read OpenWrt from then on, in silence. Found by the development team | Step 6a: the scheduled run fails on such a copy and names the key to delete |
| 4 | Asked for the first byte of each archive, the host answered four in 6 seconds and one not within 40; that one answered at the second asking, from no cache of the host's network | To ask OpenWrt directly whether it serves a file is as slow and uneven as to fetch it | The scheduled reading stays with OpenWrt's list of hashes beside each archive. RFC 018 §1.9 now says what that shows, and that it does not fetch the file |
| 5 | The old workflows' artifacts that hand a file from one job to the next are still kept for their 90 days: 34 with the project's own package, 38 with the built UI | ENK-BUILD-017 keeps such a file one day; these are from before it | The owner's to decide (deleting cannot be undone); otherwise the last is gone on 2027-03-31 |

### 2027-01-01 — what the slow host cost, and what CI had been handing out

**Read.** The runs of `ci` and `vm` on the two pushes of 2026-12-31 that brought the input store
to the trunk; three range requests to `downloads.openwrt.org` from the maintainer's workstation at
22:16 UTC on 2026-12-31; the list of artifacts and caches the repository's CI kept; GitHub's
documentation of artifacts and of billing.

| # | Found | Means | Fires |
|---|---|---|---|
| 1 | The first push turned green at the fifth attempt of `ci`. The second was red twice in `mips` and twice in `vm` on 2026-12-31, every time at a step that reads from OpenWrt, with 64 to 146 MB of a 230 MB archive after 30 minutes. From the workstation: 122 to 144 KB/s. Parts that the host's network has at hand come at 2 MB/s and more, the rest slowly, whoever asks | The cost that RFC 018 §1.9 accepted in words, a red day in CI, had not been measured. On such days the trunk's colour says how OpenWrt's host is | The owner's decision D-30 (2027-01-01): CI keeps the five archives between runs, each under its SHA-256 and used only with that hash; ENK-BUILD-008 changed. Package `013 / input-store`, step 6 |
| 2 | Row 2 of the entry below said that a cache of the archives would pass them on. Held against RFC 018 §1.9 itself it does not stand: that section sets the archives beside the Rust toolchain and the crates, which CI has always kept in the same kind of cache | A copy in CI is a working copy at the project's service provider | The same decision |
| 3 | What the runs then no longer show: that OpenWrt still serves each archive | It has to be read on purpose | A weekly reading of OpenWrt's list of hashes for every archive of the lock (step 6); a row of §1 above |
| 4 | Since 2026-11-26 the `images` job uploaded the release directory, the images of both Tier 1 devices in it, as an artifact that anyone with an account at the host can fetch for 90 days. Six existed; four carried the written offer of source that was later withdrawn | The project said that no image is published, and row 4 of the entry of 2026-12-29 says that no offer has gone out. Neither was wholly true. Whether anyone fetched one cannot be known | The owner's decision D-29 (2027-01-01): CI keeps the record of a build and no file whose hash it lists; ENK-BUILD-017. The six artifacts were deleted on 2027-01-01. Step 6 |
| 5 | Two caches of the trunk's old workflows still held packages and unpacked trees of OpenWrt | Left over from before the input store | Deleted on 2027-01-01 |

### 2026-12-31 — OpenWrt's download host is slow, and CI reads it on every run

**Read.** The logs of `ci` and `vm` on the branch that makes builds read the input store (pull
request 1), three attempts and two; three range requests of 4 MiB to `downloads.openwrt.org`
from the maintainer's workstation at 23:19 UTC on 2026-12-30; GitHub's documentation of caches
in workflows.

| # | Found | Means | Fires |
|---|---|---|---|
| 1 | On 2026-12-30 and 31 connections to the host stopped giving bytes for a minute at a time; fetches of the Image Builder and SDK archives (201 to 285 MB) failed after three attempts in two jobs, and took 28 and 52 minutes where they passed. From the workstation: 115 to 145 KB/s, each range answered `206`; the development team measured 54 KB/s to 19 MB/s over the two days | Since builds read the two archives from OpenWrt on every run (RFC 018 §1.9, D-27), a slow day there is a red day in CI with nothing wrong in the commit. The RFC foresaw the day the host does not answer; a host that answers slowly is the same day | Package `013 / input-store`, step 3: a transfer that breaks off is continued, and the step that fetches has a time limit of its own, so that the red names its cause |
| 2 | Whoever can open a pull request against a repository can read the caches of its trunk (GitHub's documentation) | A cache of the two archives in CI would pass on what the project decided not to pass on. ENK-BUILD-008 stays as it is: CI keeps no copy between runs | Nothing. Recorded so that the question is not asked again without this. **Withdrawn by row 2 of the entry of 2027-01-01** |
| 3 | Days on which a job of the trunk failed at the step that fetches the build archives: none yet (the step reaches the trunk with step 3). They came the next day: row 1 of the entry of 2027-01-01 | — | Each such day gets a line here. If they turn out to be common, a change of ENK-BUILD-008 goes to the owner with this record |

### 2026-12-29 — what the package tree of a point release is

**Read.** The listing of `downloads.openwrt.org/releases/`; the feed indexes of
`mipsel_24kc/base` and `mipsel_24kc/packages` at three addresses, compared by hash; the dates of
the target trees of 25.12.5, 25.12.6 and 25.12.7; the six archives of `openwrt/lock/inputs.json`
against upstream's `sha256sums`; the versions in the package locks.

| # | Found | Means | Fires |
|---|---|---|---|
| 1 | `releases/25.12.5/packages/`, `releases/25.12.7/packages/` and `releases/packages-25.12/` serve the same indexes, byte for byte | A point release has no package tree of its own. The series has one feed. Row 1 of the entry below called this a rebuild of 25.12.5's directories; it is the feed moving, as it is meant to | Any lock without the project's own copy of its files stops being fetchable when the feed next moves |
| 2 | The feed moves between point releases as well: its index was last changed on 2026-12-23, three days after 25.12.7's target tree; and the lock of 0.3.0, made on 2026-11-27, holds packages whose version is dated 2026-11-02, after 25.12.6 | Moving the lock to a newer point release does not make it last | The copy comes before package `005 / baseline-25-12-7`, not after |
| 3 | Of the 317 locked files, 194 are target files of 25.12.5 (kernel modules, target packages; unchanged upstream since 2026-06) and 123 are base packages from the series feed as it was on the lock day | An image of 0.3.0 is 25.12.5 in its kernel and target files and "25.12, as read on 2026-11-27" in its base packages. Supported by OpenWrt: its Image Builder does the same | The documents that say 25.12.5 of the whole image are corrected with the lock's next change |
| 4 | The package locks record the revision of the 25.12.5 tag as the source of their packages. At least 14 packages of each image carry a version dated 2026-07 to 2026-11 and cannot have been built from it | The source record that the offer of ENK-BUILD-012 is made from is wrong for those packages. Nothing has been published, so no offer has gone out wrong (not wholly true: row 4 of the entry of 2027-01-01) | The register; corrected before anything is published |
| 5 | A build reads six archives besides the packages (three Image Builders, three SDKs; 33 to 285 MB each), from upstream only. All six still match the lock. One, the SDK of `ramips/mt76x8`, is named by the lock and read by no script | The project's own copy has to hold the archives too; four of them are larger than a Git repository on GitHub accepts in one file | RFC 018 §1.9 |
| 6 | A relock of one profile was tried on 2026-12-29 and not kept. Of its 105 packages, 23 have a new version. Three have the same version at the same address and other bytes: `apk-mbedtls` 3.0.5-r3, `nftables-json` 1.1.6-r2, `urandom-seed` 3 | The feed rebuilds a package without a new release number. A name and a version do not name bytes, even inside one feed | The bytes the lock of 0.3.0 names for these three exist only in the project's own copies until the input store is public |

### 2026-12-28 — the `images` job fails on an unchanged lock

**Read.** The log of the failed `ci` run on commit `7a2ad73`, a commit that changed documents
only; then, by HTTP header, every one of the 317 package files the locks name under
`downloads.openwrt.org/releases/25.12.5/`, and four of them by hash.

| # | Found | Means | Fires |
|---|---|---|---|
| 1 | On 2026-12-17, and again on 2026-12-24 and 25, the package directories `packages/mipsel_24kc/base` and `packages/x86_64/base` under `releases/25.12.5/` were rebuilt. 50 of the 317 locked files are gone (404): the packages 25.12.7 raised, among them busybox, dnsmasq, procd, hostapd, mbedtls, uclient, ucode. 73 carry a new date; of four checked by hash, three are the same bytes and one, `apk-mbedtls-3.0.5-r3.apk`, is another file under the same name and version | A release's package tree is not fixed. The lock of 0.3.0 cannot be fetched from upstream any more | ENK-BUILD-008 as accepted (the project's own copy) is needed now, not at publication: RFC 018 §1.9 |
| 2 | The hash check of the lock stopped the build at the first changed file | The lock did what it is for: nothing unlocked entered an image | — |
| 3 | `ci` was last green on 2026-11-27 with a cache of those files; the cache has since expired. `vm` is still green, which with 27 of its files gone upstream can only be its cache, kept alive by the weekly run (inferred) | `ci` fails on every push until the build reads a copy the project holds, or the lock moves. `vm` will follow when its cache goes | The order of the first two work packages: the owner's decision |
| 4 | The target directories (`targets/…`: Image Builder, SDK, their `sha256sums`) are unchanged since 2026-06 | The archives of the lock still fetch | — |
| 5 | A complete copy of the 317 files, each verified against the lock, exists on the maintainer's workstation and has been set aside | 0.3.0 can still be rebuilt, from that copy only | It becomes the first content of the project's copy |

### 2026-12-28 — the review at 0.3.0

**Read.** OpenWrt release notes 25.12.6 and 25.12.7; `openwrt-announce`; the advisories of
`openwrt/openwrt`; the download tree of 25.12.7; `cargo audit`; `npm audit`; the workflows. The
OpenWrt wiki refuses automated readers, and nothing below rests on it.

| # | Found | Means | Fires |
|---|---|---|---|
| 1 | The support policy changed (announcement of 2026-12-08): a major release is supported until the next major release is published, one series at a time. The next is expected early in 2027 | The baseline 25.12 loses security support on the day the next major release is published. Chapter 5 §5.3 and the release checklist's baseline item describe the old policy | RFC 021 |
| 2 | 25.12.6 (2026-10-18) and 25.12.7 (2026-12-20) exist. The lock names 25.12.5 | Two point releases behind | Package `005 / baseline-25-12-7` |
| 3 | 25.12.6: `sae` and `sae-mixed` no longer offer GCMP-256 and SAE-EXT-KEY by default, because 25.12.0 to 25.12.5 failed to connect some current clients | The management Wi-Fi is `sae-mixed`. On 25.12.5 a current phone may fail to join it, which is a step of setup | The same package: checked with the simulated stations |
| 4 | 25.12.6 and 25.12.7 changed `ap.uc` in about eleven commits. No sign that the upstream fix behind the carried patch reached the 25.12 branch (first page of the history only) | The carried patch must be applied and verified again | The same package |
| 5 | 25.12.7 fixes two procd advisories (GHSA-prm4-4v9v-r56r; GHSA-mj72-jhc6-x82j) | Enkrnett's own permission list grants no `hotplug` object, but the image runs the components the advisories name | The same package |
| 6 | 25.12.7, hostapd: a client could be disconnected despite PMF through frames addressed to a network on another radio of the same device | Weakens what PMF gives on a dual-radio device, which both Tier 1 candidates are | The same package |
| 7 | 25.12.7: fixes in dnsmasq, in busybox's DHCP client, in `ustream-ssl`; mbedtls 3.6.8 | All are in the image; `ustream-ssl` carries the update check | The same package |
| 8 | 25.12.7: `uclient-fetch` can again download from hosts that send large response headers | The provisional address of the release index is on such a host and has never been fetched by the device's own downloader | The same package: one fetch of the real address on the VM |
| 9 | 25.12.7 fixes a critical flaw in `uhttpd` | Not in Enkrnett's images. It concerns an expert install on a stock system | Nothing; noted for the expert guide |
| 10 | `cargo audit` fails: three advisories on `serde_json` 1.0.154; `serde` 1.0.229 is yanked | Not reachable in the daemon: the affected feature is off and no request is parsed into the affected type. The versions still move, so that the audit is clean when it becomes a gate | Package `013 / ci-and-build-gates`, last step |
| 11 | `npm audit`: nothing reported | — | Nothing |
| 12 | The workspace declares Rust 1.85 as its minimum; the code needs 1.88. Actions are named by tag, the runner by "latest" | A declared minimum that is not true; a trunk that can turn red with no change in the repository | Package `013 / ci-and-build-gates` |
