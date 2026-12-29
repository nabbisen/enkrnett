#!/bin/bash
# openwrt/store.sh publish and the offer of source it puts beside the files (RFC 018 §1.9;
# ENK-BUILD-012), with a lock of three small files (ENK-BUILD-007). No network: a stand-in for gh
# keeps a repository's releases in a folder.
#
#   tests/build/publish.sh
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export ROOT="$T/repo"
unset ENKRNETT_CACHE_DIR
failures=0

run() { rc=0; out=$("$@" 2>&1) || rc=$?; }
expect() {
  local what=$1; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what (exit $rc)"; printf '%s\n' "$out" | sed 's/^/      /'; failures=$((failures + 1)); fi
}
says() { grep -qF -- "$1" <<< "$out"; }
sha_of() { local s; s=$(sha256sum < "$1"); echo "${s%% *}"; }

# ----- the lock and its files ------------------------------------------------------------------
mkdir -p "$ROOT/openwrt/lock/packages" "$T/files" "$T/bin"
cp "$REPO/openwrt/source_offer.py" "$ROOT/openwrt/"
printf 'an SDK\n' > "$T/files/sdk.tar.zst"
printf 'an Image Builder\n' > "$T/files/ib.tar.zst"
printf 'a package\n' > "$T/files/one.apk"
SDK=$(sha_of "$T/files/sdk.tar.zst"); IB=$(sha_of "$T/files/ib.tar.zst"); ONE=$(sha_of "$T/files/one.apk")
UP=https://upstream.invalid/releases/9.9.9
cat > "$ROOT/openwrt/lock/inputs.json" <<EOF
{"format": 1, "openwrt": {"release": "9.9.9", "downloads": "$UP", "targets": {"t/a": {
  "sdk": {"url": "$UP/targets/t/a/sdk.tar.zst", "sha256": "$SDK"},
  "image_builder": {"url": "$UP/targets/t/a/ib.tar.zst", "sha256": "$IB"}}}}}
EOF
cat > "$ROOT/openwrt/lock/packages/first.json" <<EOF
{"format": 1, "read_on": "2000-01-02", "source": {"branch": "openwrt-9.9", "target_revision": "r1-aaaa",
  "feed_revision_not_later_than": "bbbb", "feeds": []},
 "from_image_builder": [{"name": "kernel", "version": "6.0-r1", "file": "kernel.apk", "origin": "feeds/base/kernel/linux", "license": "GPL-2.0-only"}],
 "packages": [{"name": "one", "version": "1.0~1", "path": "packages/x/base/one.apk", "sha256": "$ONE", "origin": "feeds/base/libs/one", "license": null}]}
