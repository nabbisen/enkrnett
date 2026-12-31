# Build for the device (milestone M1, stage 3; the release build, M3 stage 3)

How the daemon is built for OpenWrt, how its size is held to the budgets of chapter 8, how the
OpenWrt package is made, what a device profile says, and (§7) how a release's images are built
from the lock and compared. The design is chapter 11 (RFC 013); this document says what exists.

## 1. What this stage delivers

| Delivered | Not yet |
|---|---|
| `openwrt/lock/inputs.json`: the pinned inputs (SDK and Image Builder URLs with SHA-256 for both targets, the Rust nightly, the squashfs settings, the budgets) | — (M3 stage 3 added the package locks and the image build, §7) |
| `openwrt/build-mips.sh`: fetch and verify the SDK, build `enkrnettd` for `mipsel_24kc`, measure against ENK-FOOT-001 to 003, optionally build the `.apk` | — (`--twice` compares two builds, §7) |
| `openwrt/package/enkrnett/`: the OpenWrt package with init script, `ubusd` ACL, UCI defaults, first-boot script | Installed and exercised through `procd` on the VM in stage 5 (`docs/src/design/platform.md` §8) |
| Two device profiles with the schema in `enkrnett_model::profile`, parsed and checked by tests | Verification of any hardware field on a unit (M-3, M-4, M-7) |
| The `mips` CI job: budgets enforced on every build (ENK-BUILD-011), artifacts uploaded | |

## 2. The MIPS build

`mipsel-unknown-linux-musl` is a Tier 3 Rust target without a prebuilt standard library (M-2).
The script builds it with the pinned nightly and `-Zbuild-std=std,panic_abort`, links with the
SDK's `mipsel-openwrt-linux-musl-gcc`, and keeps dynamic linking against the platform's musl
(ENK-FOOT-015). The release profile is the workspace's: `opt-level = "z"`, fat LTO, one codegen
unit, `panic = "abort"`, stripped.

