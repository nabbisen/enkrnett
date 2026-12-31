#!/bin/bash
# Assembles what a release publishes beside its images (chapter 11 §6 item 6; ENK-BUILD-012):
# the images named per ENK-RLS-002, their hashes, the lock and the record of its source files, the
# document that says where the source is, the build report, and a draft of the release index for the signing host to sign. Nothing here signs
# anything: the key is on the signing host and never on CI (ENK-RLS-007).
#
# Before anything is assembled, the store a build would read is checked (ENK-BUILD-015): every
# public file of the lock, the packages and their source, is read back from the address in the lock,
# or, where ENKRNETT_STORE names a store, every file of the lock from that one, the Image Builders
# and SDKs included. The offline place, when given, is checked for every file.
#
#   openwrt/release-assemble.sh VERSION [--images DIR] [--out DIR] [--offline-store DIR]
#                                       [--record DIR] [--sequence N --notes-url URL]
#
#   VERSION      must equal the workspace's, the package's and the UI's version (checked)
#   --images     where openwrt/build-image.sh put the images and reports (default openwrt/out/images)
#   --out        the release directory (default openwrt/out/release/VERSION)
#   --offline-store  a second place that holds every file of the lock, a directory
#   --record     also write the record of the release directory into DIR, which is new or empty:
#                every file of the release directory except those that SHA256SUMS lists, so no image
#                and no package. CI keeps this of a build, and nothing else (ENK-BUILD-017)
#   --sequence   with --notes-url: also write index.json, the next publication's index, with
#                size, hash, minimum free memory and duration per profile (ENK-RLS-006)
#
# Then, on the signing host (docs/src/contributors/releasing.md):
#   enkrnett-release sign release.sec IMAGE      for every .bin  -> IMAGE.sig   (ENK-RLS-004)
#   enkrnett-release sign release.sec index.json                 -> index.json.sig
set -euo pipefail
. "$(dirname "$0")/lib.sh"

VERSION=${1:?VERSION}; shift
IMAGES="$ROOT/openwrt/out/images"; OUT=""; SEQUENCE=""; NOTES_URL=""; OFFLINE=""; RECORD=""
while [ $# -gt 0 ]; do
  case "$1" in
    --images) IMAGES=$2; shift 2 ;;
    --out) OUT=$2; shift 2 ;;
    --offline-store) OFFLINE=$2; shift 2 ;;
    --record) RECORD=$2; shift 2 ;;
    --sequence) SEQUENCE=$2; shift 2 ;;
    --notes-url) NOTES_URL=$2; shift 2 ;;
    *) echo "usage: $0 VERSION [--images DIR] [--out DIR] [--offline-store DIR] [--record DIR] [--sequence N --notes-url URL]"; exit 2 ;;
  esac
