# Work package 013 / ci-and-build-gates — implementation handoff

**RFC.** [`013-build-release-update`](../../../accepted/013-build-release-update.md)
**For release.** 0.3.1. It is the first package, so that everything after it is built under its
gates.
**Comes after.** `013 / input-store`. That package changes `openwrt/lib.sh`, the three build
scripts and the cache steps of the workflows.
**Written against.** Commit `cd1089f` (the tag 0.3.0 is `59b47cc`; no code or test has changed
since). Line numbers below are of that commit; in the files named above they will have moved.
Revised 2026-12-29: rows 3 and 4 of step 5 went to `013 / input-store`, step 3.
**Size.** M, in ten steps. Steps 1 to 9 need nothing but this package. Step 10 waits for the
acceptance of RFC 018.
**Report.** [report-template.md](./report-template.md). **Accepted when.**
[acceptance-qa-checklist.md](./acceptance-qa-checklist.md).

## 1. Why

A review of the project at 0.3.0 looked at what a release would be signed from. It found three
things.

| # | Found | Consequence |
|---|---|---|
| 1 | Nothing in CI reads the advisory databases, and several inputs of CI move by themselves (actions named by tag, the runner by "latest", tools by whatever the day brings) | A release could be tagged with a reachable advisory; the trunk can turn red, or change what it builds, with no change in the repository |
| 2 | The image carries two details of the machine that builds it, and no job looks inside a built image | The squashfs root directory has mode 0700 in both device images; every image ships a stray file `/usr/share/ucode/wifi/ap.uc.orig`. Both were invisible for three releases |
| 3 | The release gate counts mentions of an identifier, and four checks cannot fail | "Every requirement is verified" passed while requirements were open, and one was not met |

Nothing here changes what the daemon does. **Until step 10 the daemon's bytes must not change:**
the `mips` job's figure for the daemon stays 300 KiB and its hash stays the same from step to
step. If a step changes it, stop and report.

## 2. The steps

Each step is one or more commits and leaves both workflows green.

### Step 1 — Three test modules to their files

The project keeps tests in `src/<module>/tests.rs`. Three modules are inline.

| Inline module | Moves to |
|---|---|
| `crates/enkrnettd/src/config.rs:94` | `crates/enkrnettd/src/config/tests.rs` |
| `crates/enkrnettd/src/api.rs:261` | `crates/enkrnettd/src/api/tests.rs` |
| `crates/enkrnettd/src/http/response.rs:158` | `crates/enkrnettd/src/http/response/tests.rs` |

No test changes. The number of tests reported by `cargo test` is the same before and after.

### Step 2 — Inputs of CI that stand still

| Input | Today | Becomes |
|---|---|---|
| Actions (`ci.yml`, `vm.yml`) | Named by tag (`@v4`, `@v2`, `@stable`) | Named by full commit hash, with the tag in a comment on the same line |
| Runner | `ubuntu-latest` | A named image (`ubuntu-24.04`) |
| Host Rust toolchain | `stable`, whatever it is that day | One version, named in one place in the repository; CI installs exactly that. It is raised on purpose, in a commit of its own |
| `rust-version` in `Cargo.toml` | `1.85`, which is not true: the code uses `let` chains (`app.rs:990`, `main.rs:143`, `platform/openwrt.rs:330`) | The lowest version that CI tests. A step of the `rust` job builds the workspace with exactly that version (`cargo check --workspace --all-targets --locked`) |
| mdBook | `mdbook-version: latest` | One version |
| Every `cargo` call in the workflows, in `openwrt/*.sh` and in `tests/vm/*.sh` | Without `--locked` | With `--locked` |
| Job run time | A limit on `vm` only | A limit on every job, about twice its usual run |
| `ci` | On push and pull request | Also weekly, like `vm`: a moved input is then found on a day without a push |

What cannot be made to stand still is listed in the report: the packages that `apt-get` installs
on the runner are the known case.

### Step 3 — The audit job

A job `audit` in `ci.yml`:

| Check | Command | Fails on |
|---|---|---|
| Rust advisories | `cargo audit` on `Cargo.lock`, the tool installed at one named version | Any advisory not on the ignore list |
| npm advisories | `npm audit --package-lock-only` in `ui/` and in `tests/browser/` | Any advisory |

`cargo audit` fails today: three advisories on `serde_json` 1.0.154 (RUSTSEC-2026-0649, -0650,
-0659), and `serde`, `serde_core`, `serde_derive` 1.0.229 are yanked. The affected code is not
reachable in the daemon (the `raw_value` feature is off; no request is parsed into
`serde_json::Value`). So that the job can land now and the versions move in step 10, the three
identifiers go on an ignore list in the repository, each with one line of reason and the words
"removed in step 10 of 013 / ci-and-build-gates". The list accepts nothing else.

