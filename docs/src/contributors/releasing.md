# Releasing

The release steps of chapter 11 §6, in the order they are done and with who does each: CI, a
maintainer's workstation, the signing host, the project site. Nothing in this page is for the
operator. The design is `docs/src/design/build.md` §7 and `release.md`; this page is the procedure.

| Where | Holds | Never holds |
|---|---|---|
| CI (GitHub Actions) | The lock, the toolchains it fetches by hash, the built daemon, UI, packages and images | The release key (ENK-RLS-007) |
| A workstation | The same as CI, to rebuild and compare | The release key |
| The signing host (RFC 008) | The release key; `enkrnett-release` or OpenBSD `signify` | The build; network access it does not need |
| The project site | The published index, images, signatures, lock, hashes, `source.md` | Anything unsigned that a device would act on |

## 1. Before the tag

1. Every requirement allocated to the release is in one of three states (checklist item 1):
   verified by the method the book names; verified by another means, which the traceability
   table states; or open and deferred by the owner, listed with the record of that decision in
   [Open requirements](../verification/open.md). `python3 tests/traceability.py --release
   VERSION` passes, and the register has no row in its first group that the release was to close.
   Until package `013 / ci-and-build-gates` is in, the script counts any file that names an
   identifier, so the register is read by hand.
2. The version is written in four places and must agree: `Cargo.toml` (`[workspace.package]`),
   `openwrt/package/enkrnett/Makefile` (`PKG_VERSION`), `ui/package.json`,
   `tests/browser/package.json`. `openwrt/release-assemble.sh` refuses to assemble when they do not.
3. The lock is current (ENK-BUILD-007). It changes only on purpose:
   - `openwrt/lock/inputs.json`: the Image Builder and SDK archives with their SHA-256, the Rust
     nightly, the Node major, the squashfs settings, the budgets; edited by hand.
   - `openwrt/lock/packages/<profile>.json`: the OpenWrt packages the image of each profile
     installs, with version, SHA-256 and the address it was read from, and what each package states
     of itself: the directory of its recipe in OpenWrt's source and its licence; at the head, the
     day the feed was read and the revisions that bound what built them (RFC 018 §1.9).
     Regenerated with `openwrt/lock-packages.sh PROFILE --apk ENKRNETT.apk` when the baseline moves
     or a profile's package list changes; the diff is reviewed like code. The script reads the live
     feeds this once, fetches every package in that run into `openwrt/.cache/store` under its hash,
     and stops, writing no lock, at a package of another feed than the release's source tree, at one
     that needs a notice and has none (it states no licence, or installs a file under
     `/lib/firmware`), or at one whose name, version, recipe directory or licence holds a character
     that is not usual in such a field: these are printed for people to read, so a person reads an
     unusual one first, and widens the set in `openwrt/apk_record.py` if it is harmless. Every
     build afterwards reads only the lock.
   - `Cargo.lock`, `ui/package-lock.json`, `openwrt/patches/*.patch`: committed with the tree.
   - `openwrt/lock/image-parts.json`: for each profile, what its image takes out of the Image
     Builder besides the kernel and packages, read by a person from the profile's image recipe.
     A new profile needs its entry, an empty list included.
   - `openwrt/lock/further-downloads.json`: the files that a recipe's download fetches beside the
     recipe's own source, each with the packages whose rules read it, read by a person from the
     recipe. The source tool stops at such a file without an entry, and at an entry that has gone
     stale; a file is held when one of its packages is locked, and not otherwise.
   - `openwrt/lock/source.json`: the source of the packages and of what an image takes out of the
     Image Builder, written by `openwrt/lock-source.sh STORE-DIR` after a relock and never by
     hand (ENK-BUILD-016). `STORE-DIR` holds the lock's packages. The tool reads OpenWrt's
     repository, lets OpenWrt's own download of each recipe fetch its source, and adds all of it
     to the store directory; it needs what OpenWrt's prerequisite check asks of a build host, and
     compiles a few programs of the host. It stops at anything the record would not be true of.
     A package that states no licence, or installs a file under `/lib/firmware`, needs its notice
     first: `openwrt/lock/notices/<package>.txt`, the text word for word, and its entry in
     `notices.json` with its reason. The project's owner decides, from the conditions, that the
     package may be passed on and which files of its source archive are the notice; no tool
     decides that. The text is taken out of the archive unchanged, and the tool compares it byte
     for byte.

   **A relock, in this order.** A commit that changes the lock comes last, because every build of
   that commit reads its packages from the store.

   1. Relock: `openwrt/lock-packages.sh PROFILE --apk ENKRNETT.apk` for each profile. A new
      Image Builder or SDK is entered in `inputs.json` by hand first, and added with
      `openwrt/store.sh add openwrt/.cache/store FILE...`, where the relock finds it.
   2. For a new profile, what its image takes out of the Image Builder, into
      `openwrt/lock/image-parts.json`.
   3. The source of the new lock: `openwrt/lock-source.sh openwrt/.cache/store`.
   4. `openwrt/store.sh check --whole openwrt/.cache/store`: the whole store, which is what the
      offline place receives.
   5. `openwrt/store.sh publish openwrt/.cache/store REPOSITORY TAG`: the public files alone.
   6. `openwrt/store.sh check ADDRESS`, with the address `publish` printed.
   7. The address into `openwrt.store` of `inputs.json`.
   8. Only now the commit that changes the lock.
