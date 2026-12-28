# Handoff — RFC 005 Devices, OpenWrt baseline, and installation

**Entry point.** Start here.
**RFC.** [`005-devices-baseline-installation`](../../accepted/005-devices-baseline-installation.md)
**State.** Follows the RFC: accepted on 2026-09-29. Work may start.

## What this folder is

The work packages that carry out RFC 005. A work package is one task for the development team:
what to build, how it is accepted, and the form of its report. Each package has a folder of its
own here. A package is written `005 / name`.

| Package | For release | Content | State |
|---|---|---|---|
| [`005 / baseline-25-12-7`](./baseline-25-12-7/implementation-handoff.md) | 0.3.1 | The lock moved from OpenWrt 25.12.5 to 25.12.7; the carried patch; what the point releases changed underneath, checked on the VM | **Written, held.** Written 2026-12-28 against commit `cd1089f`, to come after `013 / ci-and-build-gates` steps 1 to 9. Since that day the lock of 25.12.5 can no longer be fetched from OpenWrt (`docs/src/contributors/upstream-watch.md`); whether this package goes first, and where the project's own copy of the packages lives, is with the owner |

The rules for every package are in the
[handoff folder of RFC 013](../013-build-release-update/README.md#rules-for-every-package) and
hold here unchanged.

## Read first

| Order | Document | Why |
|---|---|---|
| 1 | [RFC 005](../../accepted/005-devices-baseline-installation.md) §5 | What a baseline is |
| 2 | [RFC 013](../../accepted/013-build-release-update.md) §3, §6 | The lock; where packages come from |
| 3 | `docs/src/contributors/releasing.md` §1 item 3 | How the lock is changed |
| 4 | `docs/src/contributors/upstream-watch.md`, the entry of 2026-12-28 | What 25.12.6 and 25.12.7 changed, and why each matters here |
| 5 | `docs/src/measurements/m-6-simulated-radios.md`, `m-8-separation.md` | What was observed on 25.12.5 |