A new advisory turns the trunk red with no change in the repository. That is intended: it is the
event the release cycle answers with a patch release. What was found is read and recorded on
`docs/src/contributors/upstream-watch.md` by the architect; tell them.

### Step 4 — Shell scripts checked

A job, or a step of an existing one, that runs `shellcheck` at one named version over
`openwrt/*.sh`, `tests/vm/*.sh` and the scripts of `openwrt/package/enkrnett/files/`. Every
finding is fixed or is excluded in one configuration file with a reason on the same line. A
finding that shows a defect in behaviour is reported, not only silenced.

### Step 5 — A build that does not depend on its host

Two more causes of this kind, an archive picked from the cache by the first matching name and
unpacked trees restored from the Actions cache unchecked, are removed by `013 / input-store`,
step 3. If either is still there when this step starts, stop and report.

| # | Today | Becomes |
|---|---|---|
| 1 | `openwrt/build-image.sh:95`: the overlay is collected in a directory from `mktemp -d` (mode 0700) and copied onto the image's root with its modes | The build scripts set `umask 022` at their top. The overlay's root is 0755. Every directory and file placed in the overlay has a mode the script sets, not one it inherited |
| 2 | `openwrt/build-image.sh:113`: `patch -s`. The second hunk of the carried patch applies at an offset, and GNU patch leaves `ap.uc.orig` in the overlay | The patch is refreshed against the file of the locked package so that it applies exactly. It is applied with no fuzz and no backup file, and the build stops when `patch` reports an offset or a fuzz. The build also stops when the overlay holds a file ending in `.orig` or `.rej` |

The refreshed patch keeps its header; the header's "Applies to" line names the point release it
was refreshed against. The header's removal condition is re-read in package
`005 / baseline-25-12-7`, not here.

After this step the device images differ from those of 0.3.0 in exactly two ways: the mode of
the root directory, and the absent `ap.uc.orig`. The report states the comparison.

### Step 6 — A check that looks inside a built image

A script (suggested: `openwrt/inspect-image.sh`) that the `images` job runs on every image it
builds, and that fails the job. It reads the squashfs that is inside the image file, not a
directory the build left behind.

| # | Checks | Fails when |
|---|---|---|
| 1 | The root directory | Its mode is not 0755 or its owner is not 0:0 |
| 2 | Owners | Any entry is not owned by 0:0 |
| 3 | Stray files | Any path ends in `.orig`, `.rej`, `~`, or is not accounted for by rows 4 and 5 |
| 4 | The manifest against the lock | A package in the image's manifest is not in `openwrt/lock/packages/<profile>.json` with the same version, or the reverse |
| 5 | Enkrnett's own files | The files the package installs and the overlay adds are not exactly the expected list, or one has another mode than the package's `Makefile` gives it. `/usr/share/enkrnett/from-image` is missing |
| 6 | The daemon | `/usr/sbin/enkrnettd` in the image is not byte for byte the daemon the `mips` job built |

Row 3 asks for a list of every path in the image that no package and no overlay file explains.
If the platform creates paths at build time that are neither, the list of those is short, is
written in the script with a reason each, and is in the report.

Show the check failing once for rows 1 and 3, by building one image from the commit before
step 5.

### Step 7 — The release tools refuse what would destroy or mislead

| # | Today | Becomes |
|---|---|---|
| 1 | `crates/enkrnett-release/src/main.rs:127, 240`: `sign` and `index --out` delete whatever is at the output path before they write. With the key's path given as the output by mistake, the key is gone. `keygen` already refuses to overwrite | An output path that is also an input of the same call is refused, compared as resolved paths. The output is written beside its destination and renamed into place; nothing is deleted first |
| 2 | `openwrt/release-assemble.sh:60–67, 90`: the release directory is assembled even when a profile was not built twice or the two builds differed, and the package is taken from the output folder by a file-name pattern | It stops unless every profile's build record says the two builds were identical; an option to assemble all the same exists for development and writes "not compared" or "differs" into the build report's first line. The package placed in the release is the one whose hash the images' build records name |

Tests for row 1 go to `crates/enkrnett-release/src/**/tests.rs` or `crates/enkrnett-release/tests/`.

### Step 8 — A release gate that can fail

**8a. Three states.** `tests/traceability.py` passes today when any source file names an
identifier (`TEST_GLOBS` includes `crates/*/src/**/*.rs` and `openwrt/*.sh`) or when a note
exists, including a note that begins "open:". It becomes:

| State of a requirement | The script decides it from |
|---|---|
| **Verified by the method its table names** | The method is a test, and at least one *test* names the identifier; or the method is an inspection, a measurement, a CI check, a review or a checklist item, and a declared note of that kind says where |
| **Verified by another means** | A declared note that says by what, and why it stands in for the named method |
| **Open** | A declared entry with what it waits for (a release that will close it, or something outside the repository) and the record of the owner's decision |
| Anything else | The gate fails |

