#!/usr/bin/env bash
# Application theme matrix test — Task 4 Step 1.
#
# Each row names: input format/path, output, owner, supported version scope,
# reload/restart action, and negative case. The test fails if a generated
# file lands outside the declared surface or if an inactive adapter is counted
# as applied. Variants are arbitrary wallpaper-derived names; there is no
# dark/light binary behavior.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
sync_script="$repo_root/src/livara/scripts/sync-livara-themes.sh"
fixture="$repo_root/tests/fixtures/palette-wallpaper-purple.json"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

export HOME="$tmp/home"
export XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state"
export XDG_CACHE_HOME="$tmp/cache"
export LIVARA_THEME_ROOT="$XDG_STATE_HOME/livara/theme"
export LIVARA_DEFAULT_PALETTE="$LIVARA_THEME_ROOT/bootstrap.json"
export LIVARA_LOCK_HELD=1
export LIVARA_FASTFETCH_CAT_PNG="$tmp/missing.png"
export LIVARA_HYDRA_FRIEND_CODE=""
export LIVARA_HYDRA_SCREENSHOT="$tmp/missing-screenshot.png"
export LIVARA_SHELL_NAME="Livara"

mkdir -p "$XDG_CACHE_HOME/ambxst"
mkdir -p "$LIVARA_THEME_ROOT"
# Feed the deterministic purple fixture to the bridge exactly as Ambxst would
# deliver it, so palette.wallpaper.json is produced in bridge-output format.
cp -f "$fixture" "$XDG_CACHE_HOME/ambxst/colors.json"
"$repo_root/src/livara/scripts/sync-ambxst-palette.sh" wallpaper >/dev/null 2>&1
# The adapter falls back to palette.json / bootstrap.json when a variant file
# is missing; provide both so the active surface is well defined.
cp -f "$LIVARA_THEME_ROOT/palette.wallpaper.json" "$LIVARA_THEME_ROOT/palette.json"
cat > "$LIVARA_THEME_ROOT/bootstrap.json" <<'EOF'
{"base":"#1a1a2e","surface":"#23233e","surfaceContainerLowest":"#161629","surfaceContainerLow":"#2a2a4a","surfaceContainer":"#35355e","surfaceContainerHigh":"#4a4a7a","surfaceContainerHighest":"#5f5f9e","overBackground":"#e0e0ff","overError":"#2a0000","outline":"#6a6a9a","outlineVariant":"#52527a","primary":"#8a2be2","primaryContainer":"#3a1a6a","secondary":"#55ccaa","secondaryContainer":"#225544","tertiary":"#ddaa55","tertiaryContainer":"#554422","error":"#ff3333","blue":"#5599ff","cyan":"#55dddd","green":"#55dd77","magenta":"#dd55dd","red":"#ff3333","yellow":"#dddd55","overPrimary":"#22000a","overSecondary":"#002211","overTertiary":"#221100"}
EOF
# Create the adapter-owned state roots the script checks for existence before
# writing into them.
mkdir -p \
  "$XDG_CONFIG_HOME/xournalpp" \
  "$XDG_CONFIG_HOME/com.github.johnfactotum.Foliate" \
  "$XDG_DATA_HOME/FreesmLauncher" \
  "$XDG_CONFIG_HOME/vesktop" \
  "$XDG_CONFIG_HOME/gtk-3.0" \
  "$XDG_CONFIG_HOME/gtk-4.0" \
  "$XDG_CONFIG_HOME/nvim/lua" \
  "$XDG_CONFIG_HOME/wezterm/colors" \
  "$XDG_CONFIG_HOME/btop/themes" \
  "$XDG_CONFIG_HOME/Antigravity IDE/User" \
  "$XDG_CONFIG_HOME/mozilla/firefox/default"

pass=0
fail=0
check() { # check <name> <cmd...>
  local name="$1"; shift
  if "$@"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL: $name" >&2
  fi
}
not_contains() { # not_contains <pattern> <file>
  ! grep -Eq -- "$1" "$2" >/dev/null 2>&1
}
not_file() { # not_file <path>
  test ! -e "$1"
}
not_applied() { # not_applied <json> <name>
  ! jq -e --arg name "$2" '.applications[] | select(.name == $name and .applied == true)' "$1" >/dev/null 2>&1
}

# --- Run the adapter once for the arbitrary wallpaper variant ---------------
set +e
bash "$sync_script" wallpaper >/tmp/adapter-run.log 2>&1
adapter_exit=$?
set -e
if [[ "$adapter_exit" -ne 0 ]]; then
  cat /tmp/adapter-run.log >&2
  echo "FAIL: adapter exited with $adapter_exit" >&2
  exit 1
