#!/usr/bin/env bash
# Renders the profile banners (assets/banner.<lang>.png) from scripts/banner/banner.html with headless Chrome.
# The png is 2560x640 with transparent rounded corners, the same as the one GitHub displays.
#
# Usage: scripts/banner.sh          render every language
#        scripts/banner.sh en       render only one
#
# To change the texts, edit TITLE and SUBTITLE below. To change the layout, colours, handles or the
# contact pills, edit scripts/banner/banner.html (it is a plain SVG, open it in a browser to preview).
# Needs Chrome or Chromium (CHROME=/path/to/chrome to override) and network access for the Google font.

set -euo pipefail

# The texts hold "&amp;", which the replacement below must not expand
shopt -u patsub_replacement 2>/dev/null || true

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/scripts/banner"
CHROME="${CHROME:-google-chrome}"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/20syldev-banner"

declare -A TITLE=(
    [fr]="Salut, moi c'est Sylvain"
    [en]="Hi, I'm Sylvain"
)
declare -A SUBTITLE=(
    [fr]="Développeur Full Stack &amp; Web Designer"
    [en]="Full Stack Developer &amp; Web Designer"
)

langs=("$@")
[ ${#langs[@]} -gt 0 ] || langs=(fr en)

for lang in "${langs[@]}"; do
    if [ -z "${TITLE[$lang]:-}" ]; then
        echo "Unknown language: $lang (known: ${!TITLE[*]})" >&2
        exit 1
    fi
done

mkdir -p "$CACHE/profile" "$CACHE/page"
cp "$SRC/mark.png" "$CACHE/page/mark.png"

for lang in "${langs[@]}"; do
    html="$(<"$SRC/banner.html")"
    html="${html//\{\{TITLE\}\}/${TITLE[$lang]}}"
    html="${html//\{\{SUBTITLE\}\}/${SUBTITLE[$lang]}}"
    printf '%s\n' "$html" >"$CACHE/page/$lang.html"

    "$CHROME" --headless=new --no-sandbox --disable-gpu \
        --user-data-dir="$CACHE/profile" --hide-scrollbars \
        --default-background-color=00000000 --force-device-scale-factor=2 \
        --window-size=1280,320 --virtual-time-budget=8000 \
        --screenshot="$ROOT/assets/banner.$lang.png" "file://$CACHE/page/$lang.html" >/dev/null 2>&1

    echo "ok    assets/banner.$lang.png  (${TITLE[$lang]})"
done
