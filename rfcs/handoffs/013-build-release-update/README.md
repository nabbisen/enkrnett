# Handoff — RFC 013 Build, release, update, and upgrade

**Entry point.** Start here.
**RFC.** [`013-build-release-update`](../../accepted/013-build-release-update.md)
**State.** Follows the RFC: accepted on 2026-10-31. Work may start.

## What this folder is

The work packages that carry out RFC 013. A work package is one task for the development team:
what to build, how it is accepted, and the form of its report. Each package has a folder of its
own here. A package is written `013 / name`.

| Package | For release | Content | State |
|---|---|---|---|
| [`013 / input-store`](./input-store/implementation-handoff.md) | 0.3.1 | The project's own store of the OpenWrt packages a build reads, addressed by hash; builds read their packages from it and from nowhere else; the lock's record of where its packages came from; the source of what the project passes on, held in the store beside the packages. **The repair of the trunk** | **Written 2026-12-29** against commit `cd1089f`, on the owner's decisions of that day (D-25 and D-26; RFC 018 §1.9); revised the same day after the development team's questions, before any work, and again for D-26. First of all packages. **In work.** Step 1 is on the trunk (`d0638a6`). Steps 1 and 2 were read on 2026-12-29, twice: **every row of the checklist for steps 1 and 2 applies.** The showing of `publish` by hand found a fault that no test could have shown, and it is repaired. Step 2a, the source, is built and its set measured (460 files of the lock in all, 3.16 GB; no stop met). The owner decided the three notices (2026-12-29). Step 2a was read on 2026-12-30: the notices, the record written twice with the same bytes, and the rehearsal of the publication with the real files, which ended published and read back, are as the checklist asks. The words of the two documents were corrected where "the release" could be read three ways and where an address did not answer, and `publish` keeps below the host's hourly limit and tries a failed upload again; both were handed back and shown the same day. **The team's work of steps 1, 2 and 2a is as the checklist asks (2026-12-30).** The architect's reading of the source archives then found that the first set held more than source, one archive without any licence among it, and that this followed from holding OpenWrt's Image Builder and SDK in a public store. **The owner decided D-27 on 2026-12-30:** the store holds the packages and their source; the two archives are read from OpenWrt by hash and are not passed on. And D-28 of the same day: a package that installs a file among the firmware files needs a notice as one that states no licence does; four more notices. The package was revised to both the same day, and corrected once more after the team's first measurement of the new set (a recipe that fetches another maker's firmware whatever is selected; the toolchain's hardening headers): step 2a was built again in its core (which archives are fetched, what the commands cover) and measured first: 367 public files, 1.14 GB, 48 source archives, each read by the architect for what it is. **Accepted to step 2a (2026-12-30):** steps 1, 2 and 2a apply, and the first publication may be arranged. One sentence was added to the document's fixed words the same day. Before the publication one rule more: what people read is plain text, and a notice's line endings are written as the document's; both were built and read first. **The first release of the store, `25.12.5-1`, was published on 2026-12-30** with the owner's consent: while the repository was private, read back file by file, and made public then. The address is in the lock on the branch, and **steps 3, 4 and 5 were read on 2026-12-31 and are as the checklist asks**, the locks unchanged entry for entry and the published documents still the ones the lock gives. The branch's workflows met a slow host at OpenWrt and are not green: a transfer that breaks off is continued, and the fetching step has its own time limit, both added to step 3 before the push; CI keeps no copy of the archives (ENK-BUILD-008). **Steps 2 to 5 reached the trunk on 2026-12-31** and were read there. The trunk was green on the first push at the fifth attempt and is red on the second, only where a job reads from OpenWrt's slow host. The owner decided D-29 and D-30 on 2027-01-01: CI keeps the five build archives between runs by their hash, and keeps of a build its record and no image. **Step 6**, written that day, builds both; it reached the trunk on 2027-01-01, the trunk is green, and it is accepted as built (2027-01-02). Next: step 6a, a small addition inside D-30: a scheduled run looks after CI's copies, so that a week without a push does not drop them. Then the package closes |
| [`013 / ci-and-build-gates`](./ci-and-build-gates/implementation-handoff.md) | 0.3.1 | The gates of CI; a build that does not depend on its host; a release gate that can fail; third-party notices | **Written, held** until `013 / input-store` is accepted: it asks for green workflows at every step. Written 2026-12-28 against commit `cd1089f`; revised 2026-12-29, when two rows of its step 5 went to `013 / input-store` |

## Rules for every package

| # | Rule |
|---|---|
| 1 | The RFC decides; the package says how. Where the two disagree, or where the work shows that the RFC is wrong, stop that step and report it. The RFC is corrected first. |
| 2 | The package names the commit it was written against. If the files it names have changed since, say so in the report before starting. |
| 3 | Every step leaves the trunk working: all tests pass, both workflows are green. A package may name an exception, with its end; `013 / input-store` does, because it is what makes the trunk green again. |
| 4 | A new check is shown to fail before it is trusted: the report says how it was made to fail, once. |
| 5 | What is met beside the task, and is not part of it, is reported and not fixed: a defect, a document that says what the code does not, a requirement that reads two ways. |
| 6 | Operator-facing words are those of [RFC 001](../../done/001-scope-people-vocabulary.md) §4 as amended. No new sentence reaches a screen through a package that is not about screens. |
| 7 | The package is finished when its acceptance checklist is met and its report is handed back. The architect reviews it then, not at the end of the release. |

## Read first

| Order | Document | Why |
|---|---|---|
| 1 | [RFC 013](../../accepted/013-build-release-update.md) | What a release is, the lock, the build, the update |
| 1a | [RFC 018](../../proposed/018-amendments-from-implementation.md) §1.9 | The input store and the source of its files. Proposed as an RFC; §1.9 is decided by the owner (D-25 to D-28) |
| 2 | Specification chapter 11 (`docs/src/specification/11-build-release-update.md`) and chapter 14 | The requirements as they stand after RFC 016 |
| 3 | `docs/src/contributors/building-and-testing.md`, `releasing.md` | How the build and the release are run today |
| 4 | `docs/src/design/build.md` | Why the build is as it is |
