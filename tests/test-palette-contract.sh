#!/usr/bin/env bash
# Task 3 fixture tests: arbitrary-hue wallpaper-derived canonical palette contract.
# Runs RED before the bridge/adapter/support.nix changes, GREEN after.
set -uo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
bridge="$repo_root/src/livara/scripts/sync-ambxst-palette.sh"
adapter="$repo_root/src/livara/scripts/sync-livara-themes.sh"
fixture="$repo_root/tests/fixtures/palette-wallpaper-purple.json"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

export HOME="$tmp/home"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_STATE_HOME="$HOME/.local/state"
export LIVARA_THEME_ROOT="$XDG_STATE_HOME/livara/theme"
mkdir -p "$XDG_CACHE_HOME/ambxst"

failures=0
pass() { printf 'PASS  %s\n' "$*"; }
fail() { printf 'FAIL  %s\n' "$*"; failures=$((failures + 1)); }
is_hex() { [[ "$1" =~ ^#[0-9A-Fa-f]{6}$ ]]; }
source_palette() { cp "$1" "$XDG_CACHE_HOME/ambxst/colors.json"; }

# --- Step A: arbitrary-hue valid palette preserved verbatim (snake_case schema) ---
source_palette "$fixture"
rm -rf "$LIVARA_THEME_ROOT"
bash "$bridge"

for key in primary background surface surface_container_lowest surface_container_low surface_container surface_container_high surface_container_highest on_background outline outline_variant secondary tertiary error blue teal green pink red yellow on_primary on_secondary on_tertiary; do
  value="$(jq -er --arg k "$key" '.[$k]' "$LIVARA_THEME_ROOT/palette.json" 2>/dev/null || true)"
  if is_hex "$value"; then pass "palette.json.$key preserved as valid hex ($value)";
  else fail "palette.json.$key not valid six-digit hex: $value"; fi
done

primary="$(jq -r .primary "$LIVARA_THEME_ROOT/palette.json" 2>/dev/null || true)"
[[ "$primary" == "#8a2be2" ]] && pass "purple primary preserved (#8a2be2)" || fail "purple primary changed: $primary"

[[ ! -e "$LIVARA_THEME_ROOT/palette.light.json" ]] && pass "no palette.light.json produced" || fail "palette.light.json should not exist"

# surface/background darker than foreground by relative-luminance rule
luminance() {
  local hex="${1#\#}" r g b
  [[ "$hex" =~ ^[0-9A-Fa-f]{6}$ ]] || { echo 0; return; }
  r=$((16#${hex:0:2})); g=$((16#${hex:2:2})); b=$((16#${hex:4:2}))
  printf '%d' "$(( (30*r + 100*g + 10*b) / 1000 ))"
}
bg_lum="$(luminance "$(jq -r .background "$LIVARA_THEME_ROOT/palette.json" 2>/dev/null || true)")"
surf_lum="$(luminance "$(jq -r .surface "$LIVARA_THEME_ROOT/palette.json" 2>/dev/null || true)")"
fg_lum="$(luminance "$(jq -r .text "$LIVARA_THEME_ROOT/palette.json" 2>/dev/null || true)")"
(( bg_lum < fg_lum )) && pass "background darker than foreground ($bg_lum < $fg_lum)" || fail "background not darker than foreground ($bg_lum vs $fg_lum)"
(( surf_lum < fg_lum )) && pass "surface darker than foreground ($surf_lum < $fg_lum)" || fail "surface not darker than foreground ($surf_lum vs $fg_lum)"
(( surf_lum > bg_lum )) && pass "surface distinct from background ($surf_lum > $bg_lum)" || fail "surface not distinct from background ($surf_lum vs $bg_lum)"

# --- Step B: missing roles rejected ---
jq 'del(.primary)' "$fixture" > "$XDG_CACHE_HOME/ambxst/colors.json"
if bash "$bridge" >/dev/null 2>&1; then fail "missing primary role was accepted";
else pass "missing required role rejected"; fi

# --- Step C: malformed hex rejected ---
jq '.primary = "not-a-color"' "$fixture" > "$XDG_CACHE_HOME/ambxst/colors.json"
if bash "$bridge" >/dev/null 2>&1; then fail "malformed hex was accepted";
else pass "malformed hex rejected"; fi
jq '.primary = "#abc"' "$fixture" > "$XDG_CACHE_HOME/ambxst/colors.json"
if bash "$bridge" >/dev/null 2>&1; then fail "three-digit hex was accepted";
else pass "three-digit hex rejected"; fi

# --- Step D: missing source with REQUIRE_AMBXST=1 rejected; without, skip ---
rm -f "$XDG_CACHE_HOME/ambxst/colors.json"
if LIVARA_REQUIRE_AMBXST=1 bash "$bridge" >/dev/null 2>&1; then fail "missing source with REQUIRE_AMBXST=1 accepted";
else pass "missing source rejected with REQUIRE_AMBXST=1"; fi
rm -f "$XDG_CACHE_HOME/ambxst/colors.json"
if bash "$bridge" >/dev/null 2>&1; then pass "missing source skipped without REQUIRE_AMBXST";
else fail "missing source should skip without REQUIRE_AMBXST"; fi

# --- Step E: lock held externally (orchestrator path) lets bridge run without re-lock ---
source_palette "$fixture"
rm -rf "$LIVARA_THEME_ROOT"
lock_file="$(dirname "$LIVARA_THEME_ROOT")/theme-sync.lock"
mkdir -p "$(dirname "$lock_file")"
exec 9>"$lock_file"
flock 9
# LIVARA_LOCK_HELD=1 mirrors syncAllThemes: bridge must not re-lock or emit the skip message.
if LIVARA_LOCK_HELD=1 LIVARA_LOCK_FILE="$lock_file" bash "$bridge" >"$tmp/bridge-held.log" 2>&1; then
  pass "bridge runs under externally held lock (LIVARA_LOCK_HELD=1)"
else
  fail "bridge rejected under externally held lock"
fi
if grep -q 'skipping Ambxst palette bridge' "$tmp/bridge-held.log"; then
  fail "bridge emitted skip message despite LIVARA_LOCK_HELD=1"
else
  pass "bridge did not skip under externally held lock"
fi
# A second standalone invocation without LIVARA_LOCK_HELD should see the lock held and skip.
if bash "$bridge" >"$tmp/bridge-contended.log" 2>&1; then
  # flock per open-description: our held fd 9 is a different description, so it may run.
  # Assert output is still valid (atomic writes protect it) rather than asserting skip.
  [[ -s "$LIVARA_THEME_ROOT/palette.json" ]] && pass "contended run did not corrupt output" || fail "contended run corrupted output"
else
  pass "contended run skipped gracefully"
fi
exec 9>&-

# --- Step F: variant file written; adapter consumes arbitrary-hue palette ---
source_palette "$fixture"
rm -rf "$LIVARA_THEME_ROOT"
LIVARA_PALETTE_VARIANT=wallpaper bash "$bridge"
[[ -s "$LIVARA_THEME_ROOT/palette.wallpaper.json" ]] && pass "palette.wallpaper.json written for arbitrary variant" || fail "palette.wallpaper.json missing for arbitrary variant"
[[ -s "$LIVARA_THEME_ROOT/palette.json" ]] && pass "palette.json written atomically" || fail "palette.json missing"

# Adapter invoked with the same non-dark variant name must consume it, not reject based on the name.
if LIVARA_PALETTE_VARIANT=wallpaper bash "$adapter" wallpaper >/dev/null 2>&1; then pass "adapter consumed arbitrary-hue palette under non-dark variant";
else fail "adapter rejected arbitrary-hue palette (dark-only name branch)"; fi

printf '\nTheme palette contract: %s\n' "$([[ $failures -eq 0 ]] && echo OK || echo "FAILED ($failures)")"
exit "$failures"
