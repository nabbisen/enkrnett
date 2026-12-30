# Report — work package 013 / input-store

| | |
|---|---|
| **Package** | `013 / input-store` (`rfcs/handoffs/013-build-release-update/input-store/`) |
| **RFC** | 013 Build, release, update, and upgrade; RFC 018 §1.9 |
| **Carried out by** | |
| **Written against** | `cd1089f` |
| **First and last commit of the work** | |
| **State** | Draft · Steps 1 and 2 ready for review · Step 2a ready for review · Ready for review · Accepted to step 2a · Accepted · Returned |
| **The local branch of steps 2, 2a and 3** | Its name and its last commit |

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
| 1 The store tool (`main`) | | | | | |
| 2 The record, `publish` (local branch) | | — | — | | |
| 2a The source of what the project passes on (local branch) | | — | — | | |
| Hand-over: the rehearsal with the real files (repository, tag, time, the largest file, refusals) | — | — | — | — | |
| Hand-over: the showing of rows 6 and 7 of `publish` (a whole small publication; a refusal by the real host) | — | — | — | — | |
| Hand-over: the showing that `publish` sends no build archive (a whole small publication of a lock that names one) | — | — | — | — | |
| Hand-over: `store.sh check ADDRESS` | — | — | — | — | |
| 3 A build reads its packages from the store (local branch) | | — | — | | |
| The branch proven: local runs; `ci` on the pull request; `vm` on the branch | | | | | |
| Steps 2, 2a and 3 brought to `main`, one push | | | | | |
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
| `read_on` | | |
| Bound for the feed's packages: the last commit of the branch not after the end of `read_on`, UTC | | |
| Does the bound equal the handoff's cross-check? | | |
| Entries that state no recipe directory | | |
| Entries that state no licence (`null`) | | |

## The source set (step 2a)

Handed to the architect as soon as it is measured, before the rest of the step.

| Figure | Value |
|---|---|
| Source files in all; of them trees, targets' records, source archives | |
| Bytes in all; the largest file, with its name | |
| The public files, packages and source together, against the host's 998 | |
| Time of the tool's run; time of `check` on the directory | |
| What the host had to have for OpenWrt's download of a recipe to run | |
| What was compiled, and was any of it for a target? | |
| Archives for which no recipe gave a SHA-256 | |
| Archives fetched for recipes of both trees; for recipes of the tree of the feed only | |
| Packages the configuration selected that the lock does not name, for each tree and target | |
| Files a recipe's download left beside its stated source: each with its entry, and held or not | |
| Control characters other than the line feed in `SOURCE.md`, `source.md` and `INDEX.tsv` of the present lock (the tab of the index aside); notices whose line endings were written as the document's | |
| The set against the handoff's expectation (archives, public files) | |
| Was one of the six stops met? | |

Every source archive.

| File | SHA-256 | Bytes | Fetched for: tree, recipe |
|---|---|---|---|
| | | | |

The comparison of versions, for every locked package of the feed.

| Package | Locked version | Version the recipe states in the bound's tree | Equal |
|---|---|---|---|
| | | | |

The tree archives.

| Commit | File | SHA-256 | Same bytes on a second making |
|---|---|---|---|
| | | | |

The notices.

| Package | `reason` | Archive (file name, SHA-256) | Files in it | The lines of `WHENCE` that were followed, where the archive has that file |
|---|---|---|---|---|
| | | | | |

Every locked package that installs a file or a link under `/lib/firmware`, as the tool found
them.

| Package | Profile | Files there | Has a notice |
|---|---|---|---|
| | | | |

`SOURCE.md` as the tool makes it for the present lock, whole, follows here.

## Every new check, failing once

| Check | How it was made to fail | What it printed |
|---|---|---|
| | | |

## What still names OpenWrt's address

The search of step 3 for an address from which a file of a build could be fetched, and its
result. Expected: `openwrt/lock-packages.sh`, `tests/vm/image.sh`, and the `read_from` fields
of the lock.

## `git grep -i mirror`

Every remaining hit, with its reason.

## `publish`, shown by hand (step 2)

The three runs with their output: whole, refused, interrupted and resumed.

| What the host did | Observed |
|---|---|
| Does a draft make a git tag? | |
| Can a draft's assets be downloaded and checked? | |
| Immutable releases: was the setting on, and what could still be changed after publication? | |
| Uploads: how many, how long, any refusal for a rate limit | |
| Adding a file to the published release, and deleting one: what the host answered | |
| The scratch repository may be deleted | Yes · Not yet, because |

## Met beside the task

| What | Where | Why it matters |
|---|---|---|
| | | |

## Questions for the architect

| # | Question |
|---|---|
| | |
