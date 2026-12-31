# Building and testing

For contributors. The operator never does any of this.

## Requirements

| Tool | Version |
|---|---|
| Rust | 1.85 or later (edition 2024); the workspace pins nothing newer |
| mdBook | any recent, for this book |
| OpenWrt SDK and Image Builder 25.12.5 | Read from OpenWrt by the scripts that need them (`openwrt/lib.sh`), checked against the lock and unpacked under `openwrt/.cache/` |

## Build and test

```sh
cargo build --workspace
cargo test --workspace
cargo clippy --all-targets -- -D warnings
cargo fmt --all -- --check
```

The integration tests start the daemon in-process on an ephemeral port against the mock platform
and drive it over TCP; they take about two seconds.

The build's own tools have tests of their own, one script each under `tests/build/`
(`tests/build/store.sh`, `fetch.sh`, `publish.sh`, `record.sh`, `source.sh`, `relock.sh`,
`release.sh`, `archives.sh`); they need no network, and CI runs them with none.

## Run the daemon against the mock platform

```sh
cargo run -q -p enkrnettd -- --mock --listen 127.0.0.1:8080 --state-dir /tmp/enkrnett-demo --act-delay-ms 0
curl -s http://127.0.0.1:8080/api/1/
```

`examples/claim-flow.sh` in the daemon crate walks the whole claim with `curl`. The state
directory holds `state.json`; delete it to start unclaimed again, or use the API's `erase`.

## The UI

```sh
cd ui
npm ci
npm run wordcheck   # the forbidden-word check on both catalogues
npm run check       # svelte-check
npm test            # unit tests (names, catalogues, word check)
npm run build       # word check, build, size check against ENK-FOOT-002
```

Then serve it from the daemon: `cargo run -q -p enkrnettd -- --mock --ui-dir ui/dist --act-delay-ms 0`
and open `http://127.0.0.1:8080/`. `npm run dev` in `ui/` proxies `/api` to a daemon on port
8080 for live editing.

## The browser harness

```sh
cd tests/browser
npm ci
npx playwright install chromium webkit   # once; CI adds --with-deps
npm test                                 # starts enkrnettd --mock itself on port 18080
```

The UI must be built first (`ui/dist`). `ENKRNETTD=/path/to/enkrnettd` points at a prebuilt
daemon; otherwise `cargo build -p enkrnettd` runs.

## Build for the device (MIPS)

```sh
openwrt/build-mips.sh             # fetch and verify the SDK, build enkrnettd for mipsel_24kc, check the budgets
openwrt/build-mips.sh --package   # also build the OpenWrt package (.apk) from the daemon and ui/dist
openwrt/build-mips.sh --package --twice   # and build the daemon again elsewhere; a difference fails (ENK-BUILD-009)
```

Needs the pinned nightly with `rust-src` (`rustup toolchain install nightly-2026-11-21 --component
rust-src`, the date is in `openwrt/lock/inputs.json`), `zstd`, `xz`, and `squashfs-tools` for
the real squashfs figure (without it the script estimates with xz and says so). The SDK (about
100 MB) comes from OpenWrt, or from a store you name (below). Output:
`openwrt/out/enkrnettd`, `openwrt/out/sizes.json`, and the `.apk`.

## The release images from the lock

```sh
openwrt/build-image.sh elecom_wrc-1167gst2 --apk openwrt/out/enkrnett-0.2.0-r1.apk --twice   # the images of a profile, built twice and compared
openwrt/build-image.sh buffalo_wcr-1166ds   --apk openwrt/out/enkrnett-0.2.0-r1.apk --twice
openwrt/release-assemble.sh 0.2.0 [--sequence N --notes-url URL]   # openwrt/out/release/0.2.0: hashes, lock, report, source.md, index
openwrt/release-assemble.sh 0.2.0 --record DIR   # also the record, all that CI keeps: no image, no package
openwrt/lock-packages.sh elecom_wrc-1167gst2 --apk openwrt/out/enkrnett-0.2.0-r1.apk   # only to change the lock: regenerate, review the diff, commit
openwrt/lock-source.sh openwrt/.cache/store   # after a relock: the source of the new lock, into lock/source.json and the store (releasing.md §1 has the order)
```