4. The carried patches are reviewed for removal (checklist item 8): each header names its upstream
   commit and removal condition. A patch that no longer applies to the locked package stops the
   image build with that message.
5. The stored-data fixture of the previous release exists
   (`crates/enkrnettd/tests/fixtures/stored/<previous>/`, ENK-BASE-005); the test
   `stored_data.rs` fails when a release page has no fixture.
6. `CHANGELOG.md`, the release page `docs/src/releases/VERSION.md`, the threat model and the
   guides are current (items 3, 4, 8). The release page has *Open* and *Deviations*.
7. The [upstream watch](./upstream-watch.md) has an entry made for this release. A trigger it
   found is in the release, or is named on the release page as the next patch.
8. An installed system of the previous release reaches this one with owner, key and settings
   kept, on the VM (`tests/vm/update-install.sh`; ENK-BASE-006).
9. Both workflows, `ci` and `vm`, are green **on the commit to be tagged**, and the release page
   records the two runs. A tag is never proposed on another commit than the one they ran on.

## 2. What CI builds on the release commit

The `ci` workflow, on every push:

| Job | Builds | Compares |
|---|---|---|
| `ui` | The UI bundle with `npm ci` from the lock, Node 24 | A second `vite build` into another directory, `diff -r` (ENK-BUILD-009) |
| `mips` | The daemon for `mipsel_24kc` with the pinned nightly and SDK, the budgets (ENK-BUILD-011), the `.apk` | A second build into another target directory, `cmp` (ENK-BUILD-009); a difference fails the job |
| `images` | Every Tier 1 profile from the lock: `openwrt/build-image.sh PROFILE --apk … --twice` | The two images of each kind byte for byte (ENK-BUILD-010); the result goes into the report, a difference does not fail the job |
| `images` | `openwrt/release-assemble.sh VERSION --record DIR`: the release directory, and its record | The four version fields; every public file of the lock, read back from the store |

CI keeps of a build its record and not the build (ENK-BUILD-017): an artifact of a public
repository can be fetched by anyone with an account at the host, and no image is published but by a
signed release. So the `images` job uploads `enkrnett-build-record`, every file of the release
directory except those that `SHA256SUMS` lists. No image and no package is in it:

| File | Content |
|---|---|
| `enkrnett-VERSION-BASELINE-PROFILE.manifest`, `….build.json` | The package list of each image; sizes, hashes, the comparison result |
| `SHA256SUMS`, `SHA512SUMS` | Of every image the build reports name, and of the package |
| `lock/` | `inputs.json`, `packages/*.json`, `source.json`, `image-parts.json`, `further-downloads.json`, `notices.json` and `notices/`, `Cargo.lock`, `ui-package-lock.json`, `patches/`, with their own `SHA256SUMS` |
| `build-report.md` | The table the release notes copy: image, size, hash, built twice identical or not |
| `source.md` | Where the source is (ENK-BUILD-012), made from the lock and `source.json` by `openwrt/source_document.py`: the store's release that holds OpenWrt's packages and their source; how exact the revisions are; every package of the released images with its recipe directory and licence; what an image takes out of the Image Builder; the notices of the packages passed on under one; the carried patches and Enkrnett's own source. It is refused for a lock that names no store |

The `vm` workflow builds the x86-64 successor images the same way (from the lock, through
`tests/vm/successor.sh`) and installs them on the test VM, so the release build path is
exercised end to end on every push, on the test vehicle.

## 3. Rebuilding elsewhere

Anyone with the repository at the tag can rebuild and compare against CI's hashes. Before
anything is signed, a maintainer does: the images rebuilt on a second host give the same
`SHA256SUMS` as the one in CI's record, or the release is not signed. The images that are signed
and published are those of this rebuild; CI keeps none.