fi

APPLED_JSON="$LIVARA_THEME_ROOT/applied-applications.json"

# --- GTK3 / GTK4 / libadwaita -----------------------------------------------
# Input: palette.wallpaper.json roles gtk_window_bg, text, primary, etc.
# Output: $XDG_CONFIG_HOME/gtk-3.0/gtk.css, gtk-4.0/gtk.css, settings.ini
# Owner: shell-conf adapter; applies to GTK3/GTK4 apps consuming gtk.css.
# Scope: GTK3/GTK4/libadwaita applications on the host.
# Reload: restart GTK applications; no logout required.
# Negative: no dark preference assertion leaks into the surface color output.
check "GTK3 gtk.css background uses surface role" \
  grep -q 'background-color: #23233e;' "$XDG_CONFIG_HOME/gtk-3.0/gtk.css"
check "GTK4 accent uses primary role (#8a2be2)" \
  grep -q -- '--accent-color: #8a2be2;' "$XDG_CONFIG_HOME/gtk-4.0/gtk.css"
check "GTK3 settings.ini enables dark preference for wallpaper theme" \
  grep -q 'gtk-application-prefer-dark-theme=1' "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
check "GTK4 settings.ini enables dark preference for wallpaper theme" \
  grep -q 'gtk-application-prefer-dark-theme=1' "$XDG_CONFIG_HOME/gtk-4.0/settings.ini"

# --- Firefox / Zen browser chrome -------------------------------------------
# Input: palette.wallpaper.json browser_* roles.
# Output: $LIVARA_THEME_ROOT/browser/firefox.css (profile-consumable).
# Owner: shell-conf adapter; imported by declarative profile module.
# Scope: Firefox and Zen browser userChrome surfaces.
# Reload: restart Zen/Firefox after enabling userChrome.css.
# Negative: no per-widget background: var() rule that breaks responsiveness.
check "Browser CSS declares livara accent from primary" \
  grep -q -- '--livara-accent: #8a2be2' "$LIVARA_THEME_ROOT/browser/firefox.css"
check "Browser CSS targets native Firefox chrome" \
  grep -q '#main-window' "$LIVARA_THEME_ROOT/browser/firefox.css"
check "Browser CSS targets native Zen chrome" \
  grep -q '#zen-browser-background' "$LIVARA_THEME_ROOT/browser/firefox.css"
check "Browser CSS has no per-widget background rule" \
  not_contains '^[[:space:]]+background: var\(--livara-surface\)' \
    "$LIVARA_THEME_ROOT/browser/firefox.css"
check "Browser userContent CSS generated for about pages and links" \
  grep -q -- '--in-content-link-color: var(--livara-link)' \
    "$XDG_CONFIG_HOME/mozilla/firefox/default/chrome/userContent.css"

check "Antigravity IDE theme extension generated" \
  test -s "$HOME/.antigravity-ide/extensions/livara.livara-dynamic-theme-1.0.0/themes/livara-dynamic-color-theme.json"
check "Antigravity IDE settings selects Livara Dynamic" \
  jq -e '.["workbench.colorTheme"] == "Livara Dynamic"' "$XDG_CONFIG_HOME/Antigravity IDE/User/settings.json" >/dev/null

# --- WezTerm ----------------------------------------------------------------
# Input: palette.wallpaper.json text, base, primary, surface1, red, etc.
# Output: $XDG_CONFIG_HOME/wezterm/colors/Livara.toml
# Owner: shell-conf adapter; watched by WezTerm Lua config.
# Scope: WezTerm terminal.
# Reload: automatically_reload_config handles reload.
check "WezTerm scheme file generated" \
  test -s "$XDG_CONFIG_HOME/wezterm/colors/Livara.toml"
check "WezTerm cursor border uses primary (#8a2be2)" \
  grep -q 'cursor_border = "#8a2be2"' "$XDG_CONFIG_HOME/wezterm/colors/Livara.toml"

# --- btop -------------------------------------------------------------------
# Input: palette.wallpaper.json base, text, primary, secondary, etc.
# Output: $XDG_CONFIG_HOME/btop/themes/Livara.theme + btop.conf selection.
# Owner: shell-conf adapter; SIGUSR2 reload when running.
# Scope: btop monitor.
# Reload: SIGUSR2 sent when btop is running.
check "btop theme file generated" \
  test -s "$XDG_CONFIG_HOME/btop/themes/Livara.theme"
check "btop mem_box uses secondary (#55ccaa)" \
  grep -q 'theme\[mem_box\]="#55ccaa"' "$XDG_CONFIG_HOME/btop/themes/Livara.theme"