EOF
mkdir -p "$T/store"
"$REPO/openwrt/store.sh" add "$T/store" "$T"/files/* > /dev/null

# ----- the offer -------------------------------------------------------------------------------
cp -r "$ROOT/openwrt/lock" "$T/release-lock"
run python3 "$REPO/openwrt/source_offer.py" release "$T/release-lock" 1.2.3
expect "a release's offer is written" test "$rc" -eq 0
printf '%s\n' "$out" > "$T/release.md"
expect "it names the branch" says 'branch `openwrt-9.9`'
expect "it names the revision of the point release" says '`r1-aaaa`, as OpenWrt'"'"'s `version.buildinfo` gives it'
expect "it names the bound for the feed's packages" says 'commit `bbbb` of the branch, or from an earlier one'
expect "a package without a licence says so" says '| one | `1.0~1` | `feeds/base/libs/one` | Not stated by the package | feed: not later than the bound |'
expect "a package inside the Image Builder is a row" says '| kernel | `6.0-r1` | `feeds/base/kernel/linux` | GPL-2.0-only | point release |'
expect "every archive is a row" says "| \`sdk.tar.zst\` | \`$SDK\` | SDK, t/a |"
expect "the last section speaks of images" says "Anyone who received these images"
expect "without a store, the line on binary files is as before" says "the files were taken from \`$UP/\`"

run python3 "$REPO/openwrt/source_offer.py" store "$ROOT/openwrt/lock" https://store.invalid/r
printf '%s\n' "$out" > "$T/store.md"
expect "the store's offer names its address" says 'https://store.invalid/r/<its SHA-256>'
expect "the store's last section speaks of files" says "Anyone who received these files"
expect "and of their publication" says "publication of these files."
expect "the store's offer has no part of a release" test -z "$(grep -E '^## (Carried patches|Enkrnett)' "$T/store.md" || true)"
table() { sed -n '/^### Every package/,/^## How to obtain/p' "$1" | sed '/^## Carried patches/,$d; /^## How to obtain/d; /^$/d'; }
expect "both offers have one table of packages and archives" test "$(table "$T/release.md")" = "$(table "$T/store.md")"

# ----- the stand-in for gh ---------------------------------------------------------------------
cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env python3
# Enough of `gh` for openwrt/store.sh publish: one repository, kept in $GH/state.json.
# $GH/fail-after-uploads: that many uploads succeed, the next is refused. $GH/damage: the name of
# an upload whose bytes are stored wrong. $GH/lose: the name of an upload that is not stored.
# $GH/fail-listing: the list of releases cannot be read. The list is behind, as the host's is:
# $GH/lag: so many reads of the list do not show a release created after it was written; a
# release's "hidden" in the state: the same for one that is there; "listed_as_draft": the list
# calls it a draft whatever it is.
import json, os, shutil, sys
GH = os.environ["GH"]
args = sys.argv[1:]
with open(f"{GH}/log", "a") as f:
    f.write(" ".join(a.replace("\n", " ") for a in args) + "\n")
state = json.load(open(f"{GH}/state.json")) if os.path.exists(f"{GH}/state.json") else {"tags": [], "releases": [], "next": 1}
def save():
    json.dump(state, open(f"{GH}/state.json", "w"))
def new_id():
    state["next"] += 1
    return state["next"]
def number(name):
    return int(open(f"{GH}/{name}").read()) if os.path.exists(f"{GH}/{name}") else 0
def pages(items):  # one array for each item, as gh does for one for each page
    print("".join(json.dumps([i]) for i in items) or "[]")
def release(rid):
    return next(r for r in state["releases"] if r["id"] == int(rid))
def asset(aid):
    return next((r, a) for r in state["releases"] for a in r["assets"] if a["id"] == int(aid))

if args[:2] == ["api", "--paginate"]:
    path = args[2].split("?")[0].split("/")[3:]
    if path[:3] == ["git", "matching-refs", "tags"]:
        pages([{"ref": "refs/tags/" + t} for t in state["tags"] if t.startswith(path[3])])
    elif path == ["releases"]:
        if os.path.exists(f"{GH}/fail-listing"):
            sys.exit("stand-in: HTTP 502")
        shown = []
        for r in state["releases"]:
            if r.get("hidden", 0) > 0:
                r["hidden"] -= 1
                continue
            shown.append(dict(r, draft=True) if r.get("listed_as_draft") else r)
        save()
        pages(shown)
    elif path[0] == "releases" and path[2:] == ["assets"]:
        pages(release(path[1])["assets"])
    else:
        sys.exit("stand-in: unknown query " + args[2])
elif args[:2] == ["api", "-H"]:
    sys.stdout.buffer.write(open(f"{GH}/blob-{args[3].rsplit('/', 1)[1]}", "rb").read())
elif args[0] == "api" and args[1].startswith("repos/") and args[2:] == ["--jq", ".draft"]:
    print("true" if release(args[1].rsplit("/", 1)[1])["draft"] else "false")
elif args[:3] == ["api", "--method", "DELETE"]:
    r, a = asset(args[3].rsplit("/", 1)[1])
    r["assets"].remove(a)
    save()
elif args[:3] == ["api", "--method", "PATCH"]:
    r = release(args[3].rsplit("/", 1)[1])
    assert args[4:] == ["-F", "draft=false", "-f", "make_latest=false"], args
    r["draft"] = False
    state["tags"].append(r["tag_name"])
    save()
    print("{}")
elif args[:3] == ["api", "--method", "POST"] and args[3].startswith("repos/"):
    fields = dict(a.split("=", 1) for a in args[4:] if "=" in a)
    assert fields["draft"] == "true" and fields["make_latest"] == "false", args
    assert args[-2:] == ["--jq", ".id"], args
    rid = new_id()
    state["releases"].append({"id": rid, "tag_name": fields["tag_name"], "draft": True, "assets": [], "hidden": number("lag")})
    save()
    print(rid)
elif args[:3] == ["api", "--method", "POST"]:
    url, name = args[3].split("?name=")
    assert url.startswith("https://uploads.github.com/repos/owner/store/releases/") and url.endswith("/assets"), args
    r = release(url.split("/")[-2])
    source = args[args.index("--input") + 1]
    limit = f"{GH}/fail-after-uploads"
    if os.path.exists(limit):
        left = int(open(limit).read())
        if left == 0:
            sys.exit("stand-in: HTTP 403: You have exceeded a secondary rate limit")
        open(limit, "w").write(str(left - 1))
    if any(a["name"] == name for a in r["assets"]):
        sys.exit("stand-in: an asset of that name exists: " + name)
    aid = new_id()
    if os.path.exists(f"{GH}/lose") and open(f"{GH}/lose").read() == name:
        sys.exit(0)  # reported as uploaded, and not there
    shutil.copy(source, f"{GH}/blob-{aid}")
    if os.path.exists(f"{GH}/damage") and open(f"{GH}/damage").read() == name:
        open(f"{GH}/blob-{aid}", "a").write("x")
    r["assets"].append({"id": aid, "name": name, "state": "uploaded"})
    save()
else:
    sys.exit("stand-in: unknown command " + " ".join(args))
EOF
# sleep records what it was asked for and returns at once.
printf '#!/bin/sh\necho "sleep $*" >> "$GH/log"\n' > "$T/bin/sleep"
chmod +x "$T/bin/gh" "$T/bin/sleep"
export GH="$T/gh"

empty_repository() { rm -rf "$GH"; mkdir -p "$GH"; : > "$GH/log"; }
publish() { : > "$GH/log"; run env PATH="$T/bin:$PATH" "$REPO/openwrt/store.sh" publish "$T/store" owner/store 9.9.9-1 "$@"; }
changes() { grep -c '^api --method' "$GH/log" || true; }
uploads() { sed -n 's/^api --method POST https:\/\/uploads[^?]*?name=\([^ ]*\) .*/\1/p' "$GH/log" | tr '\n' ' '; }
# of STATEMENT: a value out of the stand-in's one release
of() { python3 -c "import json,sys; r=json.load(open('$GH/state.json'))['releases'][0]; print($1)"; }
asset_id() { of "next(a['id'] for a in r['assets'] if a['name']=='$1')"; }
set_state() { python3 -c "
import json; p='$GH/state.json'; s=json.load(open(p))
$1
json.dump(s, open(p,'w'))"; }
first=$(printf '%s\n' "$SDK" "$IB" "$ONE" | LC_ALL=C sort | tr '\n' ' ')

# ----- a whole run -----------------------------------------------------------------------------
empty_repository
publish
expect "a whole run succeeds" test "$rc" -eq 0
expect "it prints the address for the lock" says "https://github.com/owner/store/releases/download/9.9.9-1"
expect "the files go first, then the index, then the offer" test "$(uploads)" = "${first}INDEX.tsv SOURCE-OFFER.md "
expect "every upload is followed by a pause of a second" test "$(grep -A1 '^api --method POST https://uploads' "$GH/log" | grep -c '^sleep 1$')" -eq 5
expect "the release is published" test "$(of "r['draft']")" = False
expect "it holds five assets" test "$(of "len(r['assets'])")" -eq 5
expect "every asset is read back before the release is published" test "$(sed -n '/--method PATCH/q; /^api -H/p' "$GH/log" | wc -l)" -eq 5
expect "the offer beside the files names that address" grep -qF "releases/download/9.9.9-1/<its SHA-256>" "$GH/blob-$(asset_id SOURCE-OFFER.md)"

publish
expect "a second run is refused" test "$rc" -ne 0
expect "and says why" says "published release"
expect "and changes nothing" test "$(changes)" -eq 0
publish --resume
expect "--resume does not touch a published release" test "$rc" -ne 0 -a "$(changes)" -eq 0

# ----- what else is refused --------------------------------------------------------------------
empty_repository
printf '{"tags": ["9.9.9-1"], "releases": [], "next": 1}' > "$GH/state.json"
publish
expect "a tag of that name is refused" test "$rc" -ne 0 -a "$(changes)" -eq 0

empty_repository
printf '{"tags": [], "releases": [{"id": 2, "tag_name": "9.9.9-1", "draft": true, "assets": []}], "next": 2}' > "$GH/state.json"
publish
expect "a draft of that name is refused without --resume" test "$rc" -ne 0 -a "$(changes)" -eq 0

empty_repository
publish --resume
expect "--resume without a draft is refused" test "$rc" -ne 0 -a "$(changes)" -eq 0

empty_repository
two='[{"id": 2, "tag_name": "9.9.9-1", "draft": true, "assets": []}, {"id": 3, "tag_name": "9.9.9-1", "draft": true, "assets": []}]'
printf '{"tags": [], "releases": %s, "next": 3}' "$two" > "$GH/state.json"
publish --resume
expect "two drafts of one name are for a person to sort out" test "$rc" -ne 0 -a "$(changes)" -eq 0

empty_repository
run env PATH="$T/bin:$PATH" "$REPO/openwrt/store.sh" publish "$T/store" owner/store 'a b'
expect "what is no tag name is refused" test "$rc" -eq 2 -a ! -s "$GH/log"
run env PATH="$T/bin:$PATH" "$REPO/openwrt/store.sh" publish "$T/store" store 9.9.9-1
expect "what is no OWNER/NAME is refused" test "$rc" -eq 2 -a ! -s "$GH/log"

empty_repository
touch "$GH/fail-listing"
publish
expect "releases that cannot be read are not taken for none" test "$rc" -ne 0 -a "$(changes)" -eq 0

empty_repository
# Changed bytes: only the check sees them; the index would list the file as it is.
cp "$T/store/$ONE" "$T/one.aside"
echo damaged >> "$T/store/$ONE"
publish
expect "a store directory that fails the check is not published" test "$rc" -ne 0 -a ! -s "$GH/log"
mv "$T/one.aside" "$T/store/$ONE"

# ----- the list of releases is behind ----------------------------------------------------------
empty_repository
echo 3 > "$GH/lag"
publish
expect "a draft the list shows late is found" test "$rc" -eq 0 -a "$(of "r['draft']")" = False

empty_repository
printf '{"tags": [], "releases": [{"id": 2, "tag_name": "9.9.9-1", "draft": true, "assets": [], "hidden": 1}], "next": 2}' > "$GH/state.json"
publish
expect "an earlier draft not yet listed when the run began stops it" test "$rc" -ne 0
expect "the run says that there are two" says "more than one release 9.9.9-1"
expect "nothing is uploaded or published" test -z "$(uploads)" -a "$(grep -c -- '--method PATCH' "$GH/log")" -eq 0

# The list is read at the start of a run, after the creation, and before the publication.
empty_repository
printf '{"tags": [], "releases": [{"id": 2, "tag_name": "9.9.9-1", "draft": true, "assets": [], "hidden": 2}], "next": 2}' > "$GH/state.json"
publish
expect "another draft that is listed only after the uploads stops the publication" test "$rc" -ne 0 -a "$(grep -c -- '--method PATCH' "$GH/log")" -eq 0

empty_repository
echo 1000 > "$GH/lag"
publish
expect "a draft the list never shows stops the run" test "$rc" -ne 0 -a -z "$(uploads)"
expect "and says that --resume goes on" says "--resume"

empty_repository
printf '{"tags": [], "releases": [{"id": 2, "tag_name": "9.9.9-1", "draft": false, "assets": [], "listed_as_draft": true}], "next": 2}' > "$GH/state.json"
publish --resume
expect "a published release the list still calls a draft is not touched" test "$rc" -ne 0 -a "$(changes)" -eq 0

# ----- stopped and continued -------------------------------------------------------------------
empty_repository
echo 2 > "$GH/fail-after-uploads"
publish
expect "a refusal of the host stops the run" test "$rc" -ne 0
expect "it says that --resume goes on" says "--resume"
expect "nothing is published" test "$(of "r['draft']")" = True
rm "$GH/fail-after-uploads"
publish --resume
expect "--resume goes on to the end" test "$rc" -eq 0 -a "$(of "r['draft']")" = False
expect "it uploads only what was not there, and the two files" test "$(uploads)" = "$(printf '%s' "$first" | cut -d' ' -f3) INDEX.tsv SOURCE-OFFER.md "

# A draft with one asset incomplete, one of other bytes, and the two named files of an earlier run.
draft_of_a_run() {
  empty_repository
  echo 4 > "$GH/fail-after-uploads"
  publish
  rm "$GH/fail-after-uploads"
}
draft_of_a_run
set_state "[a for a in s['releases'][0]['assets'] if a['name']=='$SDK'][0]['state']='starter'"
echo damaged >> "$GH/blob-$(asset_id "$IB")"
publish --resume
expect "--resume repairs a draft" test "$rc" -eq 0 -a "$(of "r['draft']")" = False
expect "it removes the incomplete asset and the wrong one, and remakes the index" test "$(grep -c -- '--method DELETE' "$GH/log")" -eq 3
expect "and uploads them again" test "$(uploads | wc -w)" -eq 4

draft_of_a_run
set_state "s['releases'][0]['assets'].append({'id': 99, 'name': 'something-else', 'state': 'uploaded'})"
publish --resume
expect "an asset nobody knows stops the run" test "$rc" -ne 0
expect "it is named" says "something-else"
expect "and nothing is removed or published" test "$(changes)" -eq 0

empty_repository
printf '%s' "$ONE" > "$GH/damage"
publish
expect "wrong bytes in the draft are not published" test "$rc" -ne 0 -a "$(of "r['draft']")" = True
expect "the run names them" says "wrong bytes in the draft: $ONE"
expect "no publication was asked for" test "$(grep -c -- '--method PATCH' "$GH/log")" -eq 0

empty_repository
printf '%s' "$IB" > "$GH/lose"
publish
expect "a draft that lacks a file after the uploads is not published" test "$rc" -ne 0 -a "$(grep -c -- '--method PATCH' "$GH/log")" -eq 0
expect "the run says so" says "does not hold exactly the files"

echo
if [ "$failures" -eq 0 ]; then echo "publish: every check passed"; else echo "publish: $failures checks FAILED"; exit 1; fi
