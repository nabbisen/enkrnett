# Report — work package 013 / input-store

| | |
|---|---|
| **Package** | `013 / input-store` (`rfcs/handoffs/013-build-release-update/input-store/`) |
| **RFC** | 013 Build, release, update, and upgrade; RFC 018 §1.9 |
| **Carried out by** | |
| **Written against** | `cd1089f` |
| **First and last commit of the work** | |
| **State** | Draft · Steps 1 and 2 ready for review · Ready for review · Accepted to step 2 · Accepted · Returned |

## Summary

Three or four sentences: what is in place, what is not, what the architect has to decide.

## Before starting

| Question | Answer |
|---|---|
| Had the files this package names changed since `cd1089f`? | |
| Figure and hash of the device daemon before the work (`mips` job) | |
| Tests per suite before the work | |
| State of `ci` and `vm` on the trunk before the work, with the runs | |

## Steps

One row per step. A step that was not done says why.

| Step | Commits | `ci` run and state | `vm` run and state | Daemon hash unchanged | Notes |
|---|---|---|---|---|---|
| 1 The store tool | | | | | |
| 2 The lock's record | | | | | |
| Hand-over: `store.sh check ADDRESS` | — | — | — | — | |
| 3 A build reads the store | | | | | |
| 4 The relock fills a store | | | | | |
| 5 A release checks its store | | | | | |

## The lock entries, before and after

Per lock file: the number of entries, and the result of comparing `name`, `version`, `sha256`
and the path (now `read_from`) entry by entry.

| Lock | Entries | Differences |
|---|---:|---|
| `elecom_wrc-1167gst2` | | |
| `buffalo_wcr-1166ds` | | |
| `x86_64_generic` | | |

## The source record (step 2)

| Item | Value | How found |
|---|---|---|
| Branch | | |
| Revision of the point release (target files) | | |
| Bound for the feed's packages: the branch's head on 2026-11-27 | | |
| Packages that state no recipe directory | | |
| Packages that state no licence | | |

## Every new check, failing once

| Check | How it was made to fail | What it printed |
|---|---|---|
| | | |

## What still names OpenWrt's address

The search of step 3 and its result. Expected: `openwrt/lock-packages.sh`, `tests/vm/image.sh`,
and the `read_from` fields of the lock.

## `publish`, shown by hand (step 1)

The command, its output, and the confirmation that the scratch repository was deleted.

## Met beside the task

| What | Where | Why it matters |
|---|---|---|
| | | |

## Questions for the architect

| # | Question |
|---|---|
| | |
