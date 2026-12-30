#!/bin/bash
# Writes the package lock of a device profile (ENK-BUILD-007): every OpenWrt package the image of
# that profile installs, with its version, its SHA-256, the address it was read from, and what it
# states of itself: the directory of its recipe in OpenWrt's source and its licence. The image
# build (openwrt/build-image.sh) installs exactly these files and nothing from a live feed
# (ENK-BUILD-008). Run it deliberately, when the baseline moves or a package is added to a
# profile; review the diff; commit it with the change. docs/src/contributors/releasing.md §1 has
# the order: relock, source, check, publish, check, the address, and only then the commit.
#
#   openwrt/lock-packages.sh PROFILE --apk ENKRNETT.apk
#
#   PROFILE  a directory of openwrt/profiles
#   --apk    an enkrnett package of the profile's architecture, so that the Image Builder can
#            resolve its dependencies; the package itself is not locked (it is what the release
#            builds)
#
# Environment: ENKRNETT_OPENWRT_REPOSITORY, the repository whose release branch bounds what built
# the feed's packages; default https://git.openwrt.org/openwrt/openwrt.git.
#
# How: the pinned Image Builder of the profile's target resolves the profile's package set
# (`make manifest`, which reads the live feeds this once); each resolved package is then fetched
# from the feed that lists it, in this run, and added to openwrt/.cache/store under its hash,
# which is a store directory for openwrt/store.sh. The three packages the Image Builder archive
# carries itself (base-files, kernel, libc) are covered by the archive's hash and listed apart.
#
# Stops, writing no lock: a package of another feed than the release's own source tree (its
# recipe is not under feeds/base/), a package that needs a notice and has none in
# openwrt/lock/notices/ and notices.json: one that states no licence, or installs a file or link
# under /lib/firmware; and a package whose name, version, recipe directory or licence holds a
# character that is not usual in one (openwrt/apk_record.py), since these are printed. A package's
# file name is its name and version.
set -euo pipefail
. "$(dirname "$0")/lib.sh"
SCRIPTS=$(cd "$(dirname "$0")" && pwd)

PROFILE=${1:?PROFILE}; shift
APK=""
while [ $# -gt 0 ]; do
  case "$1" in
    --apk) APK=$2; shift 2 ;;
    *) echo "usage: $0 PROFILE --apk ENKRNETT.apk"; exit 2 ;;
  esac
