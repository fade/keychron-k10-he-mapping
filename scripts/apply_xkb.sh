#!/bin/sh
# Apply to the current X11 session; re-run after the XKB map is reset.
set -eu
xkb_dir=$(CDPATH='' cd -- "$(dirname -- "$0")/../xkb/swap" && pwd)
tmp_map=$(mktemp)
trap 'rm -f "$tmp_map"' EXIT HUP INT TERM
setxkbmap -print | sed '/xkb_symbols/s/"\([^"]*\)"/"\1+keychron_swap(hyper)+keychron_swap(basic)"/' > "$tmp_map"
xkbcomp -w 0 -I"$xkb_dir" -I/usr/share/X11/xkb "$tmp_map" "$DISPLAY"
