# Work package 005 / baseline-25-12-7 — acceptance checklist

**Entry point.** [The folder's README](../README.md) ·
**The work.** [implementation-handoff.md](./implementation-handoff.md)

The package is accepted when every row applies. A row that cannot be met is reported with its
reason; it is not marked met.

## The whole package

| # | Check |
|---|---|
| 1 | The report follows [report-template.md](./report-template.md) and names the commit of every step. |
| 2 | Both workflows, `ci` and `vm`, are green on the last commit; the report names the runs. |
| 3 | No test was removed or weakened. The number of tests per suite before and after is in the report. |
| 4 | Nothing in `crates/enkrnett-model/src/plan.rs` changed. No operator-facing sentence, no API shape and no stored format changed. |
| 5 | `grep -rn "25\.12\.5"` over the tracked files finds only records of the past, and the report lists where. |
| 6 | What was met beside the task is listed in the report, not fixed. |

## Per step

| Step | Check |
|---|---|
| 1 | A package file with a wrong hash, placed in the local folder before a relock, does not reach the lock: shown. The package index's signature and the signature of `sha256sums` are verified, and a changed byte in either stops the script: shown. |
| 1 | Every file of the new lock is in the store: `store.sh check` passed on the directory and, after publication, on the address, before the commit that changes the lock was pushed. The report has both outputs. |
| 2 | The hashes of the five archives a build reads in the lock equal the verified `sha256sums` of 25.12.7; for `ramips/mt7621` they also equal the handoff's cross-check table, or the difference was reported before going on. |
| 3 | The report lists every changed package with both versions, explains every added or removed one, and gives the named components' versions. |
| 4 | Either the patch is gone, with the two BSSIDs shown to differ without it; or it applies with no offset and no fuzz to the locked file and its header names 25.12.7. No image holds a `.orig` or `.rej` file. |
| 5 | The VM boots 25.12.7: its own version output is in the report. |
| 5 | The VM's image is built from a lock of its own and the store, with no feed. Every package it shares with `x86_64_generic` has the same version and hash in both locks, and CI checks that. OpenWrt's download host is unreachable for the whole `vm` job: shown once. No script but the relock contains or reads an address of OpenWrt. |
| 6 | `tests/vm/run-all.sh` passes. Rows 1 to 5 of the handoff's table have their evidence in the report: the configuration lines, the stations' joins. Row 6 has the downloader's own output. Row 7 names every observation of M-6 and every row of M-8 part 1 with its result. |
| 7 | The three figures, the daemon's hash and every image's size are in the report beside their budgets; none exceeds one. The image inspection passes; both device images were built twice and compared. |
| 8 | The update from the tag `0.3.0` to this build ran on the VM; the report shows owner, key, settings and identifier before and after, and the update reported as done. |

## Review outcome

The architect records one of these in the folder's README, with the date:

| Outcome | Meaning |
|---|---|
| Accepted | Every row applies |
| Returned | With the rows that do not apply |