Nothing is signed either until both checks passed (ENK-BUILD-015). Before it assembles anything,
`openwrt/release-assemble.sh` reads every public file of the lock back from the input store (where
`ENKRNETT_STORE` names a store, every file of the lock from that one, `store.sh check --whole`),
and with `--offline-store DIR` every file of the lock from the offline place; it stops when either
check fails, and the build report says which places answered. A report that says "the offline
place was not checked" is not one to sign from.

```sh
openwrt/build-mips.sh --package --twice                    # the daemon and the .apk
openwrt/build-image.sh elecom_wrc-1167gst2 --apk openwrt/out/enkrnett-VERSION-r1.apk --twice
openwrt/build-image.sh buffalo_wcr-1166ds   --apk openwrt/out/enkrnett-VERSION-r1.apk --twice
openwrt/release-assemble.sh VERSION --offline-store DIR    # DIR: the offline place
diff openwrt/out/release/VERSION/SHA256SUMS <SHA256SUMS of CI's record, or of the published release>
```

Compare only builds of the same commit: on 2026-11-27 the workstation and the runner gave the
same bytes for the daemon, the package and every Tier 1 image, and the two comparisons that
said otherwise had a stale build on one side. Every package comes from the input store (`openwrt.store`) and
the Image Builder from OpenWrt, or both from the whole store `ENKRNETT_STORE` names, each by the
SHA-256 in the lock; the Image Builder is given the files and an empty feeds list, so it cannot
read a live feed (ENK-BUILD-008). The public store holds the project's own copy of the packages and
their source; the offline place holds the whole store, so a release can be built again when
OpenWrt's download tree has moved on.

## 4. On the signing host

With the release directory of the rebuild (§3) copied over (a USB stick is fine; the host needs no
network):

```sh
enkrnett-release verify index.json --key release.pub     # only if an index was signed before: nothing stale
for f in *.bin; do enkrnett-release sign release.sec "$f"; done     # -> IMAGE.sig (ENK-RLS-004)
enkrnett-release index --sequence N --out index.json \
  --release elecom_wrc-1167gst2 VERSION 25.12 25.12 enkrnett-VERSION-25.12-elecom_wrc-1167gst2-sysupgrade.bin 32768 https://…/releases/VERSION 180 \
  --release buffalo_wcr-1166ds   VERSION 25.12 25.12 enkrnett-VERSION-25.12-buffalo_wcr-1166ds-sysupgrade.bin   16384 https://…/releases/VERSION 240
enkrnett-release sign release.sec index.json             # -> index.json.sig
```

`openwrt/release-assemble.sh VERSION --sequence N --notes-url URL` writes the same `index.json`
on the workstation from the profiles' `update` figures, so that the signing host only signs; the
sequence is one more than the last published index (ENK-UPD-009), and an upgrade that changes the
baseline sets `from_baseline` to the previous one. OpenBSD `signify -S -s release.sec -m FILE`
produces the same signatures.

The keys (ENK-RLS-005): the image carries the public keys of `openwrt/release-keys/`, at most two.
To rotate, the release before the switch ships the new key as the designated next one; the
release that switches is signed by it and ships a further next key, and the old key leaves in
the same release. The key is made on this host (`enkrnett-release keygen`) and only its `.pub`
is committed. **No key exists yet (2026-11-27)**: the first key is the owner's act, and until
then nothing can be published that a device would accept.

## 5. Publishing

1. The signed files go to the project site (checklist item 6): the whole release directory plus
   every `.sig`, under a path the devices' `update_index` setting reaches; `index.json` and
   `index.json.sig` beside the images, since a device fetches `<index directory>/<file>`. The
   baseline's end of life is at least six months away (ENK-BASE-002).
2. The release notes (`docs/src/releases/VERSION.md`) state the build report's result: whether
   the images were bit-identical between the two builds (ENK-BUILD-010), the figures of chapter 8,
   and what is open.
3. The tag `VERSION` (no prefix, ENK-RLS-001) is made on the owner's authorization at the commit
   CI built (§1 item 9). In the same commit as the release page, every RFC that the release
   completes moves to `rfcs/done/` (the rule is in `rfcs/README.md`).
4. After the tag: the stored-data fixture of this release is made for the next one
   (`crates/enkrnettd/tests/fixtures/stored/README.md` says how).

## 6. What exists and what waits for the owner (2026-11-27)

| Step | State |
|---|---|
| The lock, the input store's tool, the image build, the double builds, the report, the release directory, the index draft | In the repository and in CI |
| The release key | Not made; the owner's act on the signing host |
| The project site, the index URL in `/etc/config/enkrnett` | Open question 2 of RFC 013; the shipped URL is provisional |
| The Tier 1 images on a unit | Built from the lock in CI and bit-identical; never flashed (the owner's routers) |
