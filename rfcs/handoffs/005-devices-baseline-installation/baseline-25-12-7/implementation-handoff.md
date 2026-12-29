# Work package 005 / baseline-25-12-7 — implementation handoff

**RFC.** [`005-devices-baseline-installation`](../../../accepted/005-devices-baseline-installation.md);
the lock is [RFC 013](../../../accepted/013-build-release-update.md) §3.
**For release.** 0.3.1.
**Comes after.** `013 / input-store`, which gives the relock its store, and
`013 / ci-and-build-gates`, steps 1 to 9: this package is the first to be built under those
gates, and the image inspection is what shows a relock did what it should.
**Written against.** Commit `cd1089f`. Line numbers below are of that commit; in
`openwrt/*.sh` they will have moved. Revised 2026-12-29 for the input store (RFC 018 §1.9):
steps 1, 2, 3 and 5.
**Size.** M, in eight steps.
**Report.** [report-template.md](./report-template.md). **Accepted when.**
[acceptance-qa-checklist.md](./acceptance-qa-checklist.md).

## 1. Why

The lock names OpenWrt 25.12.5. Since then 25.12.6 (2026-10-18) and 25.12.7 (2026-12-20) were
released. They fix components the image contains (procd, hostapd, dnsmasq, the DHCP client, the
TLS library of the downloader) and change the Wi-Fi defaults in a way that touches the
management network. The entry of 2026-12-28 on `docs/src/contributors/upstream-watch.md` lists
each item with its source; read it first.

The baseline stays 25.12 (ENK-BASE-001). This is a move inside it, and the first one: the way
it is done here is the way a patch release will be done later.

One thing to know before starting (upstream watch, 2026-12-29). A point release fixes the
kernel and the target files only. The base packages come from the one feed of the series, as it
is on the day it is read. So this package does not lock "the packages of 25.12.7": it locks the
target files of 25.12.7 and the series' packages of the day of the relock, all read on one day.
The lock states that day.

## 2. The steps

Each step leaves both workflows green, except where a step says that it is finished together
with the next.

### Step 1 — The relock takes nothing on trust

`openwrt/lock-packages.sh:108–112` hashes a package into the lock when the file is already in
the local mirror folder, without a download and without a comparison; and nothing checks
OpenWrt's own signature on what it reads.

| # | Becomes |
|---|---|
| 1 | The hash that enters the lock for a package is the one OpenWrt's package index gives for it, and the index's signature is verified with OpenWrt's keys as the Image Builder carries them. A file in the local folder that has another hash is replaced, and the script says so |
| 2 | The `sha256sums` file of a target, from which the SDK's and the Image Builder's hashes are taken, is verified against the signature published beside it. The report names the key |

| 3 | Every file the relock reads goes into the store directory by its hash (`013 / input-store`, step 4). The store of the new lock is published, and checked at its address, before the commit that changes the lock is pushed (ENK-BUILD-014). Its release is named `25.12.7-1` |

If the platform's tools do not allow one of the first two, stop this step and report what they
do allow. The publication of row 3 is arranged with the architect: the store repository is the
owner's.

### Step 2 — The inputs

`openwrt/lock/inputs.json`, in the form `013 / input-store` gave it: `release`, `read_from`,
`store`, and for each archive a build reads (three Image Builders; the SDKs of `ramips/mt7621`
and `x86/64`) its file name, SHA-256 and where it was read from, from the verified `sha256sums`
of 25.12.7. `toolchain_dir_glob` if the toolchain's name changed.

For cross-checking only, as the download tree listed them on 2026-12-28 for `ramips/mt7621`:

| Item | Value |
|---|---|
| SDK, SHA-256 | `9d11a54d3cebc81879a9c4b1a68e871cbeba230ac89a4502ee36a21bbd888077` |
| Image Builder, SHA-256 | `942550b7cbc6bb891701e2c1bac2861515b0b3364df49c5af2466659b496bd3a` |
| Revision | `r33553-be3d18fc70` |

The tree is the source, not this table. If they differ, stop and report.

### Step 3 — The package locks

`openwrt/lock-packages.sh PROFILE --apk …` for `elecom_wrc-1167gst2`, `buffalo_wcr-1166ds` and
`x86_64_generic`. The diff of each `openwrt/lock/packages/<profile>.json` is reviewed like code:
the report lists every package whose version changed, old and new, and explains every package
that appeared or disappeared. For these the report gives the version before and after by name:
`procd`, the `wpad` or `hostapd` variant in use, `wifi-scripts`, `dnsmasq`, `busybox`,
`libustream-mbedtls`, `libmbedtls`, `uclient-fetch`, `firewall4`, `netifd`, `ubus`, `ucode`.

### Step 4 — The carried patch

`openwrt/patches/0001-wifi-scripts-owe-transition-bss-mac.patch` changes
`/usr/share/ucode/wifi/ap.uc`. Upstream changed that file in about eleven commits between
25.12.5 and 25.12.7.

| Case | Do |
|---|---|
| The file of the locked `wifi-scripts` already contains the upstream fix (commit `1789118599`) | Remove the patch, and what applies it on the test VM (`tests/vm/files`). The VM run of step 6 must then show two different BSSIDs for the two networks of "Open to every device" without it |
| It does not | Refresh the patch against the locked file so that it applies exactly. Update its header: "Applies to" names 25.12.7; the removal condition is read again and stays or is reworded. The copy the test VM applies stays in step |

