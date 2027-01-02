# Work package 013 / input-store — acceptance checklist

**Entry point.** [The folder's README](../README.md) ·
**The work.** [implementation-handoff.md](./implementation-handoff.md)

The package is accepted when every row applies. A row that cannot be met is reported with its
reason; it is not marked met.

## The whole package

| # | Check |
|---|---|
| 1 | The report follows [report-template.md](./report-template.md) and names the commit of every step. |
| 2 | The workflows are in the state the handoff's table gives; the report names the runs. `vm` was never red through this package. From the push that brings steps 2, 2a and 3 to `main`, `ci` and `vm` are green on the last commit of every step. |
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
| 2 | The document about the source no longer says that the packages were built from the tag. It has the table of every package and the part for the archives, and one function makes it for a release and for the store. |
| 2 | `publish` refuses a published release or a tag of that name, and a draft of that name without `--resume`. It creates a draft, uploads, checks every asset of the draft against the lock, and only then publishes, not marked as latest. |
| 2 | `publish --resume` keeps what is right, replaces an asset that is incomplete or wrong, and stops on an asset it does not know. Nothing of a published release is touched by any path of the script. |
| 2 | Shown once by hand on the scratch repository: a whole run, a refused second run, an interrupted run that went on, and one attempt each to add a file to the published release and to delete one. The report says what the host did (a draft and its tag; downloading a draft's assets; whether the published release could still be changed) and that the scratch repository may be deleted. |
| 2a | The figures of the source set were reported before anything else of the step was handed back: files, bytes, the largest file, the number of public files against the host's limit, how long `check` takes on the directory, and every archive with the recipes that fetched it. None of the six stops was met, or the step stopped there and said so. The architect has read each archive for what it is. |
| 2a | `openwrt/lock/source.json` names two trees, the three records of each target and every source archive, each with its SHA-256, and for each archive the recipes that fetched it. A second run of the tool wrote the same file. Every file it names is in the store directory, and `check` passes on it. |
| 2a | A tree archive made a second time has the same SHA-256, and unpacks to the tree of its commit: shown. `version.buildinfo` of each target states the lock's `target_revision`. |
| 2a | Every source archive was fetched by OpenWrt's own download of one recipe, which checked it against that recipe; the tool has no fetch of its own for them, and no download of everything. The configuration selected the lock's packages and no others: the report shows the comparison. A failed fetch stops the tool: shown. The report lists any archive its recipe gave no SHA-256 for: expected none. A file that a recipe's download leaves beside the recipe's stated source is held only when `further-downloads.json` says it is for a locked package, and stops the tool when it has no entry: shown. The two entries are as the handoff's table gives them. The set has the three recipes of the toolchain that the handoff names. |
| 2a | `openwrt/lock/image-parts.json` has an entry for each profile, as the handoff's table gives it. A profile without one is refused: shown. |
| 2a | For every locked package of the feed, the version its recipe states in the bound's tree equals the version of the locked file: the report has the comparison, package by package. A difference stops the tool: shown with a fixture. |
| 2a | Each of the seven packages that need a notice has it, byte for byte the named files of the source archive of the locked version, and an entry in `notices.json` with its `reason`, both made from the owner's decisions. The report quotes the lines of `WHENCE` that were followed for the first three. One changed byte stops the tool: shown. The tool finds a package that needs a notice by itself, from the lock and from the package's own list of files: shown for a package that states a licence and installs a file under `/lib/firmware`; a package with only a directory there is not stopped. The report lists every locked package that installs a file there: expected the seven. |
| 2a | Both documents and `INDEX.tsv` are plain text (rule 8 of source-document.md; the handoff, *What people read is plain text*). Shown with fixtures: a notice ending its lines with a carriage return and a line feed is printed with line feeds, and its file beside the lock keeps them; a notice with a carriage return alone, with an escape character, and with a format character of Unicode each stop the tool, which names the line; a file name with a tab stops `index`. No document of the present lock holds a control character other than the line feed. |
| 2a | `SOURCE.md` and a release's `source.md` have the fixed words of [source-document.md](./source-document.md) and are made by one function. The project's own words in them contain no "offer", number of years, medium or shipment, and not the sentence about `LICENSES/`; a notice is printed as it stands, each with the sentence of its `reason`. No address in them is the store's address alone. Neither is made while a notice is missing: shown. Both are made from the repository's own lock in the tests. The report carries `SOURCE.md` as made for the present lock, whole. |
| 2a | `check`, `index` and `publish` cover the public files, packages and source files alike, with no option to leave either out, and no build archive. `check --whole` covers the build archives as well: shown with one removed. `publish` stops when it is handed a build archive to send: shown with a fixture. `publish` refuses, before it creates anything, more than 998 files or a file of 2 GiB or more: shown with a fixture. |
| 2a | No `name`, `version` or `sha256` of any lock entry changed, and the daemon's hash is the same. |
| Hand-over | `publish` keeps the pace of the handoff, tries an upload again after a fault of the host or the connection, three tries in all, and never after a refusal: shown with fixtures, and on the scratch repository by a whole small publication and by one refusal of the real host. |
| Hand-over | One whole publication on the scratch repository, of a lock of small files that names a build archive: the release holds every public file and no asset with the archive's hash. |
| Hand-over | The publication was rehearsed whole with the real files against a private repository, and ended published and read back. The report says how long it took, how the largest file went, and whether the host refused anything. |
| Hand-over | `store.sh check ADDRESS` passes, run by the team, before steps 2, 2a and 3 reach `main`. The three addresses that a release's `source.md` gives for that store answer with the files they name. |
| 3 | `inputs.json` and the package locks are format 2. `inputs.json` names the store and has no entry for the SDK of `ramips/mt76x8`. A package's `read_from` is the whole URL; a build archive keeps `url`. No comment speaks of a mirror. |
| 3 | One function returns every build archive and every package by hash, from the one place the handoff's table *Where a build reads* gives, and from no second place. `build-mips.sh`, `tests/vm/package.sh` and `tests/vm/successor.sh` have no copy of their own. A failed transfer is tried again; a wrong hash is not. |
| 3 | A transfer that breaks off is continued from the byte it reached, in the same call: shown with a stand-in that breaks off after half, where the first half is not asked for again. A host that ignores the range still gives the right file. As many attempts in a row without a byte as a transfer is tried in all end the call, which names the file and the place. Each continuation writes a line. The relock's fetches use the same function. Each step of a workflow that fetches build archives has a time limit of its own. |
| 3 | The local cache is `openwrt/.cache/store/<hash>`. An archive is unpacked under a directory named by its hash: shown with a cache that also holds another archive's tree. `ENKRNETT_SDK_DIR` and `ENKRNETT_SDK_DIR_X86` are gone. |
| 3 | `build-image.sh` has no `--live`. No script except `lock-packages.sh` and `tests/vm/image.sh` contains an address from which a file of a build could be fetched; the addresses of the build archives are read from the lock: shown by a search, in the report. |
| 3 | `ENKRNETT_STORE` naming a whole store directory builds an image with the network off: shown once, locally, through the guard for heavy runs. With the Image Builder's file taken out of that directory the build stops with the message the handoff asks for, and fetches nothing: shown. |
| 3 | In CI, a first step of `mips` and of `images` fetches the job's build archives; from the next step on OpenWrt's download host is unreachable, and in `vm` after the image step. Every package is read after that. In each place a step fails the job when that host answers: the step was shown to fail, locally. No workflow caches a package or a tree of OpenWrt (the build archives: step 6). No job has a credential for the store. |
| 3 | With one file removed from a local store directory, the build stops and names the hash and the file. It does not fetch it from anywhere else. |
| 3 | Before the push: `build-mips.sh`, the images of all three profiles and the VM chain ran locally from a whole store directory; `ci` was green on the branch's pull request and `vm` green on the branch, on the commit that was then pushed. |
| 3 | Steps 2, 2a and 3 reached `main` in one push, without a merge commit, after the store was public. The branch is gone from the public repository. |
| 4 | A package whose recipe directory is not under `feeds/base/` stops the relock, which names it: shown with a fixture. So does a package that needs a notice and has none: one that states no licence, and one that installs a file under `/lib/firmware`. |
| 4 | A resolved package with a character outside the handoff's set in its name, version, file name, recipe directory or licence stops the relock, which names the package and the field: shown with a fixture for each field but the file name, which the relock makes itself from the name, the version and a fixed ending. |
| 4 | The relock fetches every file in its run and adds it to the store by hash; a file of the same name left by an earlier run is not used: shown with a planted file of other bytes. |
| 4 | A relock of one profile was run and not committed; the report says how its result differs from the committed lock. |
| 4 | `releasing.md` §1 gives the order: relock, the reading of what a new profile's image takes, the source of the new lock, check the directory as a whole store, publish, check the address, the address into the lock, then the commit. |
| 5 | `release-assemble.sh` stops when the store does not answer for one hash: shown with `ENKRNETT_STORE` naming a directory with a file removed. With `--offline-store` it checks that directory as well, as a whole store, and stops when it fails: shown with a build archive removed; the build report says that both places answered. Without it the report says the offline place was not checked. No option leaves the first check out. |
| 6 | In `mips`, `images` and `vm` each build archive of the job is restored before the fetching step and saved directly after it, under a key made of its SHA-256 that is read from the lock, exact, with the one file as its path. A restored file with other bytes is fetched again: shown. No hash stands in a workflow. No job has a permission beyond `contents: read`. |
| 6 | After a green run on the trunk the host's caches hold the five archives and the tools' caches, and nothing else of OpenWrt: the list is in the report. The block of the host and its test are as in step 3. |
| 6 | The fetching steps have 90 minutes and the `vm` job its larger limit. The report gives how long each fetching step took on the branch and on the trunk, and that a second run on the trunk read nothing from OpenWrt in them. |
| 6 | A workflow of its own, weekly and by hand, runs one command that reads OpenWrt's `sha256sums` for every build archive of the lock and fails unless the list names the file with the lock's hash; it downloads no archive. Shown with the stand-in: the right list, another hash, a list without the name, no list. Started by hand on the trunk directly after the push: green (the host starts a workflow by hand only when its file is on the default branch). |
| 6 | The `images` job uploads `enkrnett-build-record`: every file of the release directory except those `SHA256SUMS` lists. A test shows it, also with a listed file of an unusual name, and was made to fail once. The artifact of a green run was fetched and its list of files is in the report: no image, no package. `ui-dist` and `enkrnett-mipsel_24kc` are kept one day. |
| 6 | `c4681dc` was not run again. Step 6 reached `main` in one push, without a merge commit, with both workflows green on that commit on the branch; both are green on `main`. |
| 6a | `archives` runs every third day and by hand. A job of it looks after CI's copy of every build archive the lock names, with no target and no hash in the workflow: restored by its key; fetched through the same function and saved directly after when none came back. The other job reads OpenWrt's lists as before. Each job's name says what it shows. No permission beyond `contents: read`; `ci` and `vm` unchanged. |
| 6a | A copy that comes back with other bytes fails its job and names the key and the command that deletes it; it is not fetched over there. One command decides it: shown with the stand-in for a right copy, a wrong one and none, each made to fail once. |
| 6a | Started by hand on the branch and, after the push, on the trunk: green, every copy restored, nothing fetched, nothing saved. The host's list of caches after the run on the trunk is in the report: the five keys, each with that run's time as its last access. |

## Review outcome

The architect records one of these in the folder's README, with the date:

| Outcome | Meaning |
|---|---|
| Accepted | Every row applies |
| Accepted to step 2a | Steps 1, 2 and 2a apply; the first publication may be arranged |
| Returned | With the rows that do not apply |