check "btop config selects Livara theme" \
  grep -q 'color_theme = "Livara"' "$XDG_CONFIG_HOME/btop/btop.conf"

# --- Fastfetch --------------------------------------------------------------
# Input: palette.wallpaper.json primary + text.
# Output: $LIVARA_THEME_ROOT/fastfetch.jsonc + fastfetch-cat.png.
# Owner: shell-conf adapter; next invocation reads generated config.
# Scope: fastfetch CLI.
# Reload: next invocation reads the generated config.
check "Fastfetch JSONC generated" \
  test -s "$LIVARA_THEME_ROOT/fastfetch.jsonc"
check "Fastfetch keyColor uses primary (#8a2be2)" \
  jq -e '.modules[1].keyColor == "#8a2be2"' "$LIVARA_THEME_ROOT/fastfetch.jsonc" >/dev/null

# --- Neovim / NixVim --------------------------------------------------------
# Input: palette.wallpaper.json all roles as Lua table.
# Output: $XDG_CONFIG_HOME/nvim/lua/matugen_colors.lua
# Owner: shell-conf adapter; NixVim watches the palette file.
# Scope: Neovim/NixVim editor.
# Reload: palette file generated and watched by NixVim.
check "NixVim Lua palette generated" \
  test -s "$XDG_CONFIG_HOME/nvim/lua/matugen_colors.lua"
check "NixVim primary uses #8a2be2" \
  grep -q 'primary = "#8a2be2"' "$XDG_CONFIG_HOME/nvim/lua/matugen_colors.lua"

# --- Foliate ----------------------------------------------------------------
# Input: palette.wallpaper.json text, base, blue.
# Output: $XDG_CONFIG_HOME/com.github.johnfactotum.Foliate/themes/Livara.json
# Owner: shell-conf adapter; viewer.view.theme selected via dconf/keyfile.
# Scope: Foliate e-book reader (GTK4/libadwaita host UI + reader theme).
# Reload: native or sandbox GSettings selection verified.
check "Foliate theme JSON generated" \
  test -s "$XDG_CONFIG_HOME/com.github.johnfactotum.Foliate/themes/Livara.json"
check "Foliate dark bg uses base (#23233e)" \
  jq -e '.dark.bg == "#23233e"' "$XDG_CONFIG_HOME/com.github.johnfactotum.Foliate/themes/Livara.json" >/dev/null

# --- Freesm Launcher --------------------------------------------------------
# Input: palette.wallpaper.json qt_*, text, primary, overlay0, etc.
# Output: $XDG_DATA_HOME/FreesmLauncher/themes/livara/{theme.json,themeStyle.css}
#         + freesmlauncher.cfg ApplicationTheme=livara
# Owner: shell-conf adapter; config-file-owned ApplicationTheme selection.
# Scope: Freesm Launcher Qt application.
# Reload: ApplicationTheme selection verified (app restart).
check "Freesm theme.json generated" \
  test -s "$XDG_DATA_HOME/FreesmLauncher/themes/livara/theme.json"
check "Freesm ApplicationTheme selected" \
  grep -q '^ApplicationTheme=livara$' "$XDG_DATA_HOME/FreesmLauncher/freesmlauncher.cfg"

# --- Xournal++ --------------------------------------------------------------
# Input: palette.wallpaper.json surface roles + xournal_* roles.
# Output: $XDG_CONFIG_HOME/xournalpp/palettes/livara.gpl + settings.xml
#         (colorPalette in settings.xml). Canvas/page-template drawing colors
#         (backgroundColor, selectionBorderColor, pageTemplate) are owned by
#         xournal-conf versioned defaults, not the adapter.
# Owner: shell-conf runtime adapter converges explicit UI-owned properties;
#         xournal-conf owns versioned XML/toolbar/default palette defaults.
# Scope: Xournal++ UI (canvas, page template, drawing palette).
# Reload: restart Xournal++ after a palette change.
# Negative: application drawing roles (Primary, Secondary, Tertiary, Error,
#           Crust, Mantle) must not leak into the GIMP palette drawing colors.
check "Xournal++ palette GPL generated" \
  test -s "$XDG_CONFIG_HOME/xournalpp/palettes/livara.gpl"
check "Xournal++ palette named Livara" \
  grep -q '^Name: Livara$' "$XDG_CONFIG_HOME/xournalpp/palettes/livara.gpl"
check "Xournal++ palette excludes application roles" \
  not_contains '[[:space:]](Primary|Primary Container|Secondary|Tertiary|Error|Crust|Mantle)$' \
    "$XDG_CONFIG_HOME/xournalpp/palettes/livara.gpl"
