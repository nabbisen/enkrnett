# Report — work package 005 / baseline-25-12-7

| | |
|---|---|
| **Package** | `005 / baseline-25-12-7` (`rfcs/handoffs/005-devices-baseline-installation/baseline-25-12-7/`) |
| **RFC** | 005 Devices, OpenWrt baseline, and installation; 013 §3 for the lock |
| **Carried out by** | |
| **Written against** | `cd1089f` |
| **First and last commit of the work** | |
| **State** | Draft · Ready for review · Accepted · Returned |

## Summary

Three or four sentences: what moved, what the new point release changed for Enkrnett, what the
architect has to decide.

## Before starting

| Question | Answer |
|---|---|
| Had the files this package names changed since `cd1089f`, other than by `013 / ci-and-build-gates`? | |
| The three squashfs figures and the daemon's hash before the work | |
| Tests per suite before the work | |

## Steps

| Step | Commits | `ci` run | `vm` run | Notes |
|---|---|---|---|---|
| 1 Relock rule | | | | |
| 2 Inputs | | | | |
| 3 Package locks | | | | |
| 4 Carried patch | | | | |
| 5 Test VM | | | | |
| 6 Checks on the VM | | | | |
| 7 Figures and image | | | | |
| 8 Update from 0.3.0 | | | | |

## Signatures (step 1)

| Verified | With which key | How a changed byte was shown to stop the script |
|---|---|---|
| The package index | | |
| `sha256sums` of each target | | |

## Packages (step 3)

Per profile: every package whose version changed.

| Profile | Package | 25.12.5 | 25.12.7 |
|---|---|---|---|
| | | | |

Added or removed, with the reason:

## The carried patch (step 4)

Removed or refreshed; the evidence.

## Checks on the VM (step 6)

| # | Check | Result | Evidence |
|---|---|---|---|
| 1 | Management Wi-Fi: SAE station, WPA2-PSK station; the configuration lines before and after | | |
| 2 | Beacon protection, guest and management | | |
| 3 | No `transition_disable` on the guest networks | | |
| 4 | Both guest modes, and the change between them | | |
| 5 | PMF required on the OWE network | | |
| 6 | The downloader against the provisional address | | |

Observations of M-6 and rows of M-8 part 1 on 25.12.7:

| Measurement | Observation or row | On 25.12.5 (the page) | On 25.12.7 | By the chain or by hand |
|---|---|---|---|---|
| | | | | |

## Figures (step 7)

| Quantity | Before | After | Budget |
|---|---:|---:|---:|
| Daemon in squashfs, KiB | | | |
| UI in squashfs, KiB | | | |
| Everything else in squashfs, KiB | | | |
| Image, `elecom_wrc-1167gst2`, bytes | | | |
| Image, `buffalo_wcr-1166ds`, bytes | | | |

Daemon hash before and after; built twice identical or not, per image.

## The update from 0.3.0 (step 8)

| Item | Before | After |
|---|---|---|
| Owner logs in with the same password | | |
| Management key | | |
| Settings | | |
| Device identifier | | |
| `update.last_result` | — | |

## Where 25.12.5 is still named

Every remaining place, and why it is a record of the past.

## Met beside the task

| # | What | Where | Suggested owner |
|---|---|---|---|
| | | | |

## Questions for the architect

| # | Question | Blocks |
|---|---|---|
| | | |