| Input | Pinned as |
|---|---|
| OpenWrt SDK 25.12.5, `ramips/mt7621` | URL and SHA-256 in the lock; checked before extraction |
| Rust | `nightly-2026-11-21` with `rust-src` |
| Target and flags | `mipsel-unknown-linux-musl`, `-C target-feature=-crt-static -Zlocation-detail=none`; `std` built with `-Zbuild-std=std,panic_abort -Zbuild-std-features=optimize_for_size` (no backtrace machinery: with `panic = "abort"` a panic's message still reaches the log, its file and line do not) |

Both supported targets (`mt7621`, `mt76x8`) share `mipsel_24kc` and the same gcc 14.3.0 musl
toolchain, so one daemon binary serves both.

## 3. Sizes measured on 2026-11-26

| Item | Measured | Budget | Method |
|---|---:|---:|---|
| Daemon (ENK-FOOT-001) | 224 KiB | 300 KiB | xz with OpenWrt's squashfs settings plus 1 KiB per file; `mksquashfs` was not installed on the workstation |
| UI, both languages (ENK-FOOT-002) | 49 KiB | 150 KiB | same |
| Everything else the package adds (ENK-FOOT-003) | 7 KiB | 50 KiB | same |
| Daemon raw | 723,488 bytes | — | `stat` |

The script prefers `mksquashfs` with the settings from the lock (`-comp xz -Xdict-size 100% -b
256K`) and records which method produced the figure in `openwrt/out/sizes.json`; CI installs
`squashfs-tools` and produces the real figure. M-2 found the estimate and the real figure within
about 1 KiB of each other.

**The real figure (CI, `mksquashfs`), 2026-11-27: the daemon is 300 KiB of 300**, the UI 48, the
extras 8; the xz estimate on a workstation without `squashfs-tools` runs about 14 KiB under the
squashfs figure for the daemon, and the figure is padded to 4 KiB. The headroom is between
nothing and 4 KiB; see `docs/src/verification/m3.md` stage 3.

History: stage 3's daemon (the API against the mock platform only) was 790 KB raw and 256 KiB.
Stage 4 added the OpenWrt platform and brought it to 987 KB and 303 KiB, over the budget. Stage 5
built `std` for size and without backtraces and panic locations: 723 KB and 224 KiB, with the
platform code in. M2 stages 1 to 3 (the transaction, the kernel read-backs, drift and
renumbering) brought it to 240 KiB (raw 789,028 bytes; the xz estimate moves by one between builds). The budget stands; the next lever, if it is ever needed, is
`panic_immediate_abort`, which costs the panic message in the log.

## 4. The OpenWrt package

The daemon is not compiled inside the SDK. `openwrt/build-mips.sh --package` copies
`openwrt/package/enkrnett/` into the SDK and runs `make package/enkrnett/compile` with
`ENKRNETT_PREBUILT` pointing at the daemon and `ui/dist`, so that the bytes measured are the bytes
packaged. The result is `enkrnett-0.1.0-r1.apk` for `mipsel_24kc` (OpenWrt 25.12 uses `apk`).

| File in the package | Purpose |
|---|---|
| `/usr/sbin/enkrnettd` | The daemon |
| `/usr/share/enkrnett/ui/` | The UI (`index.html` and hashed assets) |
| `/etc/init.d/enkrnett` | `procd` service: user and group `enkrnett` (created at install by `USERID`), no capability (port 80 is redirected to the daemon's port 8080 by the owned firewall sections; `procd` grants capabilities only inside a `ujail`), ownership of the four owned files restored at every start, `--listen` from `/etc/config/enkrnett`, state in `/etc/enkrnett`, respawn |
| `/usr/share/acl.d/enkrnett.json` | `ubusd` ACL (ENK-CFG-020): `network` reload; `network.wireless` status, reload, up, down; `network.interface.*` and `network.device` status; `hostapd.*` get_status, get_clients, del_client; `service` list; `system` board, info, reboot; `led` set |
| `/etc/config/enkrnett` | `listen` and `development`; nothing the operator decides |
| `/etc/uci-defaults/90-enkrnett` | First boot: the state directory belongs to the daemon's user |

The state directory is `/etc/enkrnett` (on the overlay, so it survives a reboot; `/var` is a
tmpfs on OpenWrt). The arrangement of the owned configuration sections (ENK-CFG-021) waits for
measurement M-5b and the OpenWrt platform.

## 5. Device profiles

`openwrt/profiles/<id>/profile.json`, schema `enkrnett_model::profile::DeviceProfile`, rules in
`DeviceProfile::check` (tier bounds; Tier 1 needs hardware verification, ENK-TIER-004; Tier 1 on
reduced hardening needs a separate decision, ENK-TIER-005; at least one radio with four
interfaces; class against flash and RAM; a two-letter fixed country; positive argon2 parameters;
the label address declared). The model crate's tests parse the shipped profiles, so a profile
that breaks a rule fails `cargo test`.

| Profile | Class | Target | State |
|---|---|---|---|
| `elecom_wrc-1167gst2` | standard | `ramips/mt7621` | Tier 2; hardware fields unverified |
| `buffalo_wcr-1166ds` | constrained | `ramips/mt76x8` | Tier 2; image measured in M-3 part 1; hardware fields unverified |

## 6. Running it in CI

The `mips` job installs `squashfs-tools`, the pinned nightly with `rust-src`, takes the SDK from
CI's cache under the lock's hash or from OpenWrt (§7), downloads the UI built by the `ui` job, runs `openwrt/build-mips.sh --package`,
and uploads the daemon, `sizes.json`, and the `.apk`. A budget overrun fails the job
(ENK-BUILD-011).

## 7. The release build (M3 stage 3)

Chapter 11 §3: every published file can be rebuilt from the repository and a lock of pinned,
hash-recorded inputs. What exists, script by script; the procedure is
`docs/src/contributors/releasing.md`.

### The lock (ENK-BUILD-007)

| File | Records | Changed by |
|---|---|---|
| `openwrt/lock/inputs.json` | Per target the Image Builder and SDK archive: the URL at OpenWrt and the SHA-256; the input store's address (`openwrt.store`) and the release's download tree (`openwrt.read_from`, read by the relock only); the Rust nightly, target, `build-std` flags; the Node major; the squashfs settings; the budgets; where the other locks are | Hand, on purpose |
| `openwrt/lock/packages/<profile>.json` | Every OpenWrt package the image of that profile installs: name, version, SHA-256 and the address it was read from; the three packages the Image Builder archive carries itself (`base-files`, `kernel`, `libc`), covered by the archive's hash. For each of them `origin` (the directory of the package's recipe) and `license`, as the package states them (`null` where it states none); `read_on`, the day the feed was read; and `source`: the branch, the point release's revision, the last commit of the branch not after the end of `read_on` (UTC), and the revisions of any other feed a locked file comes from. For the document that says where the source is | `openwrt/lock-packages.sh PROFILE --apk ENKRNETT.apk`: the pinned Image Builder resolves the profile's set (`make manifest`, reading the live feeds this once), each resolved package is fetched from the feed that lists it, in that run, and added to `openwrt/.cache/store` under its hash; its recipe directory and licence are read from the file, and the branch's head is read from OpenWrt's repository. A package of another feed, or one that needs a notice and has none (it states no licence, or installs a file under `/lib/firmware`), stops the run without a lock. A library the feed lists under its plain name and ships with an ABI suffix (`libubox` → `libubox20260213-….apk`) is matched by the suffix rule |
| `Cargo.lock`, `ui/package-lock.json`, `openwrt/patches/*.patch` | The Rust and npm dependency trees; the carried fixes | Committed with the tree |

The project's own package, `enkrnett`, is not in the package lock: it is what the release builds,
from the lock's toolchain.

### The image build (`openwrt/build-image.sh`; ENK-BUILD-008, 010; ENK-RLS-002)

```text
openwrt/build-image.sh PROFILE --apk ENKRNETT.apk [--out DIR] [--files DIR] [--add PKGS] [--drop PKGS] [--twice] [--version V]
```

| Step | What happens |
|---|---|
| The Image Builder | Read from OpenWrt at the lock's URL, or from the store `ENKRNETT_STORE` names, checked against the lock's SHA-256, kept in `openwrt/.cache/store/`, unpacked once under `openwrt/.cache/ib/<hash>/` |
| The packages | Each file of the package lock asked of the input store (`openwrt.store`, or `ENKRNETT_STORE`) by its SHA-256 (a missing file or other bytes stop the build), copied into the Image Builder's `packages/` directory under its own name, which the Image Builder indexes and signs with its own local key; the `repositories` file emptied, so the Image Builder has no feed to read |
| The carried patches | Each patch header names the installed file and its package (`Installed file: /usr/share/ucode/wifi/ap.uc (package wifi-scripts)`). The file is extracted from the locked package with the Image Builder's own `apk extract`, patched with `patch`, and placed in the image's overlay. A patch that no longer applies stops the build with its removal condition to review (ENK-CFG-004, ENK-REPO-002). The test VM of `tests/vm/image.sh` still applies it at first boot; a release image carries it from the build |
| The witness | `/usr/share/enkrnett/from-image`, holding the image's name: what tells the daemon it was installed as an image on a target without `/rom` (`platform.md` §11); the package never places it |
| `make image` | `PROFILE=` the profile's Image Builder name, `PACKAGES=` the profile's removals and additions (`image.packages_remove`, `packages_add`) plus `--add`, minus `--drop`, `FILES=` the overlay; the Image Builder's `SOURCE_DATE_EPOCH` is fixed in its `include/version.mk`, so the result does not depend on the clock |
| The names | `enkrnett-VERSION-BASELINE-PROFILE-sysupgrade.bin` (the ext4 combined image on x86/64), `…-VENDORKIND.bin` when the profile's `install.vendor_image_kind` is not `none` and the Image Builder made one; the `.manifest` beside them. VERSION from the package's file name unless `--version` says otherwise |
| `--twice` | The same build again into a temporary directory and `cmp` of every image; the result goes into `enkrnett-VERSION-BASELINE-PROFILE.build.json` (`built_twice_identical`) with sizes and SHA-256/SHA-512. A difference is stated, not failed: ENK-BUILD-010 is a should and the release notes state the result |

Measured on 2026-11-27 (the three profiles, `--twice`, from the lock): every image bit-identical
between the two builds, and the Tier 1 images, the daemon and the package byte-identical between
the workstation and the GitHub runner on the same commit; `elecom_wrc-1167gst2` sysupgrade 7,668,278 bytes and factory 7,667,806
of a 24 MiB limit, `buffalo_wcr-1166ds` 5,701,922 and 5,702,164 of 7,936 KiB, `x86_64_generic`
14,935,265 (ext4, gzip). The `elecom` image carries no `dropbear` and no `ppp`, as its profile
removes them.

### The double builds of the daemon and the UI (ENK-BUILD-009)

`openwrt/build-mips.sh --twice` builds the daemon a second time into `target/mips-again` with
the same lock and compares; a difference fails. Measured 2026-11-27: identical
(`b2f3390d…`), with `-Zlocation-detail=none`, `strip = true` and `panic = "abort"` leaving no
path in the binary. The UI: `vite build` into a second directory and `diff -r`; identical, the
asset hashes being content hashes. CI does both on every push (`ci.yml`, jobs `mips` and `ui`).

### The release directory (`openwrt/release-assemble.sh`; ENK-BUILD-012)

Checks that the version is the same in `Cargo.toml`, the package Makefile, `ui/package.json` and
`tests/browser/package.json`; reads every public file of the lock back from the input store (where
`ENKRNETT_STORE` names a store, every file from it), and every file from `--offline-store DIR` when
given, and
assembles nothing when a check fails (ENK-BUILD-015); copies the images, manifests and
build reports; writes `SHA256SUMS` and `SHA512SUMS`; copies the lock (`inputs.json`, the package
locks, `source.json` and the notices, `Cargo.lock`, the UI lock, the patches) with its own sums;
writes `build-report.md` (the comparison table for the release notes, and which places answered
for the lock's files) and `source.md` (below);
with `--sequence N --notes-url URL` also `index.json` for the signing host, with `min_free_kib`
and `install_seconds` from each profile's `update` block. With
`--record DIR` it also writes the record of the release directory: every file of it except those that
`SHA256SUMS` lists, so no image and no package, whatever a file is called (ENK-BUILD-017). CI's
`images` job uploads the record as `enkrnett-build-record` and nothing else of the build; a release is
signed from a rebuild on a second host whose hashes equal the record's, and the signatures are the
signing host's (ENK-RLS-007).

### The input store (`openwrt/store.sh`; RFC 018 §1.9)

A store returns, for a SHA-256, the bytes that have it: `<store>/<64 hexadecimal digits>`, in a
directory or at an `https://` address. The files of a lock are of two kinds (RFC 018 §1.9). The
**public files** are the packages and the source files of `openwrt/lock/source.json`: what the
project passes on. The **build archives** are the Image Builders and SDKs, which a build only
uses; the project does not pass them on. A whole store holds both. `add` puts files into a
directory under their hashes and never overwrites; `check` reads every public file from a store,
always from the store itself, and names each one that is missing, unreadable or wrong, and
`check --whole` reads the build archives as well; `index` lists, for every public file and every
place it was read from, the hash, size, file name and place.

A build reads each file from one place, by the lock's SHA-256 (`openwrt/lib.sh`, the one function
that fetches, for `build-mips.sh`, `build-image.sh`, `lock-packages.sh`, `lock-source.sh` (the
Image Builder) and the scripts of `tests/vm`):

| | A package | A build archive |
|---|---|---|
| `ENKRNETT_STORE` is not set | The lock's store, `openwrt.store` | OpenWrt, at the entry's `url` |
| `ENKRNETT_STORE` names a directory or an address | That store | That store, which has to be a whole one |

There is no second place: a file its place does not return stops the build, which names the hash,
the file and the place. A transfer that breaks off is continued from the byte it reached, and ends
after three attempts in a row that did not get further; a host that does not continue it is asked
for the whole file again. An answer that there is no such file, and bytes with a wrong hash, are not
asked for again. The build's report says which
of the two ways it ran.

`publish STORE-DIR REPOSITORY TAG` puts the public files into a release of a GitHub repository:

| # | What happens |
|---|---|
| 1 | The directory passes `check`; no file to be sent has the hash of a build archive; the files are no more than 998 and each under 2 GiB, which is what one release takes; `INDEX.tsv` and `SOURCE.md` are made. A published release or a tag of that name is refused, and so is a draft of that name without `--resume` |
| 2 | The release is created as a draft. Every public file is uploaded under its hash, then the two named files, slowly (below). The host's list of releases is seconds behind what it holds, so the draft's id comes from its creation, uploads go to that id, and the run stops when the list then shows a second release of the name |
| 3 | Every asset of the draft is downloaded and checked against the lock. Only then is the release published, not marked as latest, and the address for the lock printed |

**Pace, faults and refusals.** The host documents limits on requests that create content, of
80 a minute and 500 an hour for an account, does not say whether an upload counts, and offers no
way to ask how many are left. The tool takes it that an upload counts and lets at least 8 seconds
pass from the start of one request that creates or removes something to the start of the next: at
most 450 an hour. A publication of several hundred files takes more than an hour. An upload that
fails by a fault of the host or the connection is tried three times in all, after what the failed
try left is removed. A refusal (an HTTP status of the 400s: a limit, a missing right, a name that
is taken) ends the run at once, with what the host said; nothing refused is asked again. When
the request that publishes is not answered with success, the tool reads the release before it
says anything of it: published, and the run ends well with the address; still a draft, and
`--resume` goes on; unreadable, and the run says that it does not know.

A run that stops leaves the draft. `--resume` keeps
the assets that are complete and have the bytes their names say, removes and uploads again those
that do not, makes the two named files again, and stops without changing anything when the draft
holds something else. A published release is never touched.

`openwrt/apk_record.py` reads what a package file states of itself (`apk adbdump` of the pinned
Image Builder), for the record in the lock.

### The source of what the project passes on (`openwrt/lock-source.sh`; RFC 018 §1.9)

The project makes no written offer of source: the store holds the packages and exactly their
source, and a document says where each part is. Every program of OpenWrt that the project passes
on, in the store or in an image, has its source there, and nothing else is there. The tool is run
by a person after a relock, on a store directory that holds the lock's packages; no build reads a
source file and no workflow runs it.

| Part | What it is | Where it comes from |
|---|---|---|
| Two trees | OpenWrt's source at the revision of the point release, and at the bound of the feed's packages | `git archive` of each commit, the same bytes on every making |
| Three records for each target | `config.buildinfo`, `feeds.buildinfo`, `version.buildinfo` of OpenWrt's build | The release's download tree; `version.buildinfo` must state the lock's revision |
| Source archives | What OpenWrt's download of one recipe leaves as that recipe's source, for the recipe of every locked package in the tree it was built at, and in the first tree for the kernel, the parts of the toolchain whose code ends in a program (the compiler, the C library, the hardening headers), and what an image takes out of the Image Builder (`openwrt/lock/image-parts.json`) | OpenWrt's own download, which checks each against its recipe's SHA-256 |

The configuration is the tool's own, one for each tree and target: the target, the lock's
profiles of it, the packages the lock names for them, and no other package. It is not OpenWrt's
`config.buildinfo`, which selects every package there is, and under which a recipe fetches
archives for packages the lock does not hold. OpenWrt completes it, and the tool compares what is
selected with the lock. The two settings that add the GRUB packages for x86 images are off: the
boot images an x86 image takes out of the Image Builder are recorded as a part of it instead.
Each recipe is downloaded by itself into an empty directory, so the record says which recipe
fetched which archive.

Some recipes fetch more than their own source, for single packages of theirs, whatever is
selected. A file that a package's recipe leaves beside the source OpenWrt's metadata states for it
goes by `openwrt/lock/further-downloads.json`, a hand-written reading of the recipe that says
which packages each such file is for: it is held when one of them is locked, and otherwise is
neither in the store nor in the record. A file without an entry stops the tool, as does an entry
whose file no download left, or that names a package the recipe does not have.

The tool records every file in `openwrt/lock/source.json` and adds it to a store directory. It
stops when a recipe in the second tree states another version than the locked package's (the
metadata of a tree writes a whole commit id where a package file carries eight characters of it,
and that one difference is taken out first), when the configuration selects other packages than
the lock's, when the recipe an archive was fetched for gives no SHA-256 for it, when the record of
further downloads does not fit what was downloaded, when a profile
has no entry in `image-parts.json`, when a notice is missing or is not byte for byte the files of
its archive, or when the files would not fit one release.