| Rule | |
|---|---|
| What a test is | A file under `**/tests.rs`, `**/tests/`, `crates/*/tests/`, `tests/vm/`, `tests/browser/tests/`, `ui/src/**/*.test.ts`, and a check that CI runs and that fails the job (`ui/scripts/wordcheck.mjs`, the budget check). A source file that prints an identifier is not a test |
| Where the product names an identifier | Shown in a column of its own, "Implemented in". It decides nothing |
| Declarations | Data, in one place, with a kind per entry (`inspection`, `measurement`, `ci`, `review`, `checklist`, `other`, `open`). Not prose that begins with a word |
| `--release R` | Fails when a requirement due at or before `R` is in no state; fails when an open entry names a release at or before `R` as the one that closes it |
| The register | `docs/src/verification/open.md` and the open entries name the same identifiers; the script fails when they differ, and says which |
| The table | `docs/src/verification/traceability.md` gains a State column and loses "open:" notes |
| A report per RFC | A second output: for every RFC (the `RFC` column of the requirement tables, first number), how many of its due requirements are in each state, and the open ones by identifier. The rule by which an RFC moves to `rfcs/done/` reads this report (`rfcs/README.md`) |

The first declarations of *open* are the rows of `docs/src/verification/open.md` as it stands:
group 1 with the release the roadmap gives each, group 2 with what it waits for. Rows whose
state the script cannot decide from what exists are listed in the report and decided by the
architect; do not decide them by adding a note.

`ci.yml:27–28` then runs the gate for the release in work.

**8b. Four checks that cannot fail.**

| Check | Today | Becomes |
|---|---|---|
| `tests/vm/contract.sh:40` (ENK-CFG-019) | Prints the daemon's uid; compares nothing | Fails unless the daemon's process runs as the user `enkrnett` and not as uid 0 |
| `tests/vm/isolation.sh:117–118` (ENK-HARD-008, ENK-NET-010) | `\|\| echo 0`, `\|\| echo none`: passes when the file it reads is missing | Fails when the file is missing; reads the file of the radio in use, not a fixed name |
| `tests/vm/update-install.sh:162` | "The owner's password still logs in" is true for any non-empty answer | Logs in after the update and checks the answer is a session |
| `tests/browser`: "nothing loads from outside" (ENK-MGMT-002) | The listener is attached after the page has loaded | Attached before navigation; the test is shown to fail with a deliberate outside request |

### Step 9 — Third-party notices

The daemon links about thirty crates under MIT, Apache-2.0 and BSD-3-Clause; the UI bundles
`svelte` and `uqr` (MIT). Their notices must travel with the binaries.

| # | What |
|---|---|
| 1 | A file of third-party notices, generated from the locks: for the daemon, the crates that are linked into `enkrnettd` for the device target; for the UI, the packages that end up in the bundle. Per component: name, version, licence, copyright lines; each licence text once |
| 2 | The generation is deterministic (sorted, no time, no path of the host) and runs without the network once the dependencies are fetched. The generated file is committed; a CI step generates it again and fails on a difference, so that a change of a lock shows in review |
| 3 | The package installs it under `/usr/share/enkrnett/`. It counts against "everything else" (ENK-FOOT-003): report the figure before and after |
| 4 | The release directory carries it (`openwrt/release-assemble.sh`), and the image inspection of step 6 expects it |
| 5 | `NOTICE` at the root of the repository, as Apache-2.0 §4(d) uses it: the project's name, its copyright line, and where the third-party notices are |

The copyright line of `NOTICE` is the owner's to give. Ask the architect before this step is
closed.

### Step 10 — After RFC 018 is accepted

Do not start before [RFC 018](../../../proposed/018-amendments-from-implementation.md) is in
`rfcs/accepted/`. If the rest of the package is finished first, hand it back with step 10 open.

| # | What |
|---|---|
| 1 | `openwrt/lock/inputs.json`, `budgets_kib`: the three shares as RFC 018 §3.4 gives them, and a check of their sum (ENK-FOOT-018) in the place where the three are checked |
| 2 | `serde_json` and `serde` moved to versions without an advisory and not yanked; `Cargo.lock` reviewed line by line |
| 3 | The ignore list of step 3 emptied; yanked crates fail the audit from here on |
| 4 | The daemon's figure reported, before and after |

## 3. What this package does not do

| Not here | Where |
|---|---|
| The input store; where a build's files come from | Package `013 / input-store`, before this one |
| OpenWrt 25.12.7 | Package `005 / baseline-25-12-7`, next |
| Any change to what the daemon, the package's scripts or the UI do | Later packages |
| The suites that are missing altogether: anything run as the daemon's user against the root side; a fresh image through first boot and Erase; the package on an untouched system; key rotation; failsafe | The acceptance tests of RFC 019 and RFC 020 |
| The second-host rebuild before signing | Already a rule in `releasing.md` §3; it needs no code |
