# openwrt

| Path | Content |
|---|---|
| `lib.sh` | Shared by the scripts here and in `tests/vm`: the lock's values; every file of a build read by its SHA-256 from its one place (a package from the input store, a build archive from OpenWrt, or both from the store `ENKRNETT_STORE` names), kept in `openwrt/.cache/store/`, and archives unpacked under their hash (`ib/`, `sdk/`); the profiles |
| `fetch-archives.sh` | Brings build archives of the lock into the cache and does nothing else; CI runs it before it blocks OpenWrt's download host. With `--hashes` it prints their SHA-256 from the lock, under which CI keeps them |
| `check-archives.sh` | Reads OpenWrt's list of hashes for every build archive of the lock and fails unless it names the file with the lock's hash; it downloads no archive. CI runs it once a week |
| `store.sh` | The input store (RFC 018 §1.9): a directory or an `https://` address where the file with SHA-256 `H` is at `<store>/H`. `add` copies files in and never overwrites; `check` reads the public files of the lock, the packages and their source, from a store and names each one that is missing or wrong, and with `--whole` the Image Builders and SDKs as well; `index` lists the public files of a store directory; `publish` puts them into a release of a repository, a draft until every asset was read back and checked, never touching a published one |
| `build-mips.sh` | Builds `enkrnettd` for `mipsel_24kc` with the pinned SDK toolchain and Rust nightly, measures the budgets of chapter 8, with `--package` builds the OpenWrt package, with `--twice` builds the daemon again and compares (ENK-BUILD-009) |
| `lock-packages.sh` | Writes `lock/packages/<profile>.json`: every OpenWrt package the profile's image installs, with version, SHA-256, the address it was read from, its recipe directory and licence (ENK-BUILD-007), and fetches the files into `.cache/store`; stops at another feed's package and at a missing notice; run on purpose, reviewed as a diff |
| `build-image.sh` | Builds a profile's images from the lock: the pinned Image Builder, the locked packages and no live feed (ENK-BUILD-008), the carried patches applied, the `from-image` witness, the names of ENK-RLS-002; `--twice` compares two builds (ENK-BUILD-010) |
| `apk_record.py` | What a package file states of itself: name, version, recipe directory, licence, for the record in the package locks; and what it installs under `/lib/firmware`, for the notices |
| `lock-source.sh` | The source of what the project passes on (ENK-BUILD-016): OpenWrt's source tree at the two revisions of the lock, the records of each target's build, and the archives OpenWrt's own download fetches for the recipes of the locked packages, one recipe at a time; writes `lock/source.json` and adds the files to a store directory. Run on purpose, after the relock; `source_record.py` holds what it reads out of the lock and checks |
| `source_document.py` | The document that says where the source is, from the lock and the record: a release's `source.md` and the store's `SOURCE.md` (ENK-BUILD-012) |
| `release-assemble.sh` | Checks the input store for every public file of the lock (the whole store, where `ENKRNETT_STORE` names one), and with `--offline-store` the offline place for every file (ENK-BUILD-015); then the release directory beside the images: hashes, the lock, the build report, `source.md`, the index to sign (ENK-BUILD-012); refuses disagreeing versions |
| `lock/inputs.json` | The pinned inputs: the input store's address, the SDK and Image Builder of each target by their URL at OpenWrt and SHA-256, the release's download tree the packages were read from, the Rust nightly, Node, the squashfs settings, the budgets, where the other locks are (ENK-BUILD-007) |
| `lock/packages/` | One package lock per profile (`lock-packages.sh`) |
| `lock/source.json` | Every source file, with its SHA-256 and the recipes that fetched it (`lock-source.sh`); no build reads them |
| `lock/image-parts.json` | For each profile, what its image takes out of the Image Builder besides the kernel and packages, read by hand from its image recipe |
| `lock/further-downloads.json` | The files a recipe's download fetches beside its own source, and the packages of the recipe each is for, read by hand from the recipe; held when one of them is locked |
| `lock/notices/`, `lock/notices.json` | For each package that states no licence or installs a file under `/lib/firmware`, its notice, word for word, and the archive and files it was read from, written from the project owner's decision that the package may be passed on |
| `package/enkrnett/` | The OpenWrt package: Makefile, `procd` init script, `ubusd` ACL, UCI config, first-boot script |
| `profiles/<device>/profile.json` | Device profiles (chapter 5); schema and rules in `enkrnett_model::profile` |
| `patches/` | Carried fixes, each with its upstream reference and removal condition (ENK-REPO-002); the first is commit 1789118599 for Transition Mode (ENK-CFG-004), arriving with M2 |

Design: `docs/src/design/build.md` (§7 for the release build); the procedure: `docs/src/contributors/releasing.md`.
