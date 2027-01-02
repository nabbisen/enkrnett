# Roadmap

**State.** 0.3.0 is tagged (2026-11-27). A review of the whole project at that release
(2026-12-28) found it sound in its architecture and not yet fit to be installed on a router with
people at it. The order below puts the corrections first; the owner authorized it on 2026-12-28.
Nothing has been published for operators, and no release key exists.
**Trunk.** `vm` is green. `ci` is red since 2026-12-28 in its `images` job, for a cause outside the
repository: OpenWrt's package feed moved under the lock of 0.3.0
(`docs/src/contributors/upstream-watch.md`). The owner decided the repair on 2026-12-29 and
2026-12-30: the project's own input store for the packages, which also holds their source;
OpenWrt's Image Builder and SDK are read from OpenWrt by hash (RFC 018 §1.9). Package
`013 / input-store` builds it and comes before everything else.
**Updated.** 2026-12-30

An order of work, not a calendar. Nothing here carries a date, a duration or a time limit: each
item says what it comes after and when it is finished. Sizes (S, M, L) are relative; they say how
the work is split and ordered. Dates appear only for what has happened.

## Milestones

| Milestone | Version | Goal | Comes after | Ends when |
|---|---|---|---|---|
| **M0 Foundations** | — | Decisions, measurements, and the specification baseline | — | Met 2026-10-31. The measurements that need the owner's phones, the router or the legal answer are under [Waiting for something outside](#waiting-for-something-outside) |
| **M1 Skeleton** | 0.1.0 | Daemon and management UI run together. A device can be claimed and erased. | M0 | Tagged 2026-11-26 on the VM results; the device checks are carried to *M3 exit* |
| **M2 Guest Wi-Fi** | 0.2.0 | The operator configures the guest network. Separation and hardening are in place. The status says what is protected and what is not. | M1 | Tagged 2026-11-26 on the VM results; the device checks are carried to *M3 exit* |
| **M3 Installable** | 0.3.0 to 0.3.4 | A non-expert installs, sets up, updates, and erases a Tier 1 device with the guides. English now; Japanese as a future plan (owner, 2026-11-27). | M2 | *M3 exit* below. 0.3.0, tagged 2026-11-27, closed what could be built without the device; 0.3.1 to 0.3.4 correct it |
| **Baseline upgrade** | See the note | The proof ENK-BASE-003 asks for before the first release: Enkrnett on OpenWrt's next baseline, and an installed device upgraded to it with owner, key and settings kept | The next baseline's first release candidate; 0.3.4 unless the owner places it earlier | The VM chain passes on the new baseline; the upgrade across baselines is tested; the carried patch is dropped or justified again |
| **M4 Constrained device** | 0.4.0 | An 8 MB / 64 MB device meets the budgets. | *M3 exit*; the device | Measured on the device; the owner decides on promotion |
| **First release** | 1.0.0 | Release for operators | *M3 exit* and the baseline upgrade | Release checklist below |

**A note on two numbers.** The owner decided on 2026-12-28 that the baseline upgrade becomes
milestone M4 with release 0.4.0, and the constrained device M5 with 0.5.0. The numbers are
written in this file, in the specification and in two requirement tables; they change in all of
them together when RFC 021 is accepted. Until then the table above uses the numbers the
specification has.

No image for a device sold in Japan is published until the legal basis is documented (RFC 005,
ENK-RF-005).

## M3 from here: four releases, then the device

Each release has one theme, and each correction is placed in the release whose structure it will
live in. One package is in work at a time. The screens come last on purpose: their sentences
describe behaviour that the two releases before them still change.