done
[ -n "$OUT" ] || OUT="$ROOT/openwrt/out/release/$VERSION"
if [ -n "$RECORD" ]; then
  # What is in the record is kept where others can fetch it: it is written into no directory that
  # holds something already, and not into the release directory.
  [ ! -e "$RECORD" ] || { [ -d "$RECORD" ] && [ -z "$(ls -A "$RECORD")" ]; } \
    || { echo "--record: not a new or empty directory: $RECORD"; exit 1; }
  case "$(realpath -m "$RECORD")/" in "$(realpath -m "$OUT")"/*) echo "--record: inside the release directory: $RECORD"; exit 1 ;; esac
fi
BASELINE=$(lock_value "['openwrt']['baseline']")
RELEASE=$(lock_value "['openwrt']['release']")

echo "## the version in every place it is written"
fail=0
check_version() { if [ "$2" = "$VERSION" ]; then echo "  ok   $1: $2"; else echo "  FAIL $1: $2 (release $VERSION)"; fail=1; fi; }
check_version "Cargo.toml [workspace.package]" "$(sed -n 's/^version = "\(.*\)"/\1/p' "$ROOT/Cargo.toml" | head -1)"
check_version "openwrt/package/enkrnett/Makefile PKG_VERSION" "$(sed -n 's/^PKG_VERSION:=\(.*\)/\1/p' "$ROOT/openwrt/package/enkrnett/Makefile")"
check_version "ui/package.json" "$(json_value "$ROOT/ui/package.json" "['version']")"
check_version "tests/browser/package.json" "$(json_value "$ROOT/tests/browser/package.json" "['version']")"
[ "$fail" = 0 ] || { echo "the versions disagree; nothing assembled"; exit 1; }

echo "## the images and their reports"
REPORTS=$(ls "$IMAGES"/enkrnett-"$VERSION"-"$BASELINE"-*.build.json 2>/dev/null || true)
[ -n "$REPORTS" ] || { echo "no images of $VERSION in $IMAGES (openwrt/build-image.sh PROFILE --apk ...)"; exit 1; }

echo "## the input store (ENK-BUILD-015)"
STORE=$(store_place)
[ -z "$OFFLINE" ] || [ -d "$OFFLINE" ] || { echo "--offline-store: not a directory: $OFFLINE"; exit 1; }
# The public store holds what is passed on; a store that ENKRNETT_STORE names holds the build
# archives as well, which a build reads from it.
if [ -n "${ENKRNETT_STORE:-}" ]; then
  "$ROOT/openwrt/store.sh" check --whole "$STORE" || { echo "the store that ENKRNETT_STORE names does not give every file of the lock; nothing assembled"; exit 1; }
else
  "$ROOT/openwrt/store.sh" check "$STORE" || { echo "the input store does not give every public file of the lock; nothing assembled"; exit 1; }
fi
[ -z "$OFFLINE" ] || "$ROOT/openwrt/store.sh" check --whole "$OFFLINE" \
  || { echo "the offline place does not hold every file of the lock; nothing assembled"; exit 1; }
# What the report says was checked. It is published: neither a directory's path nor the address of
# a store that is not the lock's goes into it.
if [ -n "${ENKRNETT_STORE:-}" ]; then CHECKED="every file of the lock, from a store that ENKRNETT_STORE named"
else CHECKED="every public file of the lock, the packages and their source, from the input store, $STORE"; fi
if [ -n "$OFFLINE" ]; then CHECKED="$CHECKED; and every file of the lock from the offline place: both answered"
else CHECKED="$CHECKED; the offline place was not checked"; fi

rm -rf "$OUT"; mkdir -p "$OUT/lock/packages" "$OUT/lock/patches"
for r in $REPORTS; do
  python3 -c "import json,sys; [print(i['file']) for i in json.load(open(sys.argv[1]))['images']]" "$r" | while read -r f; do cp "$IMAGES/$f" "$OUT/"; echo "  $f"; done
  base=$(basename "$r" .build.json)
  [ -f "$IMAGES/$base.manifest" ] && cp "$IMAGES/$base.manifest" "$OUT/"
  cp "$r" "$OUT/"
done

echo "## the package for the expert install (ENK-INST-005)"
# The .apk the images were built with, named with its architecture; verified by the sums below.
for apk in "$ROOT"/openwrt/out/enkrnett-"$VERSION"-r*.apk; do
  [ -f "$apk" ] || continue
  arch=$(python3 -c "import json,glob,sys; print(next(json.load(open(f))['package_arch'] for f in glob.glob('$ROOT/openwrt/profiles/*/profile.json') if json.load(open(f))['target']!='x86/64'))")
  cp "$apk" "$OUT/$(basename "$apk" .apk)-$arch.apk"; echo "  $(basename "$apk" .apk)-$arch.apk"
done

