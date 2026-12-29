# Work package 013 / input-store — acceptance checklist

**Entry point.** [The folder's README](../README.md) ·
**The work.** [implementation-handoff.md](./implementation-handoff.md)

The package is accepted when every row applies. A row that cannot be met is reported with its
reason; it is not marked met.

## The whole package

| # | Check |
|---|---|
| 1 | The report follows [report-template.md](./report-template.md) and names the commit of every step. |
| 2 | The workflows are in the state the handoff's table gives for each step; the report names the runs. From step 3 on, `ci` and `vm` are green on the last commit of every step. |
| 3 | No `name`, `version` or `sha256` of any lock entry changed, from the first commit to the last. The report shows the comparison. |
| 4 | The daemon built by the `mips` job has the same hash and the same figure, 300 KiB, throughout. |
| 5 | No test was removed or weakened. Every new check was made to fail once, and the report says how. |
| 6 | No operator-facing sentence, no API shape and no stored format changed. |
| 7 | The word "mirror" and the name `ENKRNETT_MIRROR` are gone from scripts, comments, workflows and the contributor pages. `git grep -i mirror` finds only what records the past: the RFCs, the release pages, the changelog, the upstream watch. |
| 8 | The contributor pages and `docs/src/design/build.md` describe the build as it is after the package. |
| 9 | What was met beside the task is listed in the report, not fixed. |

## Per step

| Step | Check |
|---|---|
| 1 | `check` passes on a complete store directory, and fails naming the hash when a file is missing and when a byte is changed. It reports every failure, not the first. |
| 1 | `add` never overwrites: other bytes under an existing name are refused, and the file is unchanged afterwards. |
| 1 | `publish` creates a draft, uploads, checks the draft's assets against the lock, and only then publishes; it refuses an existing tag. Shown once by hand on a private scratch repository, which was deleted afterwards. The release it made was not marked as latest. |
| 1 | `index` gives the same bytes on a second run. |
| 2 | Every package of the three locks has `origin` and `license`, read from the package file. Packages that state neither are listed in the report. |
| 2 | `read_on` is 2026-11-27. `source` has the branch, the point release's revision for the target files, and the bound for the feed's packages; the report says which commit the bound is and how it was found. |
| 2 | `source-offer.md` no longer says that the packages were built from the tag. Its OpenWrt part and the store's `SOURCE-OFFER.md` come from one function. Its last section is word for word the text the architect brought. |
| Hand-over | `store.sh check ADDRESS` passes, run by the team, before step 3 starts. |
| 3 | `inputs.json` is format 2 and names the store. No entry for the SDK of `ramips/mt76x8`. No comment speaks of a mirror. |
| 3 | One function fetches every archive and every package, by hash, from the store. `build-mips.sh` and `tests/vm/package.sh` have no copy of their own. |
| 3 | The local cache is `openwrt/.cache/store/<hash>`. An archive is unpacked under a directory named by its hash: shown with a cache that also holds another archive's tree. |
| 3 | `build-image.sh` has no `--live`. No script except `lock-packages.sh` and `tests/vm/image.sh` contains or reads an address of OpenWrt: shown by a search, in the report. |
| 3 | `ENKRNETT_STORE` naming a directory builds an image with the network off: shown once, locally. |
| 3 | In CI, a fetch from OpenWrt's download host fails in `mips`, in `images`, and in `vm` after the image step: shown once. The caches hold `openwrt/.cache/store` only. No job has a credential for the store. |
| 3 | With one file removed from a local store directory, the build stops and names the hash and the file. It does not fetch it from anywhere else. |
| 4 | The relock fetches every file in its run and adds it to the store by hash; a file of the same name left by an earlier run is not used: shown with a planted file of other bytes. |
| 4 | A relock of one profile was run and not committed; the report says how its result differs from the committed lock. |
| 4 | `releasing.md` §1 gives the order: relock, check the directory, publish, check the address, the address into the lock, then the commit. |
| 5 | `release-assemble.sh` stops when the store does not answer for one hash: shown against a store directory with a file removed. With `--offline-store` it checks both places and the build report says so; without it the report says the offline place was not checked. |

## Review outcome

The architect records one of these in the folder's README, with the date:

| Outcome | Meaning |
|---|---|
| Accepted | Every row applies |
| Accepted to step 2 | Steps 1 and 2 apply; the first publication may be arranged |
| Returned | With the rows that do not apply |