| Release | Theme | Content | Comes after | Ends when |
|---|---|---|---|---|
| **0.3.1** | Maintenance | The repository says what is true: RFC 018, the roadmap, the [open-requirements register](docs/src/verification/open.md). Every build reads its packages from the project's own input store, and of OpenWrt's servers only the Image Builder and SDK archives the lock names. The baseline is OpenWrt 25.12.7. CI has its gates; the image build no longer depends on the build host. | — (the last step of `013 / ci-and-build-gates` needs RFC 018 accepted) | Both workflows green on the commit to be tagged; the update from 0.3.0 tested on the VM |
| **0.3.2** | Daemon | A change is checked against what the radio does, and recovery after a failure or a power cut is repeatable. Setup, responses and password checks hold under misuse. | 0.3.1; RFC 018 accepted | The VM suites with stations pass for a replaced password and for each change of mode; the power-cut test passes at every step |
| **0.3.3** | Boundary and image | The root side takes nothing on trust from the daemon's user (RFC 019). An image has a base configuration of its own; its first boot and its Erase are tested (RFC 020). Separation rests on nothing Enkrnett does not own. The protection report can tell. | 0.3.2; RFC 019 and RFC 020 accepted | The acceptance tests of RFC 019 and the fresh-image suite pass on the VM. **The first image fit to meet a router.** |
| **0.3.4** | Screens | The operator's screens say what happens, before and after (RFC 022). | 0.3.3; RFC 022 accepted | The browser tests cover both languages and every state RFC 022 lists. **The first release fit for the usability test.** |
| **M3 exit** | The device | Install from the vendor firmware; the device checks carried from M1 and M2; the usability test M-7 | The router and the legal basis. The device checks need 0.3.3; M-7 needs 0.3.4 | Chapter 5 §5.1 met on one Tier 1 device; M-7 passed |

### Work packages

Implementation goes to the development team as work packages. A package belongs to an accepted
RFC and lives in that RFC's handoff folder, `rfcs/handoffs/NNN-slug/`, with its implementation
handoff, its acceptance checklist and its report template. It is written `NNN / name`. A package
starts only when its RFC is accepted, names the commit it was written against, and is reviewed
when it is handed back.

| Order | Package | For | Content | Size | State |
|---|---|---|---|---|---|
| 1 | `013 / input-store` | 0.3.1 | The input store: the OpenWrt packages a build reads, held by the project and addressed by their hash; builds that read their packages from it and from nowhere else; the lock's true record of where its packages came from; the source of what the project passes on in the store, in place of a written offer | L | In work: step 1 is on the trunk. Steps 1, 2 and 2a are accepted (2026-12-30). The store's first release, `25.12.5-1`, is published (2026-12-30). Steps 2 to 5 are on the trunk and read (2026-12-31). Step 6, on the owner's decisions of 2027-01-01, is on the trunk and accepted as built (2027-01-02): CI keeps the build archives by their hash, and keeps of a build its record and no image; the trunk is green. Next: step 6a, a scheduled run that looks after CI's copies; then the package closes |
| 2 | `013 / ci-and-build-gates` | 0.3.1 | Dependency audits, pinned inputs and run-time limits in CI; a build that gives the same image on any host, and a check that looks inside the image; the traceability gate with three states; third-party notices | M | Written; held until package 1 is accepted |
| 3 | `005 / baseline-25-12-7` | 0.3.1 | The lock moved to OpenWrt 25.12.7 and its store published with it; the relock verifies OpenWrt's signatures; the test VM built from the lock; the carried patch refreshed; the VM chain and the platform-dependent measurement rows run again | M | Written; held until packages 1 and 2 are accepted |
| 4 | `018 / corrections` | 0.3.2 | The corrections of RFC 018 in the daemon and the model, the setup session first | L | To be written when RFC 018 is accepted |
| 5 | `011 / transactions` | 0.3.2 | Recovery; the health check as ENK-CFG-007 states it | L | To be written when RFC 018 is accepted |
| 6 | `019 / root-side` | 0.3.3 | As RFC 019 decides | L | After RFC 019 |
| 7 | `020 / image-base-configuration` | 0.3.3 | As RFC 020 decides | L | After RFC 020 |
| 8 | `002 / separation` | 0.3.3 | The firewall rules written out; the isolation suite on the image's own configuration | S | After packages 6 and 7 |
| 9 | `022 / ui-corrections` | 0.3.4 | As RFC 022 decides | L | After RFC 022 |