echo "## hashes"
# Every image the reports name is listed, whatever its name ends in: what the sums list is what a
# release publishes, and what the record of the build leaves out.
mapfile -t others < <(python3 -c 'import json,sys
for r in sys.argv[1:]:
    for i in json.load(open(r))["images"]:
        if not i["file"].endswith((".bin", ".apk")): print("./" + i["file"])' $REPORTS)
( cd "$OUT" && sha256sum ./*.bin ./*.apk "${others[@]}" 2>/dev/null | sed 's#\./##' > SHA256SUMS && sha512sum ./*.bin ./*.apk "${others[@]}" 2>/dev/null | sed 's#\./##' > SHA512SUMS )
cat "$OUT/SHA256SUMS" | sed 's/^/  /'

echo "## the lock (ENK-BUILD-007)"
cp "$LOCK" "$OUT/lock/inputs.json"
cp "$ROOT"/openwrt/lock/packages/*.json "$OUT/lock/packages/"
cp "$ROOT/openwrt/lock/source.json" "$ROOT/openwrt/lock/image-parts.json" \
  "$ROOT/openwrt/lock/further-downloads.json" "$ROOT/openwrt/lock/notices.json" "$OUT/lock/"
mkdir -p "$OUT/lock/notices" && cp "$ROOT"/openwrt/lock/notices/*.txt "$OUT/lock/notices/"
cp "$ROOT/Cargo.lock" "$OUT/lock/Cargo.lock"
cp "$ROOT/ui/package-lock.json" "$OUT/lock/ui-package-lock.json"
for p in "$ROOT"/openwrt/patches/*.patch; do [ -f "$p" ] && cp "$p" "$OUT/lock/patches/"; done
( cd "$OUT/lock" && find . -type f ! -name SHA256SUMS | sort | xargs sha256sum | sed 's#\./##' > SHA256SUMS )

echo "## the build report (ENK-BUILD-009, 010)"
python3 - "$OUT" "$VERSION" "$BASELINE" "$RELEASE" "$CHECKED" <<'EOF' > "$OUT/build-report.md"
import glob, json, sys
out, version, baseline, release, checked = sys.argv[1:]
print(f"# Build report: Enkrnett {version} on OpenWrt {baseline} ({release})\n")
print("Every image was built by `openwrt/build-image.sh` from `lock/` (the pinned Image Builder, the locked")
print("packages, no live feed: ENK-BUILD-007, 008). Where a profile was built twice, the two results were")
print("compared byte for byte (ENK-BUILD-010); the release notes state this table.\n")
print("| Profile | Image | Size | SHA-256 | Built twice |")
print("|---|---|---:|---|---|")
for r in sorted(glob.glob(f"{out}/*.build.json")):
    d = json.load(open(r))
    twice = {None: "not compared", True: "identical", False: "**differs**"}[d.get("built_twice_identical")]
    for i in d["images"]:
        print(f"| `{d['profile']}` | `{i['file']}` | {i['size']:,} | `{i['sha256']}` | {twice} |")
ways = sorted({json.load(open(r)).get("inputs_read", "not recorded") for r in glob.glob(f"{out}/*.build.json")})
print(f"\nWhere the images' inputs were read, each file by its SHA-256: {'; '.join(ways)}.")
print("\nThe daemon and the UI bundle are built twice on every CI run and compared (ENK-BUILD-009):")
print("`.github/workflows/ci.yml`, jobs *mips* and *ui*.")
print("\nBefore this directory was assembled, the following was read back, each file by its SHA-256")
print(f"(ENK-BUILD-015): {checked}.")
EOF
cat "$OUT/build-report.md" | sed -n 6,20p | sed 's/^/  /'

echo "## where the source is (ENK-BUILD-012)"
PROFILES=$(for r in $REPORTS; do json_value "$r" "['profile']"; done)
python3 "$ROOT/openwrt/source_document.py" release "$OUT/lock" "$VERSION" $PROFILES > "$OUT/source.md"
sed -n 1,12p "$OUT/source.md" | sed 's/^/  /'

if [ -n "$SEQUENCE" ] && [ -n "$NOTES_URL" ]; then
  echo "## the index to sign (ENK-RLS-006)"
  TOOL="$ROOT/target/release/enkrnett-release"
  [ -x "$TOOL" ] || ( cd "$ROOT" && cargo build --release -q -p enkrnett-release )
  ARGS=(index --sequence "$SEQUENCE" --out "$OUT/index.json")
  for r in $REPORTS; do
    profile=$(json_value "$r" "['profile']")
    pf=$(profile_file "$profile")
    ARGS+=(--release "$profile" "$VERSION" "$BASELINE" "$BASELINE" "$OUT/enkrnett-$VERSION-$BASELINE-$profile-sysupgrade.bin" \
           "$(json_value "$pf" "['update']['min_free_kib']")" "$NOTES_URL" "$(json_value "$pf" "['update']['install_seconds']")")
  done
  "$TOOL" "${ARGS[@]}"
  echo "  index.json written (sequence $SEQUENCE); an upgrade across baselines needs its from_baseline set by hand"
fi

if [ -n "$RECORD" ]; then
  echo "## the record of the build (ENK-BUILD-017)"
  # By hash, not by name or ending: a file that the sums list is left out whatever it is called.
  python3 - "$OUT" "$RECORD" <<'EOF'
import hashlib, os, re, shutil, sys
out, record = sys.argv[1:]
listed = set()
for line in open(os.path.join(out, "SHA256SUMS"), "rb").read().split(b"\n"):
    if not line:
        continue
    # sha256sum begins a line with a backslash when it had to escape the name.
    m = re.match(rb"\\?([0-9a-f]{64}) [ *]", line)
    if not m:
        sys.exit("SHA256SUMS has a line that is no hash and name: no record is written")
    listed.add(m.group(1).decode())
if not listed:
    sys.exit("SHA256SUMS lists nothing: no record is written")
for directory, _, files in os.walk(out):
    for name in sorted(files):
        path = os.path.join(directory, name)
        with open(path, "rb") as f:
            if hashlib.sha256(f.read()).hexdigest() in listed:
                continue
        to = os.path.join(record, os.path.relpath(path, out))
        os.makedirs(os.path.dirname(to), exist_ok=True)
        shutil.copyfile(path, to)
EOF
  ( cd "$RECORD" && find . -type f | sort | sed 's#^\./#  #' )
fi

echo "## assembled: $OUT"
ls -1 "$OUT" | sed 's/^/  /'
echo
echo "Next, on the signing host (never on CI): sign every .bin and index.json with the release key;"
echo "then publish this directory with the .sig files beside the index (docs/src/contributors/releasing.md)."
