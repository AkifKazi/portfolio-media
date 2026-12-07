#!/usr/bin/env bash
# Compress a video for the portfolio, publish it to GitHub Pages and print the Notion embed URL.
#
#   ./add-video.sh <input-video> <slug> [--force] [--no-push]
#
#   <slug>      lowercase letters, numbers and dashes, e.g. rosatom-process
#   --force     replace an existing video with the same slug
#   --no-push   compress and commit only; don't push or wait for the site
#
# Works from anywhere: all paths are relative to this script's own folder.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"
# shellcheck source=config.sh
source "$ROOT/config.sh"

die() { echo "Error: $*" >&2; exit 1; }

# ---- arguments ---------------------------------------------------------------
FORCE=0; PUSH=1; ARGS=()
for a in "$@"; do
  case "$a" in
    --force) FORCE=1 ;;
    --no-push) PUSH=0 ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) ARGS+=("$a") ;;
  esac
done
[ ${#ARGS[@]} -eq 2 ] || die "usage: ./add-video.sh <input-video> <slug> [--force] [--no-push]"
INPUT="${ARGS[0]}"; SLUG="${ARGS[1]%.mp4}"
[ -f "$INPUT" ] || die "input file not found: $INPUT"
[[ "$SLUG" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || die "slug must be lowercase letters, numbers and dashes (got '$SLUG')"
for t in ffmpeg ffprobe git; do command -v "$t" >/dev/null || die "$t is not installed (brew install $t)"; done

OUT="videos/$SLUG.mp4"
POSTER="posters/$SLUG.jpg"
if [ -e "$OUT" ] && [ $FORCE -eq 0 ]; then
  die "$OUT already exists. Use a new slug, or --force to replace it (replaced videos can stay cached for ~10 min)."
fi
mkdir -p videos posters

# ---- compress (retry with higher CRF until under MAX_MB) ---------------------
# Fit the longest side within MAX_SIDE (no upscaling), cap fps at MAX_FPS.
SCALE="scale='if(gte(iw,ih),min(${MAX_SIDE},iw),-2)':'if(gte(iw,ih),-2,min(${MAX_SIDE},ih))'"
SRC_FPS=$(ffprobe -v error -select_streams v:0 -show_entries stream=avg_frame_rate -of csv=p=0 "$INPUT")
FPS_FILTER=""
if awk "BEGIN{split(\"$SRC_FPS\",f,\"/\"); r=(f[2]>0)?f[1]/f[2]:f[1]; exit !(r > $MAX_FPS + 0.5)}"; then
  FPS_FILTER="fps=${MAX_FPS},"
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
TMP="$WORK/out.mp4"
crf=$CRF
while :; do
  echo "Compressing at CRF $crf ..."
  ffmpeg -hide_banner -loglevel error -y -i "$INPUT" \
    -an -c:v libx264 -crf "$crf" -preset "$PRESET" -pix_fmt yuv420p -color_range tv \
    -vf "${FPS_FILTER}${SCALE}:out_range=tv,format=yuv420p" -movflags +faststart "$TMP"
  bytes=$(stat -f%z "$TMP" 2>/dev/null || stat -c%s "$TMP")
  mb=$(awk "BEGIN{printf \"%.2f\", $bytes/1048576}")
  if awk "BEGIN{exit !($bytes <= $MAX_MB*1048576)}"; then
    echo "  -> ${mb} MB (under ${MAX_MB} MB)"; break
  fi
  echo "  -> ${mb} MB, over ${MAX_MB} MB"
  crf=$((crf + 2))
  [ $crf -le "$MAX_CRF" ] || die "still over ${MAX_MB} MB at CRF $MAX_CRF. Trim the clip or lower MAX_SIDE in config.sh."
done
mv "$TMP" "$OUT"

# First frame as poster so the embed never shows an empty box while loading.
ffmpeg -hide_banner -loglevel error -y -i "$OUT" -frames:v 1 -q:v 4 "$POSTER"

# ---- work out the public URL from the git remote -----------------------------
site_url() {
  if [ -n "${PAGES_URL:-}" ]; then echo "${PAGES_URL%/}/"; return; fi
  local remote owner repo
  remote="$(git remote get-url origin 2>/dev/null)" || { echo "(no git remote yet)"; return; }
  remote="${remote%.git}"
  repo="${remote##*/}"; owner="${remote%/*}"; owner="${owner##*[:/]}"
  owner="$(echo "$owner" | tr '[:upper:]' '[:lower:]')"
  if [ "$(echo "$repo" | tr '[:upper:]' '[:lower:]')" = "$owner.github.io" ]; then
    echo "https://$owner.github.io/"
  else
    echo "https://$owner.github.io/$repo/"
  fi
}
BASE="$(site_url)"
EMBED="${BASE}?v=${SLUG}"
[ "$BASE" = "(no git remote yet)" ] && { [ $PUSH -eq 1 ] && die "no git remote 'origin' (see CLAUDE.md)"; EMBED="<site-url>/?v=${SLUG}"; }

# ---- commit / push -------------------------------------------------------------
git add "$OUT" "$POSTER"
if git diff --cached --quiet; then
  echo "Nothing changed in git (identical file)."
else
  git commit -q -m "Add video: $SLUG"
fi

if [ $PUSH -eq 1 ]; then
  git push -q origin HEAD
  echo "Pushed. Waiting for GitHub Pages to publish (usually under a minute) ..."
  ok=0
  for _ in $(seq 1 36); do
    code=$(curl -s -o /dev/null -w '%{http_code}' -I "${BASE}${OUT}?t=$(date +%s)" || true)
    if [ "$code" = "200" ]; then ok=1; break; fi
    sleep 5
  done
  [ $ok -eq 1 ] && echo "Live." || echo "Not live after 3 min. It usually appears shortly; check the repo's Actions tab."
fi

echo
echo "Notion embed URL (type /embed in Notion and paste):"
echo "$EMBED"