Needs `zstd`, `patch`, `python3`, `curl`. The whole procedure of a release, including the signing
host's part, is [Releasing](./releasing.md).

### Where a build's files come from

Each file of a build is read by the SHA-256 the lock gives it, from one place. A package comes from
the project's **input store**, the address in `openwrt.store` of `openwrt/lock/inputs.json`; an
Image Builder or SDK comes from OpenWrt, at the URL in the lock. `ENKRNETT_STORE`, a directory or an
`https://` address, takes the place of both: it has to be a whole store, with the Image Builders and
SDKs, which the project's public store does not hold. A file that is missing or has other bytes stops
the build and is named. What was fetched stays in `openwrt/.cache/store/<hash>` and is used again
only while its bytes have that hash; a transfer that breaks off is continued from the byte it
reached, with a line for each continuation; an archive is unpacked under a directory named by its hash
(`openwrt/.cache/ib/`, `sdk/`). `ENKRNETT_CACHE_DIR` moves the whole cache. To build with no
network, fill a directory with `openwrt/store.sh add DIR FILE...`, check it with
`openwrt/store.sh check --whole DIR`, and name it in `ENKRNETT_STORE`.

### What CI keeps between runs

CI keeps the five build archives of the lock, each Image Builder and SDK, under its SHA-256, and no
package and nothing unpacked: every run reads its packages from the input store. A job takes its
archives from CI's cache, fetches from OpenWrt only what that does not hold, and saves it directly
after the fetch, so that an archive that arrived is not lost when something later fails. A copy is
used only while its bytes have the hash. So a run reads OpenWrt's download host seldom: the first run
after a lock names a new archive, and after CI's host dropped its copy (a pull request's run also
saves copies of its own, which the trunk does not see). The fetching step has a long limit; a job
that failed there has not judged the commit and is run again (`gh run rerun --failed`) when the host
answers. The test VM's image (`tests/vm/image.sh`) still reads OpenWrt's feeds of the day.

Since a run takes its archives from CI's copies, it no longer shows that OpenWrt still serves them.
The workflow `archives` does, once a week and when started by hand: `openwrt/check-archives.sh` reads
OpenWrt's `sha256sums` beside each archive of the lock and fails, naming the archive, unless that
list names the file with the lock's hash. It downloads no archive. A red run of it says that
OpenWrt's list no longer agrees with the lock, or could not be read; it says nothing about a commit.

Of a build CI keeps the record and no image and no package (ENK-BUILD-017;
[Releasing](./releasing.md) §2). The two files one job hands to the next, the built UI and the
daemon with its `.apk`, are kept one day. So a rerun of `images`, `mips` or the browser job alone,
more than a day after its run, finds nothing to take over: run the whole workflow again.

## The OpenWrt virtual machine

```sh
sudo apt-get install qemu-system-x86 qemu-utils zstd    # or the distribution's equivalents
tests/vm/image.sh openwrt/out/vm   # the x86-64 test VM from the pinned Image Builder: disk.img, launcher, ssh key
openwrt/out/vm/vm.sh start         # QEMU with KVM when /dev/kvm is writable, software emulation otherwise
```

`tests/vm/image.sh` builds the release's generic x86/64 ext4 image plus what the tests need
(`wpad-basic-mbedtls`, five `mac80211_hwsim` radios, `wpa-cli`, `nmap`, `tcpdump-mini`, `patch`)
and a first-boot script (`tests/vm/files/etc/uci-defaults/80-enkrnett-vm`) that opens ssh from
the uplink side and applies the carried wifi-scripts patch of `openwrt/patches`. The Image
Builder is checked against the lock; the packages come from the 25.12.5 feeds it names. The VM
directory holds `vm.sh`, `vmssh`, `vmscp`, `vmsh.py` (serial console) and the key; every script
below takes it as its argument.

## The claim on the virtual machine

```sh
rustup target add x86_64-unknown-linux-musl
RUSTFLAGS="-C target-feature=+crt-static" cargo build --release -p enkrnettd --target x86_64-unknown-linux-musl
tests/vm/prepare.sh /path/to/vm    # user, ACL, ownership, base configuration; reboots the VM
tests/vm/claim.sh   /path/to/vm    # the claim end to end through an SSH tunnel
```

