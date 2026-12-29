# Work package 013 / input-store — acceptance checklist

**Entry point.** [The folder's README](../README.md) ·
**The work.** [implementation-handoff.md](./implementation-handoff.md)

The package is accepted when every row applies. A row that cannot be met is reported with its
reason; it is not marked met.

## The whole package

| # | Check |
|---|---|
| 1 | The report follows [report-template.md](./report-template.md) and names the commit of every step. |
| 2 | The workflows are in the state the handoff's table gives; the report names the runs. `vm` was never red through this package. From the push that brings steps 2 and 3 to `main`, `ci` and `vm` are green on the last commit of every step. |
| 3 | No `name`, `version` or `sha256` of any lock entry changed, from the first commit to the last. The report shows the comparison. |
| 4 | The daemon built by the `mips` job has the same hash and the same figure, 300 KiB, throughout. |
| 5 | No test was removed or weakened. Every new check was made to fail once, and the report says how. |
| 6 | No operator-facing sentence, no API shape and no stored format changed. |
| 7 | The project's copy of OpenWrt's files is nowhere called a mirror, and `ENKRNETT_MIRROR` is gone. Every remaining hit of `git grep -i mirror` is listed in the report with its reason. Expected to remain: the RFCs, the release pages, the changelog, the upstream watch and the record of M3, which tell the past; chapter 11 and the requirement tables, which change with RFC 018; the verb in `ui/src/lib/types.ts`, which is another word. |
| 8 | The contributor pages and `docs/src/design/build.md` describe the build as it is after the package. No page names a private path. |
| 9 | What was met beside the task is listed in the report, not fixed. |

## Per step

| Step | Check |
|---|---|
| 1 | `check` passes on a complete store directory, and fails naming the hash when a file is missing and when a byte is changed. It reports every failure, not the first. For an address it fetches every file. |
| 1 | `add` never overwrites: other bytes under an existing name are refused, and the file is unchanged afterwards. |
| 1 | `index STORE-DIR` has one line for every hash and place, gives the same bytes on a second run, and fails on a hash the directory lacks. |
| 1 | The tests are under `tests/build/`, and the job `tools` of `ci.yml` runs them without a network. `ci` is as before in every other job. |
| 1 | `check` passes for the three existing locks against a directory of the 318 files. |
| 2 | Every entry of `packages` and of `from_image_builder` in the three locks has `origin` and `license`, read from the package file. Where a package states no licence the field is `null`, and the report lists those packages. |
| 2 | `read_on` is 2026-11-26. `source` has the branch, the point release's revision, and the bound for the feed's packages; the report says which commit the bound is, how it was found, and whether it equals the handoff's cross-check. |
| 2 | `source-offer.md` no longer says that the packages were built from the tag. It has the table of every package and the part for the archives. Its OpenWrt part and the store's `SOURCE-OFFER.md` come from one function. The last section is word for word today's text, in one place, with the two words changed for the store. |
| 2 | `publish` refuses a published release or a tag of that name, and a draft of that name without `--resume`. It creates a draft, uploads, checks every asset of the draft against the lock, and only then publishes, not marked as latest. |
| 2 | `publish --resume` keeps what is right, replaces an asset that is incomplete or wrong, and stops on an asset it does not know. Nothing of a published release is touched by any path of the script. |
| 2 | Shown once by hand on the scratch repository: a whole run, a refused second run, an interrupted run that went on. The report says what the host did (a draft and its tag; downloading a draft's assets; whether the published release could still be changed) and that the scratch repository may be deleted. |
| Hand-over | `store.sh check ADDRESS` passes, run by the team, before steps 2 and 3 reach `main`. |
| 3 | `inputs.json` and the package locks are format 2. `inputs.json` names the store and has no entry for the SDK of `ramips/mt76x8`. A package's `read_from` is the whole URL. No comment speaks of a mirror. |
| 3 | One function fetches every archive and every package, by hash, from the store. `build-mips.sh`, `tests/vm/package.sh` and `tests/vm/successor.sh` have no copy of their own. A failed transfer is tried again; a wrong hash is not. |
| 3 | The local cache is `openwrt/.cache/store/<hash>`. An archive is unpacked under a directory named by its hash: shown with a cache that also holds another archive's tree. `ENKRNETT_SDK_DIR` and `ENKRNETT_SDK_DIR_X86` are gone. |
| 3 | `build-image.sh` has no `--live`. No script except `lock-packages.sh` and `tests/vm/image.sh` contains or reads an address from which a file of a build could be fetched: shown by a search, in the report. |
| 3 | `ENKRNETT_STORE` naming a directory builds an image with the network off: shown once, locally, through the guard for heavy runs. |
| 3 | In CI, OpenWrt's download host is unreachable in `mips`, in `images`, and in `vm` after the image step, and in each place a step fails the job when that host answers: the step was shown to fail, locally. No workflow caches a file or a tree of OpenWrt. No job has a credential for the store. |
| 3 | With one file removed from a local store directory, the build stops and names the hash and the file. It does not fetch it from anywhere else. |
| 3 | Before the push: `build-mips.sh`, the images of all three profiles and the VM chain ran locally from the store; `ci` was green on the branch's pull request and `vm` green on the branch, on the commit that was then pushed. |
| 3 | Steps 2 and 3 reached `main` in one push, without a merge commit, after the store was public. The branch is gone from the public repository. |
| 4 | A package whose recipe directory is not under `feeds/base/` stops the relock, which names it: shown with a fixture. |
| 4 | The relock fetches every file in its run and adds it to the store by hash; a file of the same name left by an earlier run is not used: shown with a planted file of other bytes. |
| 4 | A relock of one profile was run and not committed; the report says how its result differs from the committed lock. |
| 4 | `releasing.md` §1 gives the order: relock, check the directory, publish, check the address, the address into the lock, then the commit. |
| 5 | `release-assemble.sh` stops when the store does not answer for one hash: shown with `ENKRNETT_STORE` naming a directory with a file removed. With `--offline-store` it checks that directory as well and stops when it fails; the build report says that both places answered. Without it the report says the offline place was not checked. No option leaves the first check out. |

## Review outcome

The architect records one of these in the folder's README, with the date:

| Outcome | Meaning |
|---|---|
| Accepted | Every row applies |
| Accepted to step 2 | Steps 1 and 2 apply; the first publication may be arranged |
| Returned | With the rows that do not apply |