done
[ -f "$APK" ] || { echo "--apk FILE is needed (openwrt/build-mips.sh --package, or tests/vm/package.sh for x86_64)"; exit 2; }
PF=$(profile_file "$PROFILE")
TARGET=$(json_value "$PF" "['target']")
IB_PROFILE=$(json_value "$PF" "['image_builder_profile']")
ARCH=$(json_value "$PF" "['package_arch']")
RELEASE=$(lock_value "['openwrt']['release']")
BRANCH="openwrt-$(lock_value "['openwrt']['baseline']")"
DOWNLOADS=$(lock_value "['openwrt']['read_from']")
REPOSITORY=${ENKRNETT_OPENWRT_REPOSITORY:-https://git.openwrt.org/openwrt/openwrt.git}
OUT="$ROOT/openwrt/lock/packages/$PROFILE.json"
READ_ON=$(date -u +%F)

stop() { echo "relock: $1" >&2; exit 1; }
# fetch URL FILE: tried as often as a transfer from the store.
fetch() {
  local attempt
  for ((attempt = 1; ; attempt++)); do
    "${CURL[@]}" -o "$2" "$1" && return 0
    [ "$attempt" -lt "$FETCH_ATTEMPTS" ] || stop "cannot fetch $1"
    sleep $((attempt * 2))
  done
}

IB=$(image_builder "$TARGET")
echo "Image Builder: $(basename "$IB")"
# The archive's own feeds file is kept once as repositories.feeds; the build rewrites repositories.
[ -f "$IB/repositories.feeds" ] || cp "$IB/repositories" "$IB/repositories.feeds"
cp "$IB/repositories.feeds" "$IB/repositories"
# An earlier build or relock leaves packages in packages/; only the archive's own three stay.
rm -f "$IB/packages/packages.adb"
for f in "$IB"/packages/*.apk; do
  case "$(basename "$f")" in base-files-*|kernel-*|libc-*) ;; *) rm -f "$f" ;; esac
done
IB_OWN=$(ls "$IB/packages"/*.apk | xargs -n1 basename | sort)
cp "$APK" "$IB/packages/"

mkdir -p "$CACHE"
W=$(mktemp -d "$CACHE/relock.XXXXXX"); trap 'rm -rf "$W"' EXIT
mkdir "$W/packages"

echo "## resolving the package set of $PROFILE ($IB_PROFILE on $TARGET)"
PACKAGES=$(ib_packages_arg "$PF")
( cd "$IB" && make -s manifest PROFILE="$IB_PROFILE" PACKAGES="$PACKAGES" 2>"$W/manifest.err" ) > "$W/manifest" \
  || { echo "manifest failed:"; tail -20 "$W/manifest.err"; exit 1; }
rm -f "$IB"/packages/enkrnett-*.apk "$IB/packages/packages.adb"
echo "$(wc -l < "$W/manifest") packages resolved"

echo "## the feeds' indexes"
i=0
while read -r repo; do
  case "$repo" in ""|"#"*) continue ;; esac
  i=$((i + 1))
  fetch "$(dirname "$repo")/index.json" "$W/feed$i.json"
  dirname "$repo" > "$W/feed$i.url"
done < "$IB/repositories.feeds"

# Which file of which feed each resolved package is: one line, name, version, address.
python3 -IB - "$SCRIPTS" "$W" "$IB_OWN" <<'EOF'
import glob, json, sys
scripts, w, ib_own = sys.argv[1:]
sys.path.insert(0, scripts)
import apk_record


def split(stem):
    """name-version, the version starting at the first "-" followed by a digit."""
    for i, c in enumerate(stem):
        if c == "-" and i + 1 < len(stem) and stem[i + 1].isdigit():
            return stem[:i], stem[i + 1:]
    sys.exit(f"relock: not a package file's name: {stem}")


own = dict(split(f[:-len(".apk")]) for f in ib_own.split())
feeds = []
for u in sorted(glob.glob(f"{glob.escape(w)}/feed*.url")):
    with open(u[:-4] + ".json", encoding="utf-8") as f:
        feeds.append((open(u, encoding="utf-8").read().strip(), json.load(f).get("packages", {})))
wanted, from_ib, missing, odd = [], [], [], []
with open(f"{w}/manifest", encoding="utf-8") as f:
    for line in f:
        parts = line.split(" - ")
        if len(parts) != 2:
            continue
        name, version = parts[0].strip(), parts[1].strip()
        if name == "enkrnett":
            continue
        # Looked at here, before the fields are written into lines that a tab would cut.
        said = [apk_record.unusual(name, "name", name), apk_record.unusual(name, "version", own.get(name, version))]
        if any(said):
            odd += [s for s in said if s]
            continue
        if name in own:
            from_ib.append((name, own[name]))
            continue
        # The feed's index lists a library under its plain name; the file carries the ABI version
        # (libubox20260213-VERSION.apk is listed as libubox).
        plain = name.rstrip("0123456789")
        feed = next((url for url, pk in feeds if pk.get(name) == version), None) \
            or next((url for url, pk in feeds if pk.get(plain) == version), None)
        if feed is None:
            missing.append(f"{name} {version}")
        else:
            wanted.append((name, version, f"{feed}/{name}-{version}.apk"))
if odd:
    sys.exit("\n".join(["relock: no lock written:"] + [f"  {s}" for s in odd]))
if missing:
    sys.exit("relock: not found in any feed: " + ", ".join(missing))
with open(f"{w}/wanted", "w", encoding="utf-8") as f:
    f.writelines(f"{n}\t{v}\t{u}\n" for n, v, u in wanted)
with open(f"{w}/own", "w", encoding="utf-8") as f:
    f.writelines(f"{n}\t{v}\t{n}-{v}.apk\n" for n, v in from_ib)
EOF

echo "## fetching $(wc -l < "$W/wanted") packages into $CACHE/store"
while IFS=$'\t' read -r _ _ url; do
  fetch "$url" "$W/packages/${url##*/}" < /dev/null