A package needs a notice (`openwrt/lock/notices/`, `notices.json`) when it states no licence, or
installs a file or a link under `/lib/firmware`; the second is read from each package file's own
list. The project's owner decides what the notice is. The tool judges no licence: it stops at a
package that needs one and has none.

The two documents and the store's index are read by people, often in a terminal, and parts of
them come from files the project did not write. They are plain text: line feeds, and no other
control character and no format character of Unicode. A notice that ends its lines with CR LF is
printed with line feeds, and its file beside the lock stays as the archive has it. Anything else of
that kind stops the tool, which takes nothing out: the documents name the line, and the store tool
refuses a file name or a place of the lock that holds one.

`openwrt/source_document.py` makes `SOURCE.md` for a release of the store and `source.md` for a
release of Enkrnett, from the lock and the record, with one function for what the two share. It
is not made while a package that states no licence lacks its notice, or a notice its file.

### The CI job `images`

Needs the `mips` job's package; builds the two Tier 1 profiles with `--twice`; assembles the release
directory and uploads its record. The x86-64 profile is built from the lock by the `vm` workflow instead,
as the successor images of `tests/vm/update-install.sh`, and so is installed and booted on every
push.

CI keeps the build archives between runs, each under its SHA-256, and nothing else of OpenWrt: no
package and nothing unpacked (ENK-BUILD-008). In the jobs `mips`, `images` and `vm`,
`openwrt/fetch-archives.sh --hashes` gives the hashes from the lock; each archive is put back from
CI's cache at `openwrt/.cache/store/<hash>` under the key `openwrt-archive-<hash>`, exactly or not at
all; `openwrt/fetch-archives.sh` then fetches from OpenWrt what is missing or has other bytes; and
what was not put back is saved at once. From then on, in `mips` and `images` from the next step, in
`vm` from the step after the test VM's image is built, OpenWrt's download host is blocked, and a step
after the block fails the job when that host still answers. So every package is read with the host
out of reach, from the input store. The test VM's image (`tests/vm/image.sh`) is the one build that
still reads OpenWrt's feed of the day.

That OpenWrt still serves each build archive, which the runs then no longer show, is read by the
workflow `archives`, weekly and by hand: `openwrt/check-archives.sh` reads OpenWrt's `sha256sums`
beside each archive of the lock and fails unless the list names the file with the lock's hash.

