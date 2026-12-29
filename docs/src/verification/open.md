# Open requirements

Every requirement that is due and is not verified, with what it waits for and who holds it. The
[traceability table](./traceability.md) says where each requirement is tested; this page says
which are not, in one place, so that nothing is open without being listed. It is kept by the
architect: a row leaves in the commit that closes it, and a row arrives in the commit that finds
it.

**State.** After the review of the project at 0.3.0 (2026-12-28). The trunk's `ci` workflow is
red since that day for a cause outside the repository (the row of ENK-BUILD-008 below). Nothing
has been published for operators, and no release key exists, so no installed device is affected
by any row.

A requirement that is due is in one of three states (the roadmap's rule 3 for every release):
verified by the method its table names; verified by another means, stated in the traceability
table; or open. This page lists the third kind, in two groups that must not be confused:

| Group | Meaning | Who holds it |
|---|---|---|
| **1. Not met by what is built** | The code or the image does not do what the requirement says. Open by the owner's authorization of the order of work (2026-12-28), which names the release that closes each | The architect orders the correction; the development team builds it |
| **2. Waiting for something outside the repository** | Built as far as the test vehicle allows; the rest needs a device, a person, or an answer. Deferred by the owner on the record | The owner |

## 1. Not met by what is built

Found by the review of 2026-12-28. Each is ordered into a release by `ROADMAP.md`. The
traceability table still shows a test or a note for most of these rows: the test exists and does
not catch the case. The work packages add the test that does.

### The boundary between the daemon's user and root (0.3.3)

| Requirement | What is not met | Corrected by |
|---|---|---|
| ENK-CFG-021; the purpose of ENK-CFG-019 and ENK-CFG-020 | The daemon runs as its own user and its permission list is exact, so the two are met in the letter. But that user owns whole platform files on which root-run services act, may create files in their directory (ENK-CFG-021: "and no other file"), and its one permission on the service object reaches every event of the platform's service bus | RFC 019; package `019 / root-side` |
| ENK-UPD-003, ENK-UPD-009 | The root side of an update verifies the signature again, but it takes the files from a place it does not control and has no check that the release is newer than the installed one; that check is the daemon's alone | RFC 019; package `019 / root-side` |
| ENK-CFG-026 | Nothing of the firewall is read back after a change | RFC 019; package `019 / root-side` |
| ENK-CFG-014 | Drift is compared with what the running release would write, so the first release that writes a section differently reports drift on every device | RFC 018 §2.4; package `019 / root-side` |

### The image and its first boot (0.3.3)

| Requirement | What is not met | Corrected by |
|---|---|---|
| ENK-TOPO-004 | A device image carries the platform's stock base configuration: the other Ethernet ports are a network. The configuration the tests ran on exists only in the test VM's preparation | RFC 020; package `020 / image-base-configuration` |
| ENK-HARD-001, ENK-HARD-005 | The same: the stock account, and the stock services with their stock settings beside Enkrnett's own | RFC 020; the same package |
| ENK-HARD-006 | The protection report states ENK-HARD-001 and ENK-HARD-003 as "not in place" always, because the daemon cannot observe them; its count for ENK-HARD-005 is coarser than the requirement | RFC 020; the same package |
| ENK-OWN-018 | Not verified: Erase on a device returns to the first boot of the image, which has never been run; the VM takes another branch | RFC 020; the same package |
| ENK-ISO-001, ENK-ISO-004 | Parts of the separation are decided by a firewall section Enkrnett does not write; the uplink's own subnet is not in the guest rule when it is a public range | RFC 020 (who owns the section); package `002 / separation` |
| ENK-NET-009 | The guest DNS instance may answer for the device's own name; inferred from the platform's script, not run | Package `002 / separation` |

### Changes and their check (0.3.2)

| Requirement | What is not met | Corrected by |
|---|---|---|
| ENK-CFG-007, ENK-API-021, ENK-API-022 | The health check runs before the radio has changed and asks only whether a network of each expected name exists. It does not ask whether a network that should be gone is gone. A replaced management Wi-Fi password can be confirmed with the old one | Package `011 / transactions` |
| ENK-CFG-013, and with it the principle ENK-SCOPE-004 | The effective mode is taken from the settings, not from what runs: after a change of mode that has not reached the radio, the status names the mode that was asked for | Package `011 / transactions` |
| ENK-OWE-009 | PMF is not read back | RFC 018 §1.6; RFC 019 |
| ENK-CFG-009 | Recovery after a restart is not repeatable: a second power cut during the restore, a failed save, or a restore that fails its own check leave a state the device does not report | Package `011 / transactions` |
| ENK-CFG-025 | The listener check reads the IPv4 table only | Package `011 / transactions` |

### Setup, sessions and responses (0.3.2)

| Requirement | What is not met | Corrected by |
|---|---|---|
| ENK-API-017 | A setup proposal is kept after the session that made it has ended | Package `018 / corrections`, its first item |
| ENK-OWN-008 | The login that makes a claim final is accepted while the setup Wi-Fi is still up; a failed save at that moment is not handled | RFC 018 §2.5; package `018 / corrections` |
| ENK-OWN-001 | A restart of the daemon alone opens a new setup window | RFC 018 §2.5; package `018 / corrections` |
| ENK-OWN-004 | A device that cannot read its label address announces a setup name ending in `0000` | RFC 018 §2.6; package `018 / corrections` |
| ENK-OWN-010 | The setup Wi-Fi's name is accepted as an owner password | Package `018 / corrections` |
| ENK-SEC-018 | The 30-second limit holds for each write, not for the response | Package `018 / corrections` |
| ENK-FOOT-008, ENK-OWN-012 | Password checks run in parallel, as many as there are workers, each with its own memory; the attempt limit is read before and written after the check; the password change and Erase check the password without the limit | Package `018 / corrections` |
| ENK-API-012, ENK-UPD-002 | A download that stalls has no end, and while it lasts every other action is refused | RFC 018 §2.1; package `018 / corrections` |
| ENK-API-027 | The status request reads the whole platform twice | Package `018 / corrections` |
| ENK-API-029 | An internal error is not logged with a reference | Package `018 / corrections` |
| ENK-RLS-006 | A device judges every entry of the release index before it looks for its own | RFC 018 §2.8; package `018 / corrections` |
| ENK-CFG-016 | A name may end in a full-width space or hold an invisible character | RFC 018 §2.3; package `018 / corrections` |

### Build and verification (0.3.1)

| Requirement | What is not met | Corrected by |
|---|---|---|
| The purpose of ENK-BUILD-010 | Two builds on one host are identical, as required. But the image carries two details of the host that builds it (the mode of the root directory; a backup file left by the patch step), and no job looks inside a built image | Package `013 / ci-and-build-gates` |
| ENK-BUILD-008 | The build reads the locked files from OpenWrt's download tree, whose package feed moved under the lock in 2026-12: the lock of 0.3.0 can no longer be fetched, and the `images` job of `ci` fails since 2026-12-28. The test VM's image is assembled from the feed of the day, so the VM tests run on packages that need not be the locked ones | RFC 018 §1.9 (the input store for the packages; the Image Builder and SDK stay read from OpenWrt, by hash; owner, 2026-12-29 and 2026-12-30). Package `013 / input-store`; for the test VM, package `005 / baseline-25-12-7` |
| ENK-BUILD-007 | Some inputs are named by tag, by date or by "latest", not by hash | Package `013 / ci-and-build-gates` |
| ENK-BUILD-012 | The offer of source is to name the revisions that built the image's packages. The lock records the revision of the 25.12.5 tag for all of them; at least 14 packages of each image were built from later revisions of the series (upstream watch, 2026-12-29) | RFC 018 §1.9: the record is made from the packages themselves. The written offer goes: the project is to hold the source of what it distributes, in the input store, and to say where (owner, 2026-12-29; ENK-BUILD-016, new). Package `013 / input-store`, before the store's first file is public |
| Chapter 14, rule 1 | The traceability gate counts any file that names an identifier, and passes requirements that are open | RFC 018 §3.1; package `013 / ci-and-build-gates` |
| — (maintenance) | The lock names OpenWrt 25.12.5; 25.12.6 and 25.12.7 fix components the image contains | Package `005 / baseline-25-12-7` |

### The operator's screens (0.3.4)

The review found two cases in which the screens leave the operator without what they need (a
reload of the page during setup; the management Wi-Fi renamed), and smaller ones. They are
requirements of RFC 017 only in part, and are settled by RFC 022 and its package.

## 2. Waiting for something outside the repository

Deferred by the owner; none of these holds a release for development back. *Record* says where
the deferral is written.

| Requirement | Waits for | Record | State of what could be built |
|---|---|---|---|
| ENK-MGMT-008 | Measurement M-1 with the owner's phone and tablet | `ROADMAP.md`, M0 step 6 | The address works; the fixed name is undecided |
| ENK-FOOT-006, ENK-FOOT-007, ENK-FOOT-008, ENK-FOOT-010 | The Tier 1 router (measurement M-3 part 2) | Release notes 0.3.0, *Open* | Measured on the VM within the budgets; emulation is not representative for the password check |
| ENK-INST-002, ENK-INST-003, ENK-INST-004 | The router; the usability test M-7 | Release notes 0.3.0, *Open* | The guides are written; every step that could not be observed is marked *to be confirmed* |
| ENK-OWE-019 | Measurement M-4 with real clients | The traceability table | The compatibility text names device generations from public sources |
| ENK-RF-005 | The authority's answer on operating the device with replaced firmware in Japan | Release notes 0.3.0, *Open* | No image is published; the guides and the release notes say so |
| ENK-TIER-002 (on the device), ENK-OWN-004 (the label) | The router | Release notes 0.3.0, *Open* | Three profiles written from OpenWrt's device data; none verified on hardware |
| ENK-ISO-001 to ENK-ISO-006, from real clients | The router (measurement M-8 part 2) | Release notes 0.3.0, *Open* | Verified on the VM with simulated stations |
| ENK-INST-001, the guides in Japanese | The English guides have passed M-7 once | Owner, 2026-11-27; `ROADMAP.md`, *Future plans* | The English guides exist |
| ENK-UI-011 | A native reader's review of both catalogues | `ROADMAP.md`, *Future plans*; chapter 11, release checklist item 4 | The catalogues agree with RFC 017 except where RFC 018 §1.11 lists |
| ENK-RLS-004, ENK-RLS-005 and ENK-RLS-007 in practice | The release key, made by the owner on the signing host; the project's site | Release notes 0.3.0, *Open* | Verified with test keys; nothing can be published that a device would accept |

## 3. Decided, not yet due

| Requirement | Due | Note |
|---|---|---|
| ENK-BASE-003, second half (the upgrade to the next baseline) | Before the first release | The roadmap's *Baseline upgrade* |
| ENK-BASE-002, ENK-BASE-006, ENK-BASE-007 | When something is published | To be read again under OpenWrt's support policy of 2026-12 (RFC 021) |
| ENK-FOOT-005, ENK-FOOT-009 | The constrained device | — |
| ENK-SCOPE-003, ENK-SCOPE-005 | 1.0.0 | — |
