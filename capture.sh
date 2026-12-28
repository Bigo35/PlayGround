#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "$0")" && pwd)}"
cd "$PROJECT_DIR"
: "${CAPTURE_URL:?CAPTURE_URL must be an exact browser URL}"
: "${CAPTURE_DIR:?CAPTURE_DIR must be an output directory}"
/usr/bin/time -p mkdir -p "$CAPTURE_DIR"
session="capture-$$"
cli=(playwright-cli -s="$session")
cleanup() {
  /usr/bin/time -p "${cli[@]}" close >/dev/null 2>&1 || true
}
trap cleanup EXIT
if ! /usr/bin/time -p "${cli[@]}" open "$CAPTURE_URL"; then
  echo 'Temporary browser or navigation failure while opening capture URL.' >&2
  exit 75
fi
/usr/bin/time -p sleep 6
render_result="$(/usr/bin/time -p playwright-cli --raw -s="$session" eval '() => { const c=document.querySelector("canvas"); return document.readyState === "complete" && !!c && c.width > 0 && c.height > 0 && c.getBoundingClientRect().width > 0 && !!document.querySelector(".hud") ? "RENDER_OK" : "RENDER_FAIL"; }' 2>/dev/null)" || { echo 'Browser evaluation failed; unable to verify the rendered page.' >&2; exit 75; }
if [[ "$render_result" != *RENDER_OK* ]]; then
  echo "Rendered-content check failed: $render_result" >&2
  exit 1
fi
if ! /usr/bin/time -p "${cli[@]}" resize 1280 800; then echo 'Temporary browser resize failure.' >&2; exit 75; fi
/usr/bin/time -p sleep 1
if ! /usr/bin/time -p "${cli[@]}" screenshot --filename="$CAPTURE_DIR/final-desktop.png" --type=png; then echo 'Temporary desktop screenshot failure.' >&2; exit 75; fi
/usr/bin/time -p test -s "$CAPTURE_DIR/final-desktop.png"
if ! /usr/bin/time -p "${cli[@]}" resize 390 844; then echo 'Temporary browser resize failure.' >&2; exit 75; fi
/usr/bin/time -p sleep 1
if ! /usr/bin/time -p "${cli[@]}" screenshot --filename="$CAPTURE_DIR/final-mobile.png" --type=png; then echo 'Temporary mobile screenshot failure.' >&2; exit 75; fi
/usr/bin/time -p test -s "$CAPTURE_DIR/final-mobile.png"