done < "$W/wanted"
"$SCRIPTS/store.sh" add "$CACHE/store" "$W"/packages/*.apk > /dev/null

echo "## the record"
TARGET_REVISION=$(fetch "$DOWNLOADS/targets/$TARGET/version.buildinfo" "$W/version.buildinfo" && cat "$W/version.buildinfo")
# Read after the packages: whatever the feed served was built from this commit or one before it.
HEAD_COMMIT=$(GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git ls-remote --exit-code "$REPOSITORY" "refs/heads/$BRANCH") \
  || stop "cannot read the head of $BRANCH of $REPOSITORY"
HEAD_COMMIT=${HEAD_COMMIT%%[[:space:]]*}
[[ "$HEAD_COMMIT" =~ ^[0-9a-f]{40}$ ]] || stop "not one commit: the head of $BRANCH of $REPOSITORY"
# The bound is "the last commit not after the end of read_on"; past midnight it would be another day.
[ "$(date -u +%F)" = "$READ_ON" ] || stop "the run passed midnight UTC; run it again"

python3 -IB - "$SCRIPTS" "$W" "$IB" "$ROOT/openwrt/lock" "$OUT" "$PROFILE" "$TARGET" "$ARCH" "$RELEASE" \
  "$READ_ON" "$BRANCH" "$TARGET_REVISION" "$HEAD_COMMIT" <<'EOF'
import hashlib, json, os, sys
scripts, w, ib, lock_dir, out, profile, target, arch, release, read_on, branch, target_revision, head = sys.argv[1:]
sys.path.insert(0, scripts)
import apk_record

apk = f"{ib}/staging_dir/host/bin/apk"
notices_path = f"{lock_dir}/notices.json"
noticed = {}
if os.path.exists(notices_path):
    with open(notices_path, encoding="utf-8") as f:
        noticed = json.load(f)["packages"]


def rows(name):
    with open(f"{w}/{name}", encoding="utf-8") as f:
        return [line.rstrip("\n").split("\t") for line in f]


firmware = set()


def record(name, version, path):
    """origin and license of the package file, which must be the package the manifest named."""
    r = apk_record.read(apk, path)
    # Before anything of the file is printed or compared.
    said = [apk_record.unusual(name, field, r[key]) for field, key in
            (("name", "name"), ("version", "version"), ("recipe directory", "origin"), ("licence", "license"))]
    if any(said):
        sys.exit("\n".join(["relock: no lock written:"] + [f"  {s}" for s in said if s]))
    if (r["name"], r["version"]) != (name, version):
        sys.exit(f"relock: {name} {version}: the file says {r['name']} {r['version']}")
    if apk_record.firmware(apk, path):
        firmware.add(name)
    return {"origin": r["origin"], "license": r["license"]}


packages = []
for name, version, url in rows("wanted"):
    path = f"{w}/packages/{url.rsplit('/', 1)[-1]}"
    with open(path, "rb") as f:
        sha = hashlib.sha256(f.read()).hexdigest()
    packages.append({"name": name, "version": version, "read_from": url, "sha256": sha, **record(name, version, path)})
from_ib = [{"name": name, "version": version, "file": file, **record(name, version, f"{ib}/packages/{file}")}
           for name, version, file in rows("own")]
packages.sort(key=lambda p: p["name"])
from_ib.sort(key=lambda p: p["name"])

every = packages + from_ib
problems = [f"{p['name']} is of another feed (recipe {p['origin']}); what the lock records for one is not decided"
            for p in every if not p["origin"].startswith("feeds/base/")]
for p in every:
    name = p["name"]
    why = [text for is_so, text in ((p["license"] is None, "states no licence"),
                                    (name in firmware, "installs a file under /lib/firmware")) if is_so]
    if why and not (name in noticed and os.path.isfile(f"{lock_dir}/notices/{name}.txt")):
        problems.append(f"{name} {' and '.join(why)} and has no notice (openwrt/lock/notices/{name}.txt and notices.json)")
if problems:
    sys.exit("\n".join(["relock: no lock written:"] + [f"  {p}" for p in problems]))

doc = {
    "format": 2,
    "comment": "The OpenWrt packages the image of this profile installs (ENK-BUILD-007): version, SHA-256, where each was read from, its recipe directory and licence. openwrt/build-image.sh asks the input store for each by its hash and gives the Image Builder these files and no feed (ENK-BUILD-008). Written by openwrt/lock-packages.sh; the project's own package, enkrnett, is built from the lock's toolchain and is not listed.",
    "profile": profile,
    "target": target,
    "package_arch": arch,
    "openwrt_release": release,
    "read_on": read_on,
    "source": {
        "comment": "Where these packages come from, for the document that says where their source is (ENK-BUILD-012): the branch of openwrt/openwrt; the revision of the point release, which built the archives, every file read from targets/ and the packages inside the Image Builder; for the files read from the package feed, the last commit of the branch not after the end of read_on, at or before which each was built; and the revisions of any other feed a locked file comes from. Each package states its own recipe directory (origin) and licence.",
        "branch": branch,
        "target_revision": target_revision.strip(),
        "feed_revision_not_later_than": head,
        "feeds": [],
    },
    "image_builder": os.path.basename(ib),
    "from_image_builder": from_ib,
    "packages": packages,
}
with open(out + ".part", "w", encoding="utf-8") as f:
    f.write(json.dumps(doc, indent=1, ensure_ascii=False) + "\n")
os.replace(out + ".part", out)
print(f"{len(packages)} packages locked, {len(from_ib)} from the Image Builder archive")
print(f"lock written to {out}")
EOF
