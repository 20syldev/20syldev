#!/usr/bin/env bash

# Regenerate the README stat cards (github-stats-extended) as local SVGs in assets/stats/
# The numbers are a snapshot: run it again to refresh them, the stats workflow does it every week
#
# Usage: ./scripts/stats.sh [card...]
#
# Cards (file name without .svg, every card by default):
#   langs.<theme>          Top languages donut
#   stats.<lang>.<theme>   GitHub stats, <lang> is en or fr
#   <theme> is dark or light
#
# Each SVG loses its animations, gets its language colors replaced and, in French, its labels translated
#
# Examples:
#   ./scripts/stats.sh
#   ./scripts/stats.sh stats.fr.dark langs.light

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

info() { echo -e "${BLUE}[INFO]${NC} $1"; }
ok()   { echo -e "${GREEN}[ OK ]${NC} $1"; }
err()  { echo -e "${RED}[FAIL]${NC} $1"; }

# ─── Settings ───────────────────────────────────────────────────────

API="${STATS_API:-https://github-stats-extended.vercel.app/api}"
GH_USER="20syldev"
OUT_DIR="$(cd "$(dirname "$0")/.." && pwd)/assets/stats"
# The API is cached for days, URL by URL: a new value on each run gets fresh numbers in every card
RUN="$(date +%s)"

WIDTH=380
HEIGHT=383

SHOW="reviews,discussions_started,discussions_answered,prs_merged,prs_merged_percentage,prs_commented,prs_reviewed,issues_commented,contributions,all_time_contribs"

CARDS=(
    langs.dark stats.en.dark stats.fr.dark
    langs.light stats.en.light stats.fr.light
)

# Colors of a theme (without #) and its language palette, most used language first
theme() {
    case "$1" in
        dark)
            BG=151515
            BORDER=2c2c34
            TEXT=e6e6ea
            ICON=566fe3
            PALETTE=(566fe3 7c5ce0 a557d6 d9507a f0775e f2a65e d9c46a 7fcf94 4fb7c8 8c93b0)
            ;;
        light)
            BG=ffffff
            BORDER=d0d7de
            TEXT=24292f
            ICON=566fe3
            # A bit darker than the dark one to stay readable on white
            PALETTE=(566fe3 7c5ce0 a557d6 d9507a ee6a4c e8932f c9a822 4fb36f 2fa4b8 7c849e)
            ;;
    esac
}

# ─── Post-processing ────────────────────────────────────────────────

# Cards are drawn at once, nothing starts invisible
strip_animations() {
    sed -E -i 's/animation(-delay)?:[^;"]*;?//g; s/ style=""//g; /^\s*opacity:\s*0;\s*$/d' "$1"
    # Blank lines and trailing spaces left behind
    sed -E -i 's/[ \t]+$//; /^$/d' "$1"
}

# Replace the language colors of the donut and legend, in order of use
recolor() {
    local file="$1" color i=0

    # Through a token (@0@, @1@...) so a new color can never be replaced again by a later one
    for color in $(grep -oE 'stroke="#[0-9a-fA-F]{6}"' "$file" | grep -oE '#[0-9a-fA-F]{6}' \
        | grep -vi "#$BORDER" | awk '!seen[tolower($0)]++'); do
        sed -i "s/$color/@$i@/gI" "$file"
        i=$((i + 1))
    done
    for ((i = 0; i < ${#PALETTE[@]}; i++)); do
        sed -i "s/@$i@/#${PALETTE[$i]}/g" "$file"
    done
}

# Height of the card, the background follows with its 99%
set_height() {
    sed -E -i "s/^(\s+height=\")[0-9]+\"/\1$2\"/; s/^(\s+viewBox=\"0 0 [0-9]+) [0-9]+\"/\1 $2\"/" "$1"
}

translate_fr() {
    local file="$1" en fr

    while IFS='|' read -r en fr; do
        sed -i "s|>$en<|>$fr<|" "$file"
    done <<'EOF'
Total Stars Earned:|Étoiles reçues :
Total Contributions:|Contributions totales :
Total Commits:|Commits totaux :
Total PRs:|PR totales :
Total PRs Merged:|PR fusionnées :
Merged PRs Percentage:|Taux de PR fusionnées :
Total PRs Reviewed:|Total des PR relues :
Total Issues:|Issues totales :
Total Discussions Started:|Discussions démarrées :
Total Discussions Answered:|Discussions répondues :
PRs Commented:|PR commentées :
PRs Reviewed:|PR relues :
Issues Commented:|Issues commentées :
Contributed to (last year):|Contribué à (an dernier) :
Contributed to (all time):|Contribué à (total) :
EOF
}

# ─── Cards ──────────────────────────────────────────────────────────

# Download a card, then post-process it
build_card() {
    local card="$1"
    local kind="${card%%.*}" theme_name="${card##*.}"
    local lang="${card#*.}"
    lang="${lang%.*}"

    theme "$theme_name"

    local url="$API"
    local args=(
        --data-urlencode "username=$GH_USER"
        --data-urlencode "hide_title=true"
        --data-urlencode "bg_color=$BG"
        --data-urlencode "border_color=$BORDER"
        --data-urlencode "text_color=$TEXT"
        --data-urlencode "title_color=$TEXT"
        --data-urlencode "border_radius=20"
        --data-urlencode "card_width=$WIDTH"
        --data-urlencode "run=$RUN"
    )

    if [ "$kind" = "langs" ]; then
        url="$API/top-langs"
        args+=(--data-urlencode "layout=donut-vertical" --data-urlencode "langs_count=10")
    else
        args+=(
            --data-urlencode "hide_rank=true"
            --data-urlencode "show=$SHOW"
            --data-urlencode "show_icons=true"
            --data-urlencode "include_all_commits=true"
            --data-urlencode "icon_color=$ICON"
            --data-urlencode "text_bold=false"
            --data-urlencode "line_height=23"
        )
    fi

    local tmp
    tmp="$(mktemp)"

    if ! curl -fsS --max-time 60 --retry 2 -G "$url" "${args[@]}" -o "$tmp" \
        || ! grep -q '<svg' "$tmp" || grep -qi 'something went wrong' "$tmp"; then
        rm -f "$tmp"
        return 1
    fi

    strip_animations "$tmp"
    if [ "$kind" = "langs" ]; then
        set_height "$tmp" "$HEIGHT"
        recolor "$tmp"
    elif [ "$lang" = "fr" ]; then
        translate_fr "$tmp"
    fi

    mv "$tmp" "$OUT_DIR/$card.svg"
    chmod 644 "$OUT_DIR/$card.svg"
}

# ─── Main ───────────────────────────────────────────────────────────

wanted=("$@")

# A typo would otherwise silently do nothing
for name in "${wanted[@]}"; do
    if [[ ! " ${CARDS[*]} " == *" $name "* ]]; then
        err "Unknown card: $name (known: ${CARDS[*]})"
        exit 1
    fi
done
[ ${#wanted[@]} -gt 0 ] || wanted=("${CARDS[@]}")

failed=0
for card in "${wanted[@]}"; do
    info "Generating $card.svg"
    if build_card "$card"; then
        ok "$card.svg"
    else
        err "$card.svg"
        failed=1
    fi
done

exit $failed