What the test checks is in `docs/src/design/platform.md` §6.

## The package on the virtual machine

```sh
tests/vm/package.sh  /path/to/vm   # x86/64 SDK from the lock, enkrnett-*.apk, apk add on the VM, reboot
tests/vm/contract.sh /path/to/vm   # the RFC 003 and 004 checks against the procd-started service, Erase through a boot
tests/vm/isolation.sh /path/to/vm   # chapter 2 with four simulated stations in network namespaces (after claim.sh)
tests/vm/drift.sh /path/to/vm       # a hand edit with uci: drift reported, restored through a respawn (after claim.sh)
tests/vm/update-check.sh /path/to/vm # a release index signed with a test key, served from the host over HTTPS: the daemon's check and every refusal (after claim.sh; needs openssl and python3)
tests/vm/update-install.sh /path/to/vm # two successor images built from this source, installed through the daemon, the root helper and sysupgrade; the broken successor; the disk put back (after claim.sh; about ten minutes)
tests/vm/successor.sh /path/to/vm 9.9.9 out/   # by itself: a successor release (daemon as 9.9.9 through ENKRNETT_VERSION, package, x86-64 image from the lock through openwrt/build-image.sh); add `broken` for one without the VM's wireless driver
tests/vm/renumber.sh /path/to/vm    # colliding uplinks (VM_WAN_NET in the VM launcher): only the colliding network moves; ends with Erase
tests/vm/run-all.sh /path/to/vm [logs]  # the whole chain in the order CI runs it (about 35 minutes with KVM)
python3 tests/traceability.py --release 0.2.0   # the requirement-to-test table; fails on an uncovered 0.2.0 requirement
```

CI runs the chain in `.github/workflows/vm.yml` on every push to `main`, on request, and weekly
(the Image Builder reads the live 25.12.5 feeds, so a feed change shows up there first). The
standard GitHub-hosted Linux runners offer KVM once the workflow makes `/dev/kvm` writable.

## The release tool

```sh
cargo build --release -p enkrnett-release
target/release/enkrnett-release keygen -c "Enkrnett release" release      # release.sec (0600) and release.pub; on the signing host only
target/release/enkrnett-release index --sequence 1 --out index.json \
  --release x86_64_generic 0.3.0 25.12 25.12 path/to/enkrnett-0.3.0-25.12-x86_64_generic-sysupgrade.bin 24576 https://example.org/releases/0.3.0 180
target/release/enkrnett-release sign release.sec index.json                 # index.json.sig
target/release/enkrnett-release verify index.json --key release.pub
```

The formats are OpenBSD signify's; `docs/src/design/release.md` has the index fields and the
rules the device applies. The public keys an image carries live in `openwrt/release-keys/`. An
image is published beside the index with its signature (`sign release.sec IMAGE` gives
`IMAGE.sig`); the device and its root side both verify it.

`ENKRNETT_VERSION=9.9.9 cargo build -p enkrnettd` builds a daemon that reports that version
(`crates/enkrnettd/build.rs` makes Cargo notice the variable); the VM test builds its successor
releases that way. A release build never sets it.

## Validate a settings document

```sh
echo '{"version":1,"country":"JP","guest":{"name":"カフェの無料ワイファイ","mode":"open_to_all","enabled":true},"management":{"name":"Enkrnett-3F2A"}}' \
  | cargo run -q -p enkrnett-model --example validate_settings
```

## The book

```sh
cd docs && mdbook serve
```

## Where things are

| Path | Content |
|---|---|
| `crates/enkrnett-model` | Settings, validation, API shapes (no I/O) |
| `crates/enkrnett-ubus` | ubus wire format and client |
| `crates/enkrnettd` | The daemon; `tests/` are the API contract tests |
| `ui/` | The management UI: Svelte 5 + TypeScript, two catalogues, the word check |
| `openwrt/` | `build-mips.sh`, `build-image.sh`, `lock-packages.sh`, `release-assemble.sh`, the package, the device profiles, the lock, `patches/` |
| `tests/browser` | The Playwright harness against `enkrnettd --mock` |
| `tests/vm` | The VM integration tests (M2) |
| `docs/src/specification` | What is built; `docs/src/design` how |
