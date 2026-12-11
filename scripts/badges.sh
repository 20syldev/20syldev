#!/usr/bin/env bash
# Regenerates the README badges with the API (https://api.sylvain.sh/v6/badge) and saves them in assets/badges/,
# so GitHub serves local files and never calls the API when displaying the profile.
#
# Usage: scripts/badges.sh            regenerate every badge
#        scripts/badges.sh mail cv    regenerate only the named ones (file name without .svg)
#
# To change a label or add a badge, edit the BADGES list below, run the script and commit the result.
# Icons are the ones the API knows (see src/utils/icons.ts in the api repo).
# cv.svg is not generated: the API has no file-user icon, so it stays a hand-made SVG.

set -euo pipefail

API="${BADGE_API:-https://api.sylvain.sh/v6/badge}"
OUT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/assets/badges"

# Number shown in the technologies badge, update it when the list on the site grows
TECH_COUNT=66

# file | label | icon | gradient start | gradient end | size (xs 16px, sm 20px, md 24px) | trailing icon (optional)
BADGES=(
    "linkedin|LinkedIn|linkedin|#0a66c2|#08529c|md"
    "discord|Discord|discord|#5b5fe8|#4752c4|md"
    "mail|contact@sylvain.sh|mail|#566fe3|#4559c9|md"
    "sponsors|Sponsors|heart|#bf3989|#99286e|md"
    "tech.en|See the ${TECH_COUNT} technologies|wrench|#d9507a|#b83a64|sm|arrow-right"
    "tech.fr|Voir les ${TECH_COUNT} technologies|wrench|#d9507a|#b83a64|sm|arrow-right"
    "lang-en|English|globe|#566fe3|#3f55c4|xs"
    "lang-fr|Français|globe|#566fe3|#3f55c4|xs"
)

wanted=("$@")
status=0

# Refuse names that are not in the list, a typo would otherwise silently do nothing
for name in "${wanted[@]}"; do
    known=0
    for entry in "${BADGES[@]}"; do [ "${entry%%|*}" = "$name" ] && known=1; done
    if [ $known -eq 0 ]; then
        echo "Unknown badge: $name" >&2
        status=1
    fi
done
[ $status -eq 0 ] || exit $status

for entry in "${BADGES[@]}"; do
    IFS='|' read -r file label icon start end size trail <<<"$entry"

    if [ ${#wanted[@]} -gt 0 ] && [[ ! " ${wanted[*]} " =~ " ${file} " ]]; then
        continue
    fi

    args=(--data-urlencode "label=$label" --data-urlencode "icon=$icon" --data-urlencode "start=$start"
        --data-urlencode "end=$end" --data-urlencode "size=$size")
    [ -n "${trail:-}" ] && args+=(--data-urlencode "trail=$trail")

    tmp="$(mktemp)"
    if curl -fsS -G "$API" "${args[@]}" -o "$tmp" && head -c 4 "$tmp" | grep -q '<svg'; then
        mv "$tmp" "$OUT/$file.svg"
        echo "ok    $file.svg  ($label)"
    else
        rm -f "$tmp"
        echo "FAIL  $file.svg  ($label)" >&2
        status=1
    fi
done

exit $status