After the last package of a release: the changelog, the release page, the stored-data fixture and
the update from the previous release on the VM (architect); then the tag, on the owner's
authorization.

## RFCs to come

Written in this order. Each is handed to the owner when the one before it is accepted or
returned.

| RFC | Title | Carries | Must be accepted before | State |
|---|---|---|---|---|
| 018 | Amendments from implementation, 0.1.0 to 0.3.0 | Every recorded deviation, accepted or reverted; the requirements the review found missing or wrong; the size budgets; chapter 14 as it is | The last step of package 1; packages 3 and 4 | Proposed 2026-12-28 |
| 019 | The boundary between the daemon's user and root | What the daemon's user may touch, and the one interface for every act that needs root | Package 5 | To be written |
| 020 | The image's base configuration and first boot | What an image contains at first boot, requirement by requirement; the fresh-image suite; the witness behind the protection report. Written together with 019 | Package 6 | To be written |
| 021 | Baseline policy and release rules | ENK-BASE-002, 003, 006 and 007 read again under OpenWrt's support policy of 2026-12; the release cycle below as requirements; what the version numbers mean; the two numbers of the note above | The baseline upgrade; anything is published | To be written |
| 022 | Operator UI corrections | New and changed sentences in both languages and the behaviour behind them | Package 8 | To be written |
| 023 | Port to the next baseline | What changed underneath; the upgrade across baselines | Its package | When the next baseline's first release candidate exists |

Also planned, later: automatic updates (option C of D-11); a site controller for several access
points.

## Waiting for something outside

The project does not control these. Each is a trigger, not an assumption.

| Trigger | Who | What follows |
|---|---|---|
| OpenWrt publishes the first release candidate of its next major release | Architect, then the development team | RFC 023 and its package; the baseline upgrade. It starts after 0.3.4, or at once if the owner places it so |
| A 25.12 point release, or an advisory, that touches a component in the image | Architect, then the development team | A patch release, by the rule below |
| The Tier 1 router is in hand, and the legal basis for switching its radios on in Japan is documented (ENK-RF-005) | Owner; then everyone | *M3 exit*. The checks that need no setup (boot, light, radios, footprint) can start on any release; setup, separation and M-7 wait for 0.3.3 and 0.3.4. What they find is a patch release |
| Measurement M-1 with the owner's phone and tablet; measurement M-4a against the workstation's Wi-Fi card | Owner, when convenient | ENK-MGMT-008 decided; the first OWE observations with real clients |
| The English guides have passed M-7 once | Architect, the development team | The guides in Japanese (*Future plans*) |

What is read upstream, on which occasions, and what each reading found:
[the upstream watch](docs/src/contributors/upstream-watch.md).

## Future plans

Work the owner has decided on but not scheduled. Each row names its trigger and what accepts it,
so that it is controlled rather than forgotten.

