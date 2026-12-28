# Report — work package 013 / ci-and-build-gates

| | |
|---|---|
| **Package** | `013 / ci-and-build-gates` (`rfcs/handoffs/013-build-release-update/ci-and-build-gates/`) |
| **RFC** | 013 Build, release, update, and upgrade |
| **Carried out by** | |
| **Written against** | `cd1089f` |
| **First and last commit of the work** | |
| **State** | Draft · Ready for review · Accepted · Accepted, step 10 open · Returned |

## Summary

Three or four sentences: what is in place, what is not, what the architect has to decide.

## Before starting

| Question | Answer |
|---|---|
| Had the files this package names changed since `cd1089f`? | |
| Figure and hash of the device daemon before the work (`mips` job) | |
| Tests per suite before the work | |

## Steps

One row per step. A step that was not done says why.

| Step | Commits | `ci` run | `vm` run | Daemon hash unchanged | Notes |
|---|---|---|---|---|---|
| 1 Test modules | | | | | |
| 2 Inputs of CI | | | | | |
| 3 Audit job | | | | | |
| 4 Shell scripts | | | | | |
| 5 Build | | | | | |
| 6 Image inspection | | | | | |
| 7 Release tools | | | | | |
| 8 Release gate | | | | | |
| 9 Notices | | | | | |
| 10 After RFC 018 | | | | | |

## Every new check, failing once

| Check | How it was made to fail | What it printed |
|---|---|---|
| | | |

## Figures

| Quantity | Before | After | Budget |
|---|---:|---:|---:|
| Daemon in squashfs, KiB | | | |
| UI in squashfs, KiB | | | |
| Everything else in squashfs, KiB | | | |
| Tests: model, daemon, release tool, UI, browser, VM | | | — |

## The images against 0.3.0 (step 5)

Per device image: the differences found, and whether they are the two expected ones.

## The traceability gate (step 8a)

| | Count |
|---|---:|
| Verified by the named method | |
| Verified by another means | |
| Open, closed by a release | |
| Open, waiting for something outside | |
| Not decided by the script; for the architect | |

The undecided ones by identifier, each with what exists for it.

## What still moves by itself (step 2)

| Input | Why it cannot be fixed | What notices when it moves |
|---|---|---|
| | | |

## Met beside the task

Defects, documents that say what the code does not, requirements that read two ways. Reported,
not fixed.

| # | What | Where | Suggested owner |
|---|---|---|---|
| | | | |

## Questions for the architect

| # | Question | Blocks |
|---|---|---|
| | | |