check "Xournal++ settings references livara.gpl" \
  grep -q 'livara.gpl' "$XDG_CONFIG_HOME/xournalpp/settings.xml"

# --- Vesktop ----------------------------------------------------------------
# Input: palette.wallpaper.json surface/base/text/primary/etc roles.
# Output: $XDG_CONFIG_HOME/vesktop/themes/livara-midnight.theme.css +
#         settings/settings.json enabledThemes entry.
# Owner: shell-conf adapter; Vencord enabledThemes selection.
# Scope: Vesktop (Discord client) via Vencord custom CSS.
# Reload: restart Vesktop after external settings change.
check "Vesktop theme CSS generated" \
  test -s "$XDG_CONFIG_HOME/vesktop/themes/livara-midnight.theme.css"
check "Vesktop enabledThemes selects Livara" \
  jq -e '(.enabledThemes // []) | index("livara-midnight.theme.css") != null' \
    "$XDG_CONFIG_HOME/vesktop/settings/settings.json" >/dev/null

# --- Hydra Launcher ---------------------------------------------------------
# Input: palette.wallpaper.json base, surface0, surface1, text, etc.
# Output: $LIVARA_THEME_ROOT/hydra-export/themes/Livara-local/theme.css +
#         README.txt (official hydra-themes publication layout).
# Owner: shell-conf adapter generates the export; Hydra itself owns registration
#         and activation (LevelDB Appearance list).
# Scope: Hydra Launcher desktop application.
# Reload: Hydra's Appearance list is LevelDB-owned; use Create/Edit and paste
#         the generated CSS. Multi-window: reselect/reload documented.
# Negative: no user-content Home/Hydra theme dir is written; only the export
#         surface under $LIVARA_THEME_ROOT/hydra-export is touched.
check "Hydra export theme.css generated" \
  test -s "$LIVARA_THEME_ROOT/hydra-export/themes/Livara-local/theme.css"
check "Hydra export README documents activation" \
  grep -q 'Settings > Appearance' "$LIVARA_THEME_ROOT/hydra-export/themes/Livara-local/README.txt"
check "Hydra user theme dir not written by adapter" \
  not_file "$XDG_CONFIG_HOME/Hydra/themes/Livara-local/theme.css"

# --- KDE / Okular -----------------------------------------------------------
# Input: generated .colors file + kdeglobals ColorScheme selection.
# Output: $XDG_CONFIG_HOME/kdeglobals (ColorScheme key only).
# Owner: shell-conf adapter selects scheme; KDE/qt6ct own the .colors file.
# Scope: Qt6/KDE widgets and Okular UI (paper/document transforms separate).
# Reload: KDE color scheme selection verified.
# Negative: Okular document rendering is not claimed by this adapter.
if [[ -s "${XDG_DATA_HOME:-$HOME/.local/share}/color-schemes/DankMatugenDark.colors" ||
        -s "${XDG_DATA_HOME:-$HOME/.local/share}/color-schemes/DankMatugen.colors" ]]; then
  check "KDE kdeglobals ColorScheme selected" \
    grep -q '^ColorScheme=DankMatugen' "$XDG_CONFIG_HOME/kdeglobals" 2>/dev/null
fi

# --- Applied-contracts overview ---------------------------------------------
# Inactive/manual-only targets must not be counted as applied.
# Hydra Launcher is generated but not applied until the user creates the theme.
check "Hydra Launcher generated but not counted as applied" \
  not_applied "$APPLED_JSON" "Hydra Launcher"
check "KDE/Okular not counted as applied without .colors file" \
  not_applied "$APPLED_JSON" "KDE/Okular"

# --- AudioRelay (removal / no adapter) --------------------------------------
# Negative: AudioRelay has no adapter in sync-livara-themes.sh and generates
# no theme surface. The adapter must not reference AudioRelay paths.
check "Adapter does not reference AudioRelay" \
  not_contains 'audiorelay' "$sync_script"

# --- Arbitrary variant surface hygiene --------------------------------------
# Generated files must stay inside the declared surface: palette files under
# $LIVARA_THEME_ROOT, browser CSS under $LIVARA_THEME_ROOT/browser, etc.
check "palette.wallpaper.json written under theme root" \
  test -s "$LIVARA_THEME_ROOT/palette.wallpaper.json"
check "no palette.light.json produced for arbitrary variant" \
  not_file "$LIVARA_THEME_ROOT/palette.light.json"

printf '\n%s\n' "=== Application theme matrix: $pass passed, $fail failed ==="
if [[ "$fail" -gt 0 ]]; then
  exit 1
fi
printf '%s\n' 'application theme matrix passed'