| Plan | Decided | Trigger | Accepted when | Where it is tracked |
|---|---|---|---|---|
| The operator guides in Japanese (ENK-INST-001 names every UI language; ENK-UI-011 asks for a native reader's review) | Owner, 2026-11-27: "The guide in English is only required now. One in Japanese should be recorded and controlled as a future plan." | The English guides have been through the usability test (M-7) once, so that the translation follows text non-experts have read | The Japanese guides exist for every English one, with the display forms of chapter 1 §4 and the word check, reviewed by a native reader (ENK-UI-011); the deviation on ENK-INST-001 closed by the amendment RFC | This table; `docs/src/guides/index.md` *Other languages*; the 0.3.0 release notes *Open*; the next amendment RFC |
| The release key and the project site (RFC 008; RFC 013 open question 2) | Owner, standing | The owner's act on the signing host; the host chosen | A published, signed index a device accepts | `docs/src/contributors/releasing.md` §6; `openwrt/release-keys/README.md` |
| The Tier 1 device checks (M1 stage 6, M-3 part 2, M-4, M-7, M-8 part 2) and the legal basis for Japan (ENK-RF-005) | Owner, standing | The router in hand and the authority's answer | Chapter 5 §5.1 criteria met; the profile's `verified.on_hardware` true; the owner's promotion | `docs/src/measurements/index.md`; the release notes *Open* |

## Release cycle

A release is started by an event and placed in the order of work.

| Kind | Trigger | May contain | Place in the order |
|---|---|---|---|
| **Patch** `x.y.Z` | An OpenWrt point release that fixes a security flaw in a component the image contains; an advisory that is reachable in Enkrnett's own code; a defect that makes a requirement fail | The fix; a newer point release of the same baseline. No change of the API's shapes, no stored format the previous release could not read, no new screen | Next: it starts when the package in work is handed back, and no other package starts before it is tagged |
| **Minor** `x.Y.0` | A milestone of this roadmap | What its RFCs say; may move the baseline | As this roadmap orders it |
| **Baseline** | OpenWrt publishes the first release candidate of a new major release | The port and the upgrade across baselines | The port is written up as an RFC at the candidate. Once anything is published it goes ahead of every other minor; before that, the owner places it |
| **Watch** | Every planning or review of a release; every OpenWrt announcement the owner or the architect meets | No release: an entry on the upstream-watch page | Before a package is written and before a tag is proposed |

Before 1.0.0 the second number is the milestone and the third counts the releases inside it:
0.3.1 to 0.3.4 are M3's releases and carry what their RFCs say. The limits of the *Patch* row
bind from 1.0.0, when there are operators to protect. Releases before 1.0.0 are for development
and testing, not for operators. RFC 021 will state this as requirements.

For every release:

| # | Rule |
|---|---|
| 1 | Semantic versioning; tags carry no "v" prefix; one OpenWrt baseline per release. |
| 2 | Both workflows, `ci` and `vm`, are green on the commit that is tagged; the release page records the runs. |
| 3 | Every requirement that is due is in one of three states: verified by the method the table names; verified by another means, which is stated; open and deferred by the owner, with the record of that decision. The [register](docs/src/verification/open.md) lists the third kind. |
| 4 | The release page has *Open* and *Deviations*. A deviation is closed by the next amendment RFC and is not carried twice. |
| 5 | An installed device of the previous release reaches this one with owner, key and settings kept, tested on the VM (ENK-BASE-006). |
| 6 | An RFC moves to `rfcs/done/` in the release commit in which no requirement it owns, and that is due, is failing or unbuilt (`rfcs/README.md`). |
| 7 | Security review. The threat model is updated when data flows, integrations, or authorization changed. Documentation is checked against the accepted RFCs. `CHANGELOG.md` is updated. |
| 8 | Before anything is signed: the images rebuilt on a second host give the same `SHA256SUMS` as CI's. |
| 9 | The upstream watch has an entry made for this release; a trigger it found is in the release, or is named on its page as the next patch. |

## Release checklist for 1.0.0

| # | Item |
|---|---|
| 1 | Every requirement allocated to the first release is verified by the method its RFC names. |
| 2 | At least one Tier 1 device meets RFC 005 §2. |
| 3 | The threat model is current. |
| 4 | Install, setup, update, and reset guides exist in English and Japanese, and non-experts completed them. |
| 5 | Every published file can be rebuilt from the repository and its pinned inputs. |
| 6 | The legal basis for each market in which images are published is documented. |

## History

What was done, as it was recorded.

### M0 in detail

| Step | Content | Who | State |
|---|---|---|---|
| 1 | Gap analysis of the drafts | Architect | Done |
| 2 | Round 1 decisions | Owner | Done |
| 3 | RFC 001 to 006 proposed | Architect | Done |
| 4 | RFC 001 to 006 accepted | Owner | Done |
| 5 | Measurements M-6, M-5, M-2 | Development team | Done (reports under `docs/src/measurements/`) |
| 6 | Measurement M-1, with the Pixel phone and the iPad: the seven network rows by hand; the page rows move to the M1 browser harness | Kit prepared by the architect; owner observes | **Owner, now** |
| 7 | RFC 007 Threat model accepted | Owner | Done |
| 8 | Inquiry on radio regulation | Owner | The owner will start it. It may take time. |
| 9 | Candidate routers obtained (one `standard`, one `constrained`, RFC 005 §7); a lawful basis for switching their radios on | Owner | **Owner buys the routers now; the radios wait for the legal answer** |
| 10a | M-3 part 1 (image fits) and M-8 part 1 (separation) on VMs | Architect | Done 2026-10-29 |
| 10c | M-4a: OWE with the Pixel and the iPad against the workstation's Wi-Fi card | Architect prepared the kit; owner runs it | **Owner, when convenient** (the kit is with the owner) |
| 10b | Measurements M-4, M-8, M-7 and the rest of M-3 | Holder of the hardware; owner | Blocked by the legal answer |
| 11 | Round 2 decisions | Owner | Done (D-08/D-10/D-12 by RFC 010–012; D-11/D-13/D-14/D-15 accepted 2026-10-29) |
| 12 | RFC 013 (build, release, update) and 014 (platform findings) | Architect; owner | Accepted 2026-10-31 |
| 12a | RFC 015 Management API | Architect; owner | Accepted 2026-10-31 |
| 12c | Review of RFC 001–015 against the owner's philosophy; RFC 016 (amendments) | Architect; owner | Done; 016 accepted 2026-10-31 |
| 12b | RFC 017 Operator UI | Architect; owner | Accepted 2026-10-31 |
| 13 | Consolidated specification in `docs/src/specification/` (13 chapters, 241 requirements, threat model, index) | Architect | Done 2026-10-31 |
| 14 | Repository layout (RFC 013 §5) | Architect | Done 2026-10-31 (first structural commit of M1) |

### M1 in detail (owner's instruction 2026-10-31: implement the first stage carefully, with tests, documentation, examples)

| Stage | Content | State |
|---|---|---|
| 1 | Workspace; `enkrnett-model`; `enkrnett-ubus` codec; `enkrnettd` with every API resource against a mock platform; contract tests; internal design; CI | Done 2026-10-31 |
| 2 | `ui/` (chapter 10) in both languages with the word check; the browser harness in GitHub Actions against `enkrnettd --mock` | Done 2026-11-25 |
| 3 | MIPS build with the OpenWrt SDK; squashfs size check against ENK-FOOT-001 to 003 in CI; the OpenWrt package skeleton; first device profile | Done 2026-11-25 |
| 4 | The OpenWrt platform: UCI and ubus, setup and management networks, the claim end to end on the x86-64 VM (M2 brings the full transaction engine) | Done 2026-11-26 |
| 5 | The package on the VM through `procd`; the erase marker through a real boot; the tests derived from RFC 003 and 004 against the real platform; requirement-to-test traceability (`tests/traceability.py`) | Done 2026-11-26 |
| 6 | On the Tier 1 device: image build with the Image Builder, boot, claim, LED, erase by `firstboot`; the 0.1.0 release | 0.1.0 tagged 2026-11-26 on the owner's authorization at the stage 5 commit; the device checks wait for hardware and carry into M3 |

### M2 in detail

| Stage | Content | State |
|---|---|---|
| 1 | The transaction of chapter 6 §4 in the daemon: marker on flash, apply on its own thread, health check, disconnection and confirmation by the next request, undo on failure, on the deadline, and at start-up; the UI polls the change; tests against the mock and the VM | Done 2026-11-26 |
| 2 | Separation and hardening on the platform (chapter 2): bridge-port isolation set and read back, one DNS/DHCP instance per network checked, the listener read-back, IPv6 dropped on the Wi-Fi networks, the firewall rules of ENK-ISO-001 to 006; hwsim stations in network namespaces on the VM (M-8 rows) | Done 2026-11-26 |
| 3 | Effective state and drift (ENK-CFG-013, 014): the 2 s status cache, the drift check every 10 minutes with *restore*; the device adopted at start-up without overwriting; the guest notice page (ENK-GUEST-001, done in M1 stage 2); renumbering on an uplink collision (ENK-TOPO-003, 006) | Done 2026-11-26 |
| 4 | VM integration for chapters 2, 6, 7 in CI; the 0.2.0 wrap: changelog, verification record, release notes | Done 2026-11-26 (`.github/workflows/vm.yml`; `docs/src/releases/0.2.0.md`). 0.2.0 tagged 2026-11-26 on the owner's authorization; the device checks carry into M3 |

### M3 in detail, up to 0.3.0

The exit condition needs the Tier 1 device (the guides' usability test, M-7; the install from the
vendor firmware) and the legal basis (ENK-RF-005); what does not is built first.

| Stage | Content | State |
|---|---|---|
| 1 | The release index and the keys (chapter 11 §1–2): signify-format Ed25519 verification in the daemon, the index format with its sequence, the current and the designated next key in the image (ENK-RLS-005), the check through the platform's downloader over HTTPS, daily and on request, the switch of ENK-UPD-008, the highest accepted sequence on flash (ENK-UPD-009); the release tool (`crates/enkrnett-release`); a signed index served to the VM over HTTPS | Done 2026-11-26 (`docs/src/design/release.md`; `tests/vm/update-check.sh`) |
| 2 | Installing (chapter 11 §3, ENK-UPD-002 to 007): download to RAM, the checks of ENK-UPD-003 one by one, `sysupgrade` keeping the owner, the key, the settings and the identifier (ENK-UPD-004), the marker and the first boot's verification, health check and report (ENK-UPD-005), the screens of RFC 017 §5.6; on the VM: an image updated to the next through the daemon with settings kept, and a deliberately broken successor | Done 2026-11-26 (`docs/src/design/daemon.md` §6c, `platform.md` §11; `tests/vm/update-install.sh`) |
| 3 | Reproducible build and the release steps (chapter 11 §4, ENK-BUILD-007 to 012): the package set with versions and hashes in the lock and used by the image build, the double build compared in CI, the image comparison stated, images named per ENK-RLS-002, hashes, the signed index and the image signatures, the `from-image` witness in every image (`docs/src/design/platform.md` §11), the source offer; the stored-data test with the documents of 0.1.0 and 0.2.0 (ENK-BASE-005) | Done 2026-11-27 (`docs/src/design/build.md` §7, `docs/src/contributors/releasing.md`; `openwrt/lock/packages/`, `openwrt/build-image.sh`, `openwrt/release-assemble.sh`; the release key and the project site remain the owner's acts) |
| 4 | The guides in English (ENK-INST-001 to 005: install per Tier 1 device, set up, update, erase, recover; the expert install), the usability test plan for M-7, the 0.3.0 wrap. What needs the device or the legal basis is stated as open. **Owner's decision 2026-11-27:** the guides are required in English only now; the Japanese guides are a controlled future plan (table below) | Done 2026-11-27 (`docs/src/guides/`, `rfcs/handoffs/006-feasibility-measurements/m-7-usability-test-plan.md`, `docs/src/releases/0.3.0.md`); 0.3.0 tagged 2026-11-27 on the owner's authorization at `59b47cc` |

#### M3 exit, honestly

Implemented and verified on the test vehicle: update and upgrade mechanics (stages 1 to 3), the
guides in English. Not met, because they need the Tier 1 router and the legal basis: the
usability test (M-7), the install from the vendor firmware, the device checks carried from M1.
0.3.0, tagged 2026-11-27, is the development release that closes the implementable part; the
release notes list the rest as open.