The image build stops when the patch does not apply exactly (package `013 /
ci-and-build-gates`, step 5). That stop is the signal for this step, not an obstacle to work
around.

### Step 5 — The test VM, from the lock

The VM's base image moves to 25.12.7: `tests/vm/image.sh`, `.github/workflows/vm.yml`, and
whatever else names the point release as the thing in use.

`tests/vm/image.sh:23–29, 44–47` assembles the VM's image from the feed of the day. The VM
tests therefore run on whatever the series' feed holds that day, which need not be what the
lock holds; and it is the last build that reads OpenWrt directly (ENK-BUILD-008).

| # | Becomes |
|---|---|
| 1 | The VM's image has a package lock of its own, written by the same relock on the same day: the set of `x86_64_generic` and the tools the tests need (`tests/vm/image.sh:44`) |
| 2 | `tests/vm/image.sh` builds from that lock and the store, as `openwrt/build-image.sh` does, with no feed |
| 3 | Every package the VM's lock shares with `x86_64_generic` has the same version and hash in both: a check that CI runs |
| 3a | The profile `x86_64_generic` leaves out `bnx2-firmware`, `i915-firmware-dmc` and `r8169-firmware` (`image.packages_remove`): a virtual machine has none of that hardware, and the three state no licence, which the store would have to distribute them under |
| 4 | In `vm.yml`, OpenWrt's download host is unreachable for the whole job |

Steps 2 to 5 may be finished together; the trunk is green again at the end of step 5.

### Step 6 — What changed underneath, checked on the VM

The whole chain, `tests/vm/run-all.sh`, passes on the new base. Beyond it:

| # | Changed in | Check on the VM | If it fails |
|---|---|---|---|
| 1 | 25.12.6: `sae` and `sae-mixed` no longer offer GCMP-256 and SAE-EXT-KEY by default. The management Wi-Fi is `sae-mixed` (`crates/enkrnett-model/src/plan.rs:505`) | A simulated station joins the management Wi-Fi with SAE, and another with WPA2-PSK. The key management and cipher lines of the generated access-point configuration are recorded, before and after | Report. Do not change the mode in the plan: that is a design decision |
| 2 | 25.12.6: beacon protection is on by default where PMF is | Recorded for the guest OWE network and the management network: on or off in the generated configuration. Simulated stations join both | Report |
| 3 | 25.12.6: a new option `transition_disable` | The generated configuration of the guest networks does not set it (ENK-OWE-010) | Report: a requirement would fail |
| 4 | 25.12.6, 25.12.7: `ap.uc` | "Open to every device": two networks, two different BSSIDs, the hidden one named as the plan says, a station that supports OWE moves to it. "Encrypted only": one network. A change from one mode to the other and back | Report |
| 5 | 25.12.7: hostapd, PMF across radios | PMF is required on the OWE network in the generated configuration, as before | Report |
| 6 | 25.12.7: `uclient-fetch` and large response headers | One fetch, by hand, of the address in `openwrt/package/enkrnett/files/enkrnett.config:8` with the device's own downloader as the daemon runs it (`/bin/uclient-fetch -q -O - --timeout=15 URL`), from the VM through its uplink. Nothing is published there; what is recorded is how the downloader ends: the status, and whether TLS and the redirect worked | Record only. Not a CI test: it depends on the outside |
| 7 | The measurements | The observations of M-6 and the rows of M-8 part 1 that the chain reproduces are named in the report with their result on 25.12.7. Those it does not reproduce are listed, each with "observed again by hand" and the result, or "not observed again" | Report every difference from the measurement page |

### Step 7 — Figures and the image

| # | What |
|---|---|
| 1 | The three squashfs figures and the daemon's hash, before and after. A new SDK may change the daemon's bytes. **If the daemon's figure rises above its budget, stop:** the budget changes only through RFC 018 (step 10 of `013 / ci-and-build-gates`) |
| 2 | The size of every device image beside its limit (ENK-FOOT-004) |
| 3 | The image inspection passes for every image; the manifest equals the new lock |
| 4 | Both device images built twice and compared |

### Step 8 — An installed 0.3.0 reaches this build

Once, on the VM: a system installed from the tag `0.3.0` (on 25.12.5), with an owner, a
management key and changed settings, updates through the daemon to the build of this package (on
25.12.7). Owner, key, settings and identifier are kept (ENK-UPD-004); the first start reports
the update as done (ENK-UPD-005). `tests/vm/update-install.sh` and `successor.sh` are the
material; the predecessor is built from the tag, not from the working tree.

### Documents

What names the point release as the present state is updated: `docs/src/contributors/
building-and-testing.md`, `docs/src/design/build.md`, `docs/src/design/platform.md`, the notes
in `tests/traceability.py`, the string in `crates/enkrnettd/src/platform/mock.rs`. What records
the past is not touched: the measurement reports, the release pages, the verification records
of M1 to M3, the RFCs.

## 3. What this package does not do

| Not here | Where |
|---|---|
| Any change to the plan the daemon writes, the Wi-Fi modes included | A finding of step 6 goes to the architect |
| The new options of 25.12.6 put to use (`sae-compat`, `transition_disable`) | A design question; not asked here |
| The store tool and the builds that read it | Package `013 / input-store`, before this one |
| OpenWrt's next major release | RFC 023, when its first release candidate exists |
| The device | Nothing here needs the router |
