# Work package 013 / ci-and-build-gates — acceptance checklist

**Entry point.** [The folder's README](../README.md) ·
**The work.** [implementation-handoff.md](./implementation-handoff.md)

The package is accepted when every row applies. A row that cannot be met is reported with its
reason; it is not marked met.

## The whole package

| # | Check |
|---|---|
| 1 | The report follows [report-template.md](./report-template.md) and names the commit of every step. |
| 2 | Both workflows, `ci` and `vm`, are green on the last commit of every step; the report names the runs. |
| 3 | From step 1 to step 9 the daemon built by the `mips` job has the same hash and the same figure, 300 KiB. |
| 4 | No test was removed or weakened. The number of tests per suite before and after is in the report. |
| 5 | Every new check was made to fail once, and the report says how. |
| 6 | No operator-facing sentence, no API shape and no stored format changed. |
| 7 | `docs/src/contributors/building-and-testing.md`, `releasing.md` and `docs/src/design/build.md` describe the build and CI as they are after the package. |
| 8 | What was met beside the task is listed in the report, not fixed. |

## Per step

| Step | Check |
|---|---|
| 1 | `grep -rn "mod tests {" crates --include='*.rs'` finds nothing. |
| 2 | No action is named by a tag or a branch. No job runs on `ubuntu-latest`. The host toolchain's version appears in one place. `rust-version` equals a version that a CI step builds with. mdBook has one version. No `cargo build`, `test`, `check`, `clippy` or `run` in a workflow or a script is without `--locked`. Every job has a run-time limit. `ci` has a weekly trigger. |
| 2 | The report lists what still moves by itself, and why it cannot be fixed. |
| 3 | The job `audit` exists and fails on an advisory: shown by removing one line of the ignore list on a branch that is not pushed to the trunk, or in a local run, with the output in the report. The ignore list holds exactly the three identifiers, each with its reason and its removal step. `npm audit` runs for `ui/` and `tests/browser/`. |
| 4 | `shellcheck` runs in CI at one version over the three groups of scripts. Every exclusion has a reason. |
| 5 | The build scripts set the umask. The squashfs root directory of every built image has mode 0755. No image holds `ap.uc.orig`. The carried patch applies with no offset and no fuzz, and the build stops when it does not: shown with a deliberately shifted patch. |
| 5 | The SDK and the Image Builder used are the ones the lock names: shown by a cache that holds another version's directory. CI caches no unpacked tree. |
| 5 | The report compares the device images with those of 0.3.0 and finds exactly the two expected differences. |
| 6 | The inspection runs on every image of the `images` job and fails the job. It reads the squashfs inside the image file. Rows 1 and 3 of its table were shown to fail on an image built before step 5. The list of paths that neither a package nor the overlay explains is in the script, with a reason each. |
| 7 | `enkrnett-release sign` and `index --out` refuse an output that is one of their inputs, and a test shows the input unharmed. Nothing is deleted before the new file is complete. |
| 7 | `openwrt/release-assemble.sh` stops when a profile was not built twice or differed, and its development option marks the build report. The package in the release directory is the one the build records name by hash. |
| 8a | The traceability script puts every requirement due at or before 0.3.0 into one of the three states, or lists it for the architect. A source file that only names an identifier no longer counts. The open entries and `docs/src/verification/open.md` name the same identifiers, and the script fails when one is removed from either: shown. |
| 8a | The gate fails for a release that an open entry names as the one that closes it: shown with `--release 0.3.2`. |
| 8a | The report per RFC exists and agrees with the table. |
| 8b | Each of the four checks fails when the thing it checks is wrong: shown once each. |
| 9 | The notices file names every crate linked into the device daemon and every package in the UI bundle, with licence and copyright lines; a second generation gives the same bytes; CI fails when a lock changes and the file does not. It is in the package, in the image and in the release directory. `NOTICE` exists. The figure for "everything else" before and after is in the report and within its budget. |
| 10 | Started only after RFC 018 was accepted. The budgets in the lock are those of RFC 018 §3.4 and their sum is checked. `cargo audit` passes with an empty ignore list and fails on a yanked crate. The daemon's figure before and after is in the report. |

## Review outcome

The architect records one of these in the folder's README, with the date:

| Outcome | Meaning |
|---|---|
| Accepted | Every row applies |
| Accepted, step 10 open | Rows 1 to 9 apply; step 10 waits for RFC 018 |
| Returned | With the rows that do not apply |
