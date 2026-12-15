#!/bin/bash
#
# Verify that every CONFIG_* symbol requested in __current.config
# (the expanded target config) is present with the requested value in the
# generated .config. Obsolete symbols listed in CHECK_CONFIG_ALLOWLIST are
# skipped with an ALLOWED_MISSING note.
#
# Usage: ./check_config.sh [requested_cfg] [final_cfg]
#

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
XDIR=${XDIR:-$SCRIPT_DIR}

CFG_REQUESTED=${1:-$XDIR/__current.config}
CFG_FINAL=${2:-$XDIR/.config}
ALLOWLIST_RE=${CHECK_CONFIG_ALLOWLIST:-'DROPBEAR_ECC|LUCI_LANG_en'}

[ -f "$CFG_REQUESTED" ] || { echo "ERROR: '$CFG_REQUESTED' not found" >&2; exit 2; }
[ -f "$CFG_FINAL" ] || { echo "ERROR: '$CFG_FINAL' not found" >&2; exit 2; }

mkdir -p "$XDIR/logs"
OUT="$XDIR/logs/config_check.txt"
TMP=$( mktemp -d )

awk -F= '/^CONFIG_[A-Za-z0-9_]+=[ym]$/ { print $1" "$2 }' "$CFG_REQUESTED" | sort -u > "$TMP/requested"
awk -F= '/^CONFIG_[A-Za-z0-9_]+=[ym]$/ { print $1" "$2 }' "$CFG_FINAL" | sort -u > "$TMP/final"

total=0
missing=0
allowed=0
: > "$OUT"

while read -r sym val; do
	[ -n "$sym" ] || continue
	total=$(( total + 1 ))
	got=$( awk -v s="$sym" '$1 == s { print $2; exit }' "$TMP/final" )
	[ "$got" = "$val" ] && continue
	short=${sym#CONFIG_}
	if echo "$short" | grep -q -x -E "$ALLOWLIST_RE"; then
		echo "ALLOWED_MISSING $sym (requested=$val got=${got:-missing})" >> "$OUT"
		allowed=$(( allowed + 1 ))
	else
		echo "MISSING $sym (requested=$val got=${got:-missing})" >> "$OUT"
		missing=$(( missing + 1 ))
	fi
done < "$TMP/requested"

rm -rf "$TMP"

echo "Requested=$total Missing=$missing AllowedMissing=$allowed" | tee -a "$OUT"
if [ -s "$OUT" ]; then
	grep -E '^(MISSING|ALLOWED_MISSING) ' "$OUT" || true
fi

if [ "$missing" -ne 0 ]; then
	echo "ERROR: $missing requested config symbol(s) are missing in .config (see $OUT)" >&2
	exit 1
fi
exit 0
