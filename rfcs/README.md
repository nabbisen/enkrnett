# Enkrnett RFCs

Decisions and their design. The lifecycle follows
[RFC 000](./done/000-rfc-lifecycle-policy.md), 5-folder variant.

## Folders

| Folder | State | Meaning |
|---|---|---|
| `draft/` | Draft | Being written. |
| `proposed/` | Proposed | Open for review. Do not implement. |
| `accepted/` | Accepted | Review complete. Implementation may start. |
| `done/` | Implemented | Shipped. Kept as the record. |
| `archive/` | Withdrawn or superseded | Kept as the record. |
| `handoffs/NNN-slug/` | — | How to carry out an RFC: implementation, test, and other tasks such as release preparation. Its state follows the RFC. |

The folder is the state. Moving a file changes its state. The `Status` field in the file and this
index change in the same commit. A folder is created when its first file arrives.

## Proposed

| ID | Title | Proposed | Asks |
|---|---|---|---|
| 018 | [Amendments from implementation, 0.1.0 to 0.3.0](./proposed/018-amendments-from-implementation.md) | 2026-12-28 | The owner's acceptance. Settles every deviation recorded by releases 0.1.0 to 0.3.0 and the requirement changes from the review at 0.3.0 |

## Accepted

| ID | Title | Accepted | Handoff |
|---|---|---|---|
| 002 | [Network topology and separation](./accepted/002-network-topology-and-separation.md) | 2026-09-29 | — |
| 003 | [Management channel and UI delivery](./accepted/003-management-channel-and-ui-delivery.md) | 2026-09-29 | — |
| 004 | [Ownership, credentials, and authorization](./accepted/004-ownership-credentials-authorization.md) | 2026-09-29 | — |
| 005 | [Devices, OpenWrt baseline, and installation](./accepted/005-devices-baseline-installation.md) | 2026-09-29 |[Handoff](./handoffs/005-devices-baseline-installation/README.md) |
| 006 | [Feasibility measurements](./accepted/006-feasibility-measurements.md) | 2026-09-29 | [Handoff](./handoffs/006-feasibility-measurements/README.md) |
| 007 | [Threat model](./accepted/007-threat-model.md) | 2026-09-30 | — |
| 010 | [Footprint budgets](./accepted/010-footprint-budgets.md) | 2026-10-29 | — |
| 011 | [Configuration model and transactions](./accepted/011-configuration-model-and-transactions.md) | 2026-10-29 | — |
| 012 | [Guest network modes and protection status](./accepted/012-owe-modes-and-status.md) | 2026-10-29 | — |
| 013 | [Build, release, update, and upgrade](./accepted/013-build-release-update.md) | 2026-10-31 |[Handoff](./handoffs/013-build-release-update/README.md) |
| 014 | [Platform findings that Enkrnett must handle itself](./accepted/014-platform-findings-carried.md) | 2026-10-31 | — |
| 015 | [Management API](./accepted/015-management-api.md) | 2026-10-31 | — |
| 017 | [Operator UI](./accepted/017-operator-ui.md) | 2026-10-31 | — |

## Implemented

An RFC moves here in the release commit in which no requirement it owns, and that is due, is
failing or unbuilt (owner's decision D-18, 2026-12-28). A requirement that waits for something
outside the repository, such as a device or a legal answer, does not hold an RFC back once the
owner has deferred it on the record; the Status line then names it. Which RFC owns a requirement
is the `RFC` column of the requirement tables. An RFC that is already here and is later found to
have a failing requirement stays here; the next amendment RFC carries the correction.

| ID | Title | Shipped in |
|---|---|---|
| 000 | [RFC lifecycle policy](./done/000-rfc-lifecycle-policy.md) | Adopted at project start |
| 001 | [Scope, people, and vocabulary](./done/001-scope-people-vocabulary.md) | 0.1.0 (accepted 2026-09-29; moved 2026-12-28) |
| 008 | [Where OpenBSD fits](./done/008-openbsd-position.md) | main, 2026-10-31 (decision recorded; applied in RFC 013 §6) |
| 009 | [Vocabulary amendment: Erase, Restart, and operator-facing words](./done/009-vocabulary-amendment-operator-words.md) | 0.1.0 (accepted 2026-10-29; moved 2026-12-28) |
| 016 | [Amendments from the review of RFC 001 to 015](./done/016-amendments-review-001-015.md) | main, 2026-10-31 (pointer notes and consolidated specification) |

## Archive

None.

## Planned

Not yet written. A number is assigned when the file is created.

| Subject | Depends on | State |
|---|---|---|
| 019 The boundary between the daemon's user and root | RFC 018 | Next to be written |
| 020 The image's base configuration and first boot | Written together with 019 | Next to be written |
| 021 Baseline policy and release rules | — | After 019 and 020 |
| 022 Operator UI corrections | RFC 019 and 020 accepted | After 021 |
| 023 Port to the next baseline | The first release candidate of OpenWrt's next major release | At that event |
| Automatic updates (option C of D-11) | RFC 013; a failure analysis for unattended devices | Later |
| Site controller for several access points | A later milestone | Later |
