#!/usr/bin/env bash
set -Eeuo pipefail

    XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
    XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
    XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
    THEME_DIR="${LIVARA_THEME_ROOT:-$XDG_STATE_HOME/livara/theme}"
    SHELL_NAME="${LIVARA_SHELL_NAME:-Livara}"
    LOG_DIR="$XDG_STATE_HOME/livara/logs"
    LOG_FILE="$LOG_DIR/theme-sync.log"
    FOLIATE_CONFIG_HOME="$XDG_CONFIG_HOME/com.github.johnfactotum.Foliate"
    FOLIATE_FLATPAK_HOME="$HOME/.var/app/com.github.johnfactotum.Foliate/config/com.github.johnfactotum.Foliate"
    VESKTOP_CONFIG_HOME="$XDG_CONFIG_HOME/vesktop"
    VESKTOP_FLATPAK_HOME="$HOME/.var/app/dev.vencord.Vesktop/config/vesktop"
    XOURNAL_PALETTE_NAME="livara.gpl"
    FASTFETCH_CAT_SOURCE="${LIVARA_FASTFETCH_CAT_PNG:-$HOME/.local/share/livara/assets/fastfetch-cat.png}"
    FASTFETCH_CAT_OUTPUT="$THEME_DIR/fastfetch-cat.png"
    FASTFETCH_CAT_STATE="$THEME_DIR/fastfetch-cat.state"
    HYDRA_THEME_NAME="${LIVARA_HYDRA_THEME_NAME:-Livara}"
    HYDRA_FRIEND_CODE="${LIVARA_HYDRA_FRIEND_CODE:-}"
    case "$HYDRA_THEME_NAME" in
      ""|*/*|*\\*) HYDRA_THEME_NAME="Livara" ;;
    esac
    [[ "$HYDRA_FRIEND_CODE" =~ ^[[:alnum:]]+$ ]] || HYDRA_FRIEND_CODE=""
    HYDRA_THEME_ID="$HYDRA_THEME_NAME-${HYDRA_FRIEND_CODE:-local}"
    HYDRA_USER_DATA_ROOT="${LIVARA_HYDRA_USER_DATA:-$XDG_CONFIG_HOME/Hydra}"
    HYDRA_THEME_DIR="$HYDRA_USER_DATA_ROOT/themes/$HYDRA_THEME_ID"
    HYDRA_THEME_EXPORT_DIR="$THEME_DIR/hydra-export/themes/$HYDRA_THEME_ID"
    HYDRA_SCREENSHOT_SOURCE="${LIVARA_HYDRA_SCREENSHOT:-}"
    HYDRA_SCREENSHOT="$HYDRA_THEME_DIR/screenshot.png"
    # Arbitrary wallpaper-derived variants are accepted by name; the bridge
    # already guards the variant name against path escape.
    PALETTE_VARIANT="${1:-wallpaper}"
    PALETTE_FILE="$THEME_DIR/palette.$PALETTE_VARIANT.json"
    BTOP_CONFIG="$XDG_CONFIG_HOME/btop/btop.conf"
    BTOP_THEME="$XDG_CONFIG_HOME/btop/themes/Livara.theme"
    WEZTERM_SCHEME="${LIVARA_WEZTERM_COLOR_SCHEME:-$SHELL_NAME}"
    WEZTERM_THEME="$XDG_CONFIG_HOME/wezterm/colors/$WEZTERM_SCHEME.toml"
    # NixVim/Home Manager exposes the generated Lua module under lua/.
    NVIM_THEME_PATH="$XDG_CONFIG_HOME/nvim/lua/matugen_colors.lua"
    FREESM_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/FreesmLauncher"
    FREESM_FLATPAK_HOME="$HOME/.var/app/org.freesmlauncher.FreesmLauncher/data/FreesmLauncher"
    LOCK_FILE="${LIVARA_LOCK_FILE:-$XDG_STATE_HOME/livara/theme-sync.lock}"
    if [[ "${LIVARA_LOCK_HELD:-0}" != 1 ]]; then
      mkdir -p "$(dirname "$LOCK_FILE")"
      exec 9>"$LOCK_FILE"
      if ! flock -n 9; then
        printf 'theme synchronization already running; skipping application adapters\n' >&2
        exit 0
      fi
    fi
    mkdir -p "$THEME_DIR" "$LOG_DIR"
    log() { printf '[%s] %s\n' "$(date --iso-8601=seconds)" "$*" | tee -a "$LOG_FILE"; }

    # The application adapters below consume each ecosystem's documented
    # format. The selected shell owns palette production; this adapter only
    # consumes the requested neutral variant and publishes projections.
    if [[ ! -s "$THEME_DIR/palette.json" ]]; then
      install -m 0644 "${LIVARA_DEFAULT_PALETTE:-$THEME_DIR/bootstrap.json}" "$THEME_DIR/palette.json"
      log "installed the emergency Livara fallback palette"
    fi
    if [[ ! -s "$PALETTE_FILE" ]]; then
      if [[ -s "$THEME_DIR/palette.json" ]]; then
        cp -f "$THEME_DIR/palette.json" "$PALETTE_FILE"
        log "palette.$PALETTE_VARIANT.json missing; using the active palette as an explicit fallback"
      else
        log "palette.$PALETTE_VARIANT.json and palette.json are missing"
        exit 1
      fi
    fi
    jq -e 'type == "object" and all(.[]; type == "string" and test("^#[0-9A-Fa-f]{6}$"))' "$PALETTE_FILE" >/dev/null || {
      log "palette.$PALETTE_VARIANT.json is invalid"
      exit 1
    }
    json_color() {
      local key="$1"
      local fallback="${2:-base}"
      local color
      if ! color="$(jq -er --arg key "$key" --arg fallback "$fallback" '.[$key] // .[$fallback] // .base // error("missing color")' "$PALETTE_FILE")"; then
        log "palette is missing required color role: $key"
        return 1
      fi
      if [[ "$color" =~ ^#[[:xdigit:]]{6}$ ]]; then
        printf '%s\n' "$color"
      else
        log "palette contains invalid color role: $key"
        return 1
      fi
      }

    sync_browser_theme() {
      local browser_css="$THEME_DIR/browser/firefox.css"
      local browser_content_css="$THEME_DIR/browser/firefox-content.css"
      local bg surface surface_hover surface_active accent accent_container secondary text muted border on_accent link link_hover link_visited err
      bg="$(json_color browser_chrome_bg base)"
      surface="$(json_color browser_surface surface0)"
      surface_hover="$(json_color browser_surface_raised surface1)"
      surface_active="$(json_color browser_surface_active surface2)"
      accent="$(json_color browser_accent primary)"
      accent_container="$(json_color browser_accent_container primary_container)"
      secondary="$(json_color secondary teal)"
      text="$(json_color browser_text text)"
      muted="$(json_color browser_muted subtext0)"
      border="$(json_color browser_border overlay0)"
      on_accent="$(json_color browser_on_accent on_primary)"
      link="$(json_color browser_link sapphire)"
      link_hover="$(json_color primary blue)"
      link_visited="$(json_color browser_link_visited mauve)"
      err="$(json_color error red)"
      write_atomic "$browser_css" <<EOF
:root {
  --livara-bg: $bg;
  --livara-surface: $surface;
  --livara-surface-hover: $surface_hover;
  --livara-surface-active: $surface_active;
  --livara-accent: $accent;
  --livara-accent-container: $accent_container;
  --livara-secondary: $secondary;
  --livara-text: $text;
  --livara-muted: $muted;
  --livara-border: $border;
  --livara-on-accent: $on_accent;
  --livara-link: $link;
  --livara-link-hover: $link_hover;
  --livara-link-visited: $link_visited;
  --livara-error: $err;
}

:root,
#main-window {
  --toolbar-bgcolor: var(--livara-bg) !important;
  --toolbar-background-color: var(--livara-bg) !important;
  --toolbar-color: var(--livara-text) !important;
  --toolbox-bgcolor: var(--livara-bg) !important;
  --toolbox-textcolor: var(--livara-text) !important;
  --toolbox-bgcolor-inactive: var(--livara-bg) !important;
  --toolbox-textcolor-inactive: var(--livara-muted) !important;
  --toolbar-field-background-color: var(--livara-surface) !important;
  --toolbar-field-color: var(--livara-text) !important;
  --toolbar-field-border-color: var(--livara-border) !important;
  --toolbar-field-focus-background-color: var(--livara-surface) !important;
  --toolbar-field-focus-color: var(--livara-text) !important;
  --toolbar-field-border-color-focus: var(--livara-accent) !important;
  --urlbar-box-bgcolor: var(--livara-surface-hover) !important;
  --urlbar-box-hover-bgcolor: var(--livara-surface-active) !important;
  --urlbar-box-active-bgcolor: var(--livara-accent-container) !important;
  --urlbar-box-focus-bgcolor: var(--livara-surface-hover) !important;
  --urlbar-box-text-color: var(--livara-text) !important;
  --autocomplete-popup-background: var(--livara-surface) !important;
  --autocomplete-popup-color: var(--livara-text) !important;
  --autocomplete-popup-highlight-background: var(--livara-accent-container) !important;
  --autocomplete-popup-highlight-color: var(--livara-on-accent) !important;
  --autocomplete-popup-separator-color: var(--livara-border) !important;
  --urlbarView-hover-background: var(--livara-surface-hover) !important;
  --urlbarView-highlight-background: var(--livara-accent-container) !important;
  --urlbarView-highlight-color: var(--livara-on-accent) !important;
  --tab-selected-bgcolor: var(--livara-accent-container) !important;
  --tab-selected-color: var(--livara-on-accent) !important;
  --tab-background-color-selected: var(--livara-accent-container) !important;
  --tab-background-color-hover: var(--livara-surface-hover) !important;
  --tab-hover-background-color: var(--livara-surface-hover) !important;
  --tab-text-color: var(--livara-text) !important;
  --tab-loading-fill: var(--livara-accent) !important;
  --tabpanel-background-color: var(--livara-bg) !important;
  --arrowpanel-background: var(--livara-surface) !important;
  --arrowpanel-color: var(--livara-text) !important;
  --arrowpanel-border-color: var(--livara-border) !important;
  --panel-background: var(--livara-surface) !important;
  --panel-color: var(--livara-text) !important;
  --panel-border-color: var(--livara-border) !important;
  --panel-separator-color: var(--livara-border) !important;
  --lwt-accent-color: var(--livara-bg) !important;
  --lwt-text-color: var(--livara-text) !important;
  --lwt-sidebar-background-color: var(--livara-bg) !important;
  --lwt-sidebar-text-color: var(--livara-text) !important;
  --sidebar-background-color: var(--livara-bg) !important;
  --sidebar-text-color: var(--livara-text) !important;
  --sidebar-border-color: var(--livara-border) !important;
  --chrome-content-separator-color: var(--livara-border) !important;
  --toolbarseparator-color: var(--livara-border) !important;
  --toolbarbutton-icon-fill: var(--livara-text) !important;
  --toolbarbutton-icon-fill-attention: var(--livara-accent) !important;
  --toolbarbutton-hover-background: var(--livara-surface-hover) !important;
  --toolbarbutton-active-background: var(--livara-surface-active) !important;
  --color-accent-primary: var(--livara-accent) !important;
  --color-accent-primary-hover: var(--livara-link-hover) !important;
  --color-accent-primary-active: var(--livara-accent-container) !important;
  --color-accent-primary-selected: var(--livara-accent) !important;
  --focus-outline-color: var(--livara-accent) !important;
  --link-color: var(--livara-link) !important;
  --link-color-hover: var(--livara-link-hover) !important;
  --link-color-active: var(--livara-accent) !important;
  --link-color-visited: var(--livara-link-visited) !important;
  --button-bgcolor: var(--livara-surface-hover) !important;
  --button-hover-bgcolor: var(--livara-surface-active) !important;
  --button-active-bgcolor: var(--livara-accent-container) !important;
  --button-color: var(--livara-text) !important;
  --button-primary-bgcolor: var(--livara-accent) !important;
  --button-primary-hover-bgcolor: var(--livara-link-hover) !important;
  --button-primary-active-bgcolor: var(--livara-accent-container) !important;
  --button-primary-color: var(--livara-on-accent) !important;
  --button-background-color: var(--livara-surface-hover) !important;
  --button-background-color-hover: var(--livara-surface-active) !important;
  --button-background-color-active: var(--livara-accent-container) !important;
  --button-text-color: var(--livara-text) !important;
  --button-background-color-primary: var(--livara-accent) !important;
  --button-background-color-primary-hover: var(--livara-link-hover) !important;
  --button-background-color-primary-active: var(--livara-accent-container) !important;
  --button-text-color-primary: var(--livara-on-accent) !important;
  --menu-background-color: var(--livara-surface) !important;
  --menu-color: var(--livara-text) !important;
  --menu-border-color: var(--livara-border) !important;
  --menuitem-hover-background-color: var(--livara-surface-hover) !important;
  --zen-primary-color: var(--livara-accent) !important;
  --zen-colors-primary: var(--livara-accent) !important;
  --zen-colors-secondary: var(--livara-surface) !important;
  --zen-colors-tertiary: var(--livara-bg) !important;
  --zen-colors-hover-bg: var(--livara-surface-hover) !important;
  --zen-colors-primary-foreground: var(--livara-on-accent) !important;
  --zen-colors-border: var(--livara-border) !important;
  --zen-colors-border-contrast: var(--livara-border) !important;
  --zen-colors-input-bg: var(--livara-surface) !important;
  --zen-main-browser-background: var(--livara-bg) !important;
  --zen-dialog-background: var(--livara-surface) !important;
  --zen-urlbar-background: var(--livara-surface) !important;
  --zen-branding-dark: var(--livara-bg) !important;
  --zen-sidebar-themed-icon-fill: var(--livara-text) !important;
}

@-moz-document url-prefix("chrome://browser/content/browser.xhtml") {
  #zen-browser-background,
  #zen-toolbar-background {
    --zen-main-browser-background: var(--livara-bg) !important;
    --zen-main-browser-background-toolbar: var(--livara-bg) !important;
    --zen-background-opacity: 1 !important;
  }

  #sidebar-box {
    border-inline-end: 1px solid var(--livara-border) !important;
  }
  #sidebar-header {
    border-bottom: 1px solid var(--livara-border) !important;
  }
  #zen-sidebar-splitter,
  #sidebar-splitter,
  .sidebar-splitter {
    background: transparent !important;
    border-inline-end: 1px solid var(--livara-border) !important;
  }

  #urlbar-input,
  .urlbar-input,
  .toolbarbutton-1,
  toolbarbutton,
  #identity-icon-label,
  #tracking-protection-icon-container {
    color: var(--livara-text) !important;
    fill: var(--livara-text) !important;
  }
  .tabbrowser-tab:not([selected="true"]) .tab-label,
  #statuspanel-label,
  #unified-extensions-button {
    color: var(--livara-muted) !important;
  }
  #urlbar[focused="true"] > #urlbar-background,
  #searchbar:focus-within {
    outline: 1px solid var(--livara-accent) !important;
  }
  #navigator-toolbox,
  #TabsToolbar,
  #nav-bar,
  #PersonalToolbar,
  #sidebar-box,
  #sidebar-header,
  findbar {
    background-color: var(--livara-bg) !important;
    background-image: none !important;
    color: var(--livara-text) !important;
  }
  #browser,
  #appcontent,
  #tabbrowser-tabpanels {
    background-color: var(--livara-bg) !important;
  }
  #urlbar-background,
  #searchbar {
    background-color: var(--livara-surface) !important;
    background-image: none !important;
    color: var(--livara-text) !important;
  }
  .urlbarView,
  .urlbarView-body-outer,
  .urlbarView-body-inner {
    background-color: var(--livara-surface) !important;
    color: var(--livara-text) !important;
    border-color: var(--livara-border) !important;
  }
  .urlbarView-row[selected] {
    background-color: var(--livara-accent-container) !important;
    color: var(--livara-on-accent) !important;
  }
  .urlbarView-row:not([selected]):hover {
    background-color: var(--livara-surface-hover) !important;
  }
  .urlbarView-url {
    color: var(--livara-link) !important;
  }
  .urlbarView-row[selected] .urlbarView-url,
  .urlbarView-row[selected] .urlbarView-title {
    color: var(--livara-on-accent) !important;
  }
  .urlbarView-action {
    color: var(--livara-secondary) !important;
  }
  menupopup,
  panel,
  .panel-subview-body {
    --panel-background: var(--livara-surface) !important;
    --panel-color: var(--livara-text) !important;
    --panel-border-color: var(--livara-border) !important;
    background-color: var(--livara-surface) !important;
    color: var(--livara-text) !important;
    border-color: var(--livara-border) !important;
  }
  menuitem:hover,
  menu:hover,
  menuitem[_moz-menuactive="true"],
  menu[_moz-menuactive="true"] {
    background-color: var(--livara-surface-hover) !important;
    color: var(--livara-text) !important;
  }
  a,
  .text-link {
    color: var(--livara-link) !important;
  }
  a:hover,
  .text-link:hover {
    color: var(--livara-link-hover) !important;
  }
  .tab-background[selected="true"] {
    background-color: var(--livara-accent-container) !important;
    background-image: none !important;
  }
  .tabbrowser-tab[selected="true"] .tab-label {
    color: var(--livara-on-accent) !important;
  }
  .tabbrowser-tab:hover .tab-background:not([selected="true"]) {
    background-color: var(--livara-surface-hover) !important;
  }
}
EOF

      write_atomic "$browser_content_css" <<EOF
:root {
  --livara-bg: $bg;
  --livara-surface: $surface;
  --livara-surface-hover: $surface_hover;
  --livara-surface-active: $surface_active;
  --livara-accent: $accent;
  --livara-accent-container: $accent_container;
  --livara-secondary: $secondary;
  --livara-text: $text;
  --livara-muted: $muted;
  --livara-border: $border;
  --livara-on-accent: $on_accent;
  --livara-link: $link;
  --livara-link-hover: $link_hover;
  --livara-link-visited: $link_visited;
  --livara-error: $err;
}

@-moz-document url-prefix("about:"), url-prefix("moz-extension:") {
  :root,
  :host {
    --background-color-canvas: var(--livara-bg) !important;
    --background-color-box: var(--livara-surface) !important;
    --background-color-box-info: var(--livara-surface-hover) !important;
    --background-color-list-item-hover: var(--livara-surface-hover) !important;
    --text-color: var(--livara-text) !important;
    --text-color-deemphasized: var(--livara-muted) !important;
    --border-color: var(--livara-border) !important;
    --border-color-interactive: var(--livara-border) !important;
    --border-color-selected: var(--livara-accent) !important;
    --color-accent-primary: var(--livara-accent) !important;
    --color-accent-primary-hover: var(--livara-link-hover) !important;
    --color-accent-primary-active: var(--livara-accent-container) !important;
    --focus-outline-color: var(--livara-accent) !important;
    --link-color: var(--livara-link) !important;
    --link-color-hover: var(--livara-link-hover) !important;
    --link-color-active: var(--livara-accent) !important;
    --link-color-visited: var(--livara-link-visited) !important;
    --button-background-color: var(--livara-surface-hover) !important;
    --button-background-color-hover: var(--livara-surface-active) !important;
    --button-text-color: var(--livara-text) !important;
    --button-background-color-primary: var(--livara-accent) !important;
    --button-background-color-primary-hover: var(--livara-link-hover) !important;
    --button-text-color-primary: var(--livara-on-accent) !important;
    --in-content-page-background: var(--livara-bg) !important;
    --in-content-page-color: var(--livara-text) !important;
    --in-content-box-background: var(--livara-surface) !important;
    --in-content-box-background-odd: var(--livara-surface-hover) !important;
    --in-content-box-border-color: var(--livara-border) !important;
    --in-content-table-background: var(--livara-surface) !important;
    --in-content-table-border-color: var(--livara-border) !important;
    --in-content-button-background: var(--livara-surface-hover) !important;
    --in-content-button-background-hover: var(--livara-surface-active) !important;
    --in-content-button-background-active: var(--livara-accent-container) !important;
    --in-content-button-text-color: var(--livara-text) !important;
    --in-content-primary-button-background: var(--livara-accent) !important;
    --in-content-primary-button-background-hover: var(--livara-link-hover) !important;
    --in-content-primary-button-background-active: var(--livara-accent-container) !important;
    --in-content-primary-button-text-color: var(--livara-on-accent) !important;
    --in-content-link-color: var(--livara-link) !important;
    --in-content-link-color-hover: var(--livara-link-hover) !important;
    --in-content-link-color-active: var(--livara-accent) !important;
    --in-content-link-color-visited: var(--livara-link-visited) !important;
    --in-content-accent-color: var(--livara-accent) !important;
    --in-content-focus-outline-color: var(--livara-accent) !important;
    --in-content-item-hover: var(--livara-surface-hover) !important;
    --in-content-item-selected: var(--livara-accent-container) !important;
    --newtab-background-color: var(--livara-bg) !important;
    --newtab-background-color-secondary: var(--livara-surface) !important;
    --newtab-text-primary-color: var(--livara-text) !important;
    --newtab-text-secondary-color: var(--livara-muted) !important;
    --newtab-primary-action-background: var(--livara-accent) !important;
    --newtab-element-hover-color: var(--livara-surface-hover) !important;
    --newtab-border-color: var(--livara-border) !important;
  }

  html,
  body {
    background-color: var(--livara-bg) !important;
    color: var(--livara-text) !important;
  }

  a,
  a:link,
  .text-link {
    color: var(--livara-link) !important;
  }

  a:visited {
    color: var(--livara-link-visited) !important;
  }

  a:hover,
  a:active,
  .text-link:hover {
    color: var(--livara-link-hover) !important;
  }

  ::selection {
    background-color: var(--livara-accent) !important;
    color: var(--livara-on-accent) !important;
  }
}

@-moz-document url-prefix("http://"), url-prefix("https://") {
  ::selection {
    background-color: var(--livara-accent) !important;
    color: var(--livara-on-accent) !important;
  }
}
EOF
      local profile_chrome
      for profile_chrome in \
        "$XDG_CONFIG_HOME/mozilla/firefox/default/chrome" \
        "$XDG_CONFIG_HOME/zen/personal/chrome" \
        "$HOME/.zen/personal/chrome"; do
        if [[ -d "$(dirname "$profile_chrome")" ]]; then
          write_atomic "$profile_chrome/userChrome.css" < "$browser_css"
          write_atomic "$profile_chrome/userContent.css" < "$browser_content_css"
          rm -f "$profile_chrome/livara-firefox.css"
        fi
      done
    }
    sync_nvim_palette() {
      local tmp
      tmp="$(mktemp)"
      jq -r 'to_entries | map("  " + .key + " = " + (.value | @json) + ",") | "return {\n" + join("\n") + "\n}\n"' \
        "$PALETTE_FILE" > "$tmp"
      write_atomic "$NVIM_THEME_PATH" < "$tmp"
      rm -f "$tmp"
    }

    hex_to_rgb() {
      local hex="${1#\#}"
      [[ "${#hex}" == 6 ]] || hex=000000
      printf '%d %d %d' "0x${hex:0:2}" "0x${hex:2:2}" "0x${hex:4:2}"
    }

    hex_to_argb_decimal() {
      local hex="${1#\#}"
      [[ "${#hex}" == 6 ]] || hex=000000
      printf '%u' "$((16#FF${hex}))"
    }

    write_atomic() {
      local target="$1"
      local target_dir tmp
      target_dir="$(dirname "$target")"
      mkdir -p "$target_dir"
      tmp="$(mktemp "$target_dir/.livara-theme.XXXXXX")"
      cat > "$tmp"
      chmod 0644 "$tmp"
      mv -f -- "$tmp" "$target"
      }

    sync_gtk_theme() {
      local bg view card pop fg muted border primary on_primary err on_err green yellow
      bg="$(json_color gtk_window_bg base)"
      view="$(json_color gtk_view_bg surface0)"
      card="$(json_color gtk_card_bg surface1)"
      pop="$(json_color gtk_popover_bg surface1)"
      fg="$(json_color text)"
      muted="$(json_color subtext0)"
      border="$(json_color overlay0)"
      primary="$(json_color primary)"
      on_primary="$(json_color on_primary)"
      err="$(json_color error red)"
      on_err="$(json_color on_error)"
      green="$(json_color green primary)"
      yellow="$(json_color yellow primary)"
      write_atomic "$XDG_CONFIG_HOME/gtk-3.0/gtk.css" <<EOF
window, dialog, messagedialog, .background {
  background-color: $bg;
  color: $fg;
}
headerbar, .titlebar, menubar, toolbar {
  background-image: none;
  background-color: $view;
  color: $fg;
  border-color: $border;
  box-shadow: none;
}
.sidebar, .sidebar:backdrop, placessidebar,
.navigation-sidebar, .navigation-sidebar:backdrop {
  background-color: $bg;
  color: $fg;
}
.view, .view:backdrop, treeview, textview, notebook, notebook > stack, scrolledwindow, paned, box {
  background-color: $view;
  color: $fg;
}
paned > separator, separator {
  background-color: $border;
  color: $border;
}
menu, .menu, .context-menu, popover, popover.background {
  background-image: none;
  background-color: $pop;
  color: $fg;
  border: 1px solid $border;
}
menuitem, modelbutton {
  background-color: transparent;
  color: $fg;
}
menuitem:hover, modelbutton:hover {
  background-color: $card;
  color: $fg;
}
notebook tab {
  background-image: none;
  background-color: $bg;
  color: $muted;
}
notebook tab:checked {
  background-color: $view;
  color: $fg;
}
button, combobox button {
  background-image: none;
  background-color: $view;
  color: $fg;
  border-color: $border;
  box-shadow: none;
}
button:hover, combobox button:hover {
  background-image: none;
  background-color: $card;
  color: $fg;
}
button:checked, toolbar button:checked, button:active {
  background-image: none;
  background-color: $primary;
  color: $on_primary;
  border-color: $primary;
}
toolbar button {
  background-color: transparent;
  color: $fg;
  border-color: transparent;
}
toolbar button:hover {
  background-color: $card;
  color: $fg;
}
button.suggested-action {
  background-image: none;
  background-color: $primary;
  color: $on_primary;
  border-color: $primary;
}
button.destructive-action {
  background-image: none;
  background-color: $err;
  color: $on_err;
  border-color: $err;
}
entry, spinbutton, spinbutton entry {
  background-image: none;
  background-color: $view;
  color: $fg;
  border-color: $border;
  caret-color: $primary;
}
scrollbar slider {
  background-color: $border;
}
scrollbar slider:hover {
  background-color: $primary;
}
scale highlight {
  background-color: $primary;
}
checkbutton check:checked, radiobutton radio:checked {
  background-color: $primary;
  color: $on_primary;
  border-color: $primary;
}
tooltip, tooltip.background {
  background-color: $pop;
  color: $fg;
  border: 1px solid $border;
}
*:selected {
  background-color: $primary;
  color: $on_primary;
}
EOF
      write_atomic "$XDG_CONFIG_HOME/gtk-4.0/gtk.css" <<EOF
:root {
  --window-bg-color: $bg;
  --window-fg-color: $fg;
  --view-bg-color: $view;
  --view-fg-color: $fg;
  --headerbar-bg-color: $view;
  --headerbar-fg-color: $fg;
  --headerbar-border-color: $border;
  --sidebar-bg-color: $view;
  --sidebar-fg-color: $fg;
  --sidebar-border-color: $border;
  --card-bg-color: $card;
  --card-fg-color: $fg;
  --popover-bg-color: $pop;
  --popover-fg-color: $fg;
  --dialog-bg-color: $pop;
  --dialog-fg-color: $fg;
  --accent-bg-color: $primary;
  --accent-fg-color: $on_primary;
  --accent-color: $primary;
  --destructive-bg-color: $err;
  --destructive-fg-color: $on_err;
  --destructive-color: $err;
  --success-bg-color: $green;
  --success-fg-color: $bg;
  --success-color: $green;
  --warning-bg-color: $yellow;
  --warning-fg-color: $bg;
  --warning-color: $yellow;
  --error-bg-color: $err;
  --error-fg-color: $on_err;
  --error-color: $err;
}
.navigation-sidebar, .navigation-sidebar:backdrop {
  background-color: var(--sidebar-bg-color);
  color: var(--sidebar-fg-color);
}
EOF
      local prefer_dark=1
      [[ "$PALETTE_VARIANT" == "light" ]] && prefer_dark=0
      write_atomic "$XDG_CONFIG_HOME/gtk-3.0/settings.ini" <<EOF
[Settings]
gtk-theme-name=Adwaita
gtk-icon-theme-name=Livara-Kora
gtk-application-prefer-dark-theme=$prefer_dark
EOF
      write_atomic "$XDG_CONFIG_HOME/gtk-4.0/settings.ini" <<EOF
[Settings]
gtk-theme-name=Adwaita
gtk-icon-theme-name=Livara-Kora
gtk-application-prefer-dark-theme=$prefer_dark
EOF
      systemctl --user try-restart polkit-gnome-authentication-agent-1.service >/dev/null 2>&1 || true
      log "GTK3/GTK4 native CSS and preference files synchronized for $PALETTE_VARIANT mode"
    }

    sync_antigravity_theme() {
      local settings_file="$XDG_CONFIG_HOME/Antigravity IDE/User/settings.json"
      local ext_root="$HOME/.antigravity-ide/extensions"
      local ext_dir="$ext_root/livara.livara-dynamic-theme-1.0.0"
      local ext_manifest="$ext_dir/package.json"
      local ext_theme="$ext_dir/themes/livara-dynamic-color-theme.json"
      local ext_registry="$ext_root/extensions.json"
      local settings_dir tmp theme_tmp reg_tmp
      local bg mantle crust surface0 surface1 surface2 fg muted overlay0 overlay1 primary on_primary secondary on_secondary tertiary err blue sapphire teal green yellow peach mauve pink red
      bg="$(json_color base)"
      mantle="$(json_color mantle base)"
      crust="$(json_color crust mantle)"
      surface0="$(json_color surface0)"
      surface1="$(json_color surface1)"
      surface2="$(json_color surface2 surface1)"
      fg="$(json_color text)"
      muted="$(json_color subtext0)"
      overlay0="$(json_color overlay0)"
      overlay1="$(json_color overlay1 overlay0)"
      primary="$(json_color primary)"
      on_primary="$(json_color on_primary)"
      secondary="$(json_color secondary primary)"
      on_secondary="$(json_color on_secondary on_primary)"
      tertiary="$(json_color tertiary secondary)"
      err="$(json_color error red)"
      blue="$(json_color blue primary)"
      sapphire="$(json_color sapphire blue)"
      teal="$(json_color teal secondary)"
      green="$(json_color green secondary)"
      yellow="$(json_color yellow tertiary)"
      peach="$(json_color peach yellow)"
      mauve="$(json_color mauve tertiary)"
      pink="$(json_color pink mauve)"
      red="$(json_color red error)"

      write_atomic "$ext_manifest" <<EOF
{
  "name": "livara-dynamic-theme",
  "displayName": "Livara Dynamic",
  "description": "Dynamic theme generated from the active Ambxst palette",
  "version": "1.0.0",
  "publisher": "livara",
  "engines": {
    "vscode": "*"
  },
  "categories": [
    "Themes"
  ],
  "contributes": {
    "themes": [
      {
        "id": "Livara Dynamic",
        "label": "Livara Dynamic",
        "uiTheme": "vs-dark",
        "path": "./themes/livara-dynamic-color-theme.json"
      }
    ]
  }
}
EOF

      theme_tmp="$(mktemp)"
      jq -n \
        --arg bg "$bg" \
        --arg mantle "$mantle" \
        --arg crust "$crust" \
        --arg surface0 "$surface0" \
        --arg surface1 "$surface1" \
        --arg surface2 "$surface2" \
        --arg fg "$fg" \
        --arg muted "$muted" \
        --arg overlay0 "$overlay0" \
        --arg overlay1 "$overlay1" \
        --arg primary "$primary" \
        --arg on_primary "$on_primary" \
        --arg secondary "$secondary" \
        --arg on_secondary "$on_secondary" \
        --arg tertiary "$tertiary" \
        --arg err "$err" \
        --arg blue "$blue" \
        --arg sapphire "$sapphire" \
        --arg teal "$teal" \
        --arg green "$green" \
        --arg yellow "$yellow" \
        --arg peach "$peach" \
        --arg mauve "$mauve" \
        --arg pink "$pink" \
        --arg red "$red" \
        '{
          name: "Livara Dynamic",
          type: "dark",
          semanticHighlighting: true,
          colors: {
            "foreground": $fg,
            "descriptionForeground": $muted,
            "disabledForeground": $overlay1,
            "focusBorder": $primary,
            "errorForeground": $err,
            "icon.foreground": $fg,
            "selection.background": ($primary + "44"),
            "widget.border": $overlay0,
            "widget.shadow": ($crust + "88"),
            "sash.hoverBorder": $primary,
            "textLink.foreground": $sapphire,
            "textLink.activeForeground": $primary,
            "textPreformat.foreground": $tertiary,
            "textBlockQuote.background": $surface0,
            "textBlockQuote.border": $primary,
            "button.background": $primary,
            "button.foreground": $on_primary,
            "button.hoverBackground": $sapphire,
            "button.secondaryBackground": $surface1,
            "button.secondaryForeground": $fg,
            "button.secondaryHoverBackground": $surface2,
            "badge.background": $primary,
            "badge.foreground": $on_primary,
            "progressBar.background": $primary,
            "input.background": $mantle,
            "input.foreground": $fg,
            "input.border": $overlay0,
            "input.placeholderForeground": $muted,
            "inputOption.activeBackground": ($primary + "33"),
            "inputOption.activeBorder": $primary,
            "inputOption.activeForeground": $fg,
            "dropdown.background": $surface0,
            "dropdown.listBackground": $surface0,
            "dropdown.foreground": $fg,
            "dropdown.border": $overlay0,
            "scrollbarSlider.background": ($overlay0 + "55"),
            "scrollbarSlider.hoverBackground": ($overlay1 + "88"),
            "scrollbarSlider.activeBackground": ($primary + "aa"),
            "activityBar.background": $mantle,
            "activityBar.foreground": $primary,
            "activityBar.inactiveForeground": $muted,
            "activityBar.border": $overlay0,
            "activityBar.activeBorder": $primary,
            "activityBarBadge.background": $primary,
            "activityBarBadge.foreground": $on_primary,
            "sideBar.background": $surface0,
            "sideBar.foreground": $fg,
            "sideBar.border": $overlay0,
            "sideBarTitle.foreground": $primary,
            "sideBarSectionHeader.background": $mantle,
            "sideBarSectionHeader.foreground": $fg,
            "sideBarSectionHeader.border": $overlay0,
            "list.activeSelectionBackground": $surface1,
            "list.activeSelectionForeground": $fg,
            "list.inactiveSelectionBackground": $surface1,
            "list.inactiveSelectionForeground": $fg,
            "list.focusBackground": $surface2,
            "list.focusForeground": $fg,
            "list.hoverBackground": $surface1,
            "list.hoverForeground": $fg,
            "list.highlightForeground": $primary,
            "list.errorForeground": $err,
            "list.warningForeground": $yellow,
            "titleBar.activeBackground": $mantle,
            "titleBar.activeForeground": $fg,
            "titleBar.inactiveBackground": $crust,
            "titleBar.inactiveForeground": $muted,
            "titleBar.border": $overlay0,
            "menubar.selectionBackground": $surface1,
            "menubar.selectionForeground": $fg,
            "menu.background": $surface0,
            "menu.foreground": $fg,
            "menu.selectionBackground": $surface1,
            "menu.selectionForeground": $fg,
            "menu.separatorBackground": $overlay0,
            "menu.border": $overlay0,
            "editor.background": $bg,
            "editor.foreground": $fg,
            "editor.lineHighlightBackground": ($surface0 + "aa"),
            "editor.selectionBackground": ($primary + "38"),
            "editor.inactiveSelectionBackground": ($surface2 + "66"),
            "editor.findMatchBackground": ($secondary + "44"),
            "editor.findMatchHighlightBackground": ($tertiary + "33"),
            "editorLineNumber.foreground": $overlay1,
            "editorLineNumber.activeForeground": $primary,
            "editorCursor.foreground": $primary,
            "editorWhitespace.foreground": $overlay0,
            "editorIndentGuide.background1": ($overlay0 + "55"),
            "editorIndentGuide.activeBackground1": $primary,
            "editorGutter.background": $bg,
            "editorGutter.addedBackground": $green,
            "editorGutter.modifiedBackground": $sapphire,
            "editorGutter.deletedBackground": $red,
            "editorWidget.background": $surface0,
            "editorWidget.foreground": $fg,
            "editorWidget.border": $overlay0,
            "editorSuggestWidget.background": $surface0,
            "editorSuggestWidget.border": $overlay0,
            "editorSuggestWidget.foreground": $fg,
            "editorSuggestWidget.selectedBackground": $surface1,
            "editorSuggestWidget.highlightForeground": $primary,
            "editorHoverWidget.background": $surface0,
            "editorHoverWidget.border": $overlay0,
            "editorBracketHighlight.foreground1": $primary,
            "editorBracketHighlight.foreground2": $secondary,
            "editorBracketHighlight.foreground3": $tertiary,
            "editorBracketHighlight.foreground4": $sapphire,
            "editorBracketHighlight.foreground5": $green,
            "editorBracketHighlight.foreground6": $yellow,
            "editorGroupHeader.tabsBackground": $mantle,
            "editorGroupHeader.tabsBorder": $overlay0,
            "editorGroup.border": $overlay0,
            "tab.activeBackground": $bg,
            "tab.activeForeground": $fg,
            "tab.activeBorderTop": $primary,
            "tab.inactiveBackground": $mantle,
            "tab.inactiveForeground": $muted,
            "tab.hoverBackground": $surface0,
            "tab.border": $overlay0,
            "breadcrumb.background": $bg,
            "breadcrumb.foreground": $muted,
            "breadcrumb.focusForeground": $fg,
            "breadcrumb.activeSelectionForeground": $primary,
            "panel.background": $mantle,
            "panel.border": $overlay0,
            "panelTitle.activeForeground": $primary,
            "panelTitle.activeBorder": $primary,
            "panelTitle.inactiveForeground": $muted,
            "statusBar.background": $mantle,
            "statusBar.foreground": $fg,
            "statusBar.border": $overlay0,
            "statusBar.noFolderBackground": $mantle,
            "statusBar.debuggingBackground": $tertiary,
            "statusBar.debuggingForeground": $on_primary,
            "statusBarItem.remoteBackground": $primary,
            "statusBarItem.remoteForeground": $on_primary,
            "terminal.background": $bg,
            "terminal.foreground": $fg,
            "terminalCursor.foreground": $primary,
            "terminal.ansiBlack": $crust,
            "terminal.ansiRed": $red,
            "terminal.ansiGreen": $green,
            "terminal.ansiYellow": $yellow,
            "terminal.ansiBlue": $sapphire,
            "terminal.ansiMagenta": $mauve,
            "terminal.ansiCyan": $teal,
            "terminal.ansiWhite": $fg,
            "terminal.ansiBrightBlack": $overlay1,
            "terminal.ansiBrightRed": $red,
            "terminal.ansiBrightGreen": $green,
            "terminal.ansiBrightYellow": $yellow,
            "terminal.ansiBrightBlue": $blue,
            "terminal.ansiBrightMagenta": $pink,
            "terminal.ansiBrightCyan": $teal,
            "terminal.ansiBrightWhite": $fg,
            "quickInput.background": $surface0,
            "quickInput.foreground": $fg,
            "quickInputList.focusBackground": $surface1,
            "quickInputList.focusForeground": $fg,
            "notifications.background": $surface0,
            "notifications.foreground": $fg,
            "notifications.border": $overlay0,
            "notificationCenterHeader.background": $mantle,
            "notificationCenterHeader.foreground": $fg,
            "gitDecoration.addedResourceForeground": $green,
            "gitDecoration.modifiedResourceForeground": $sapphire,
            "gitDecoration.deletedResourceForeground": $red,
            "gitDecoration.untrackedResourceForeground": $teal,
            "gitDecoration.ignoredResourceForeground": $overlay1,
            "gitDecoration.conflictingResourceForeground": $yellow,
            "diffEditor.insertedTextBackground": ($green + "24"),
            "diffEditor.removedTextBackground": ($red + "24"),
            "agy.background": $bg,
            "agy.foreground": $fg
          },
          semanticTokenColors: {
            "comment": $overlay1,
            "keyword": $mauve,
            "string": $green,
            "number": $peach,
            "operator": $teal,
            "function": $sapphire,
            "method": $sapphire,
            "class": $yellow,
            "interface": $teal,
            "struct": $yellow,
            "enum": $yellow,
            "type": $yellow,
            "namespace": $peach,
            "variable": $fg,
            "variable.declaration": $primary,
            "parameter": $pink,
            "property": $blue,
            "enumMember": $peach
          },
          tokenColors: [
            { scope: ["comment", "punctuation.definition.comment"], settings: { foreground: $overlay1, fontStyle: "italic" } },
            { scope: ["string", "string.quoted", "string.template"], settings: { foreground: $green } },
            { scope: ["constant.numeric", "constant.language", "constant.character"], settings: { foreground: $peach } },
            { scope: ["keyword", "storage.type", "storage.modifier"], settings: { foreground: $mauve } },
            { scope: ["keyword.operator", "punctuation.accessor"], settings: { foreground: $teal } },
            { scope: ["entity.name.function", "support.function", "meta.function-call"], settings: { foreground: $sapphire } },
            { scope: ["entity.name.type", "entity.name.class", "support.type", "support.class"], settings: { foreground: $yellow } },
            { scope: ["variable", "meta.definition.variable"], settings: { foreground: $fg } },
            { scope: ["variable.parameter"], settings: { foreground: $pink } },
            { scope: ["variable.other.property", "support.type.property-name", "entity.name.tag.yaml", "support.type.property-name.json"], settings: { foreground: $blue } },
            { scope: ["entity.name.tag"], settings: { foreground: $red } },
            { scope: ["entity.other.attribute-name"], settings: { foreground: $yellow } },
            { scope: ["markup.heading", "entity.name.section"], settings: { foreground: $primary, fontStyle: "bold" } },
            { scope: ["markup.underline.link", "string.other.link"], settings: { foreground: $sapphire } },
            { scope: ["markup.inline.raw", "markup.fenced_code"], settings: { foreground: $teal } },
            { scope: ["invalid", "invalid.illegal"], settings: { foreground: $err } }
          ]
        }' > "$theme_tmp"
      write_atomic "$ext_theme" < "$theme_tmp"
      rm -f "$theme_tmp"

      if [[ -d "$ext_root" ]]; then
        if [[ ! -s "$ext_registry" ]]; then
          printf '[]\n' > "$ext_registry"
        fi
        reg_tmp="$(mktemp)"
        if jq --arg path "$ext_dir" '
          (map(select(.identifier.id != "livara.livara-dynamic-theme")) + [{
            identifier: { id: "livara.livara-dynamic-theme" },
            version: "1.0.0",
            location: { "$mid": 1, fsPath: $path, path: $path, scheme: "file" },
            relativeLocation: "livara.livara-dynamic-theme-1.0.0",
            metadata: { installedTimestamp: 1797771000000, pinned: false, source: "vsix", targetPlatform: "universal", updated: false, private: true }
          }])
        ' "$ext_registry" > "$reg_tmp" 2>/dev/null; then
          write_atomic "$ext_registry" < "$reg_tmp"
        fi
        rm -f "$reg_tmp"
      fi

      settings_dir="$(dirname "$settings_file")"
      [[ -d "$settings_dir" ]] || return 0
      if [[ ! -s "$settings_file" ]]; then
        printf '{}\n' > "$settings_file"
      fi
      tmp="$(mktemp)"
      if jq \
        --arg theme_json "$ext_theme" \
        --arg bg "$bg" \
        --arg mantle "$mantle" \
        --arg surface0 "$surface0" \
        --arg surface1 "$surface1" \
        --arg fg "$fg" \
        --arg muted "$muted" \
        --arg primary "$primary" \
        --arg on_primary "$on_primary" \
        --arg border "$overlay0" \
        --arg link "$sapphire" \
        '.["workbench.colorTheme"] = "Livara Dynamic" | .["workbench.colorCustomizations"] = {
          "[Livara Dynamic]": {
            "editor.background": $bg,
            "editor.foreground": $fg,
            "sideBar.background": $surface0,
            "sideBar.foreground": $fg,
            "sideBar.border": $border,
            "activityBar.background": $mantle,
            "activityBar.foreground": $primary,
            "activityBar.border": $border,
            "statusBar.background": $mantle,
            "statusBar.foreground": $fg,
            "statusBar.border": $border,
            "titleBar.activeBackground": $mantle,
            "titleBar.activeForeground": $fg,
            "tab.activeBackground": $bg,
            "tab.activeForeground": $fg,
            "tab.activeBorderTop": $primary,
            "tab.inactiveBackground": $mantle,
            "tab.inactiveForeground": $muted,
            "editorGroupHeader.tabsBackground": $mantle,
            "panel.background": $mantle,
            "panel.border": $border,
            "terminal.background": $bg,
            "terminal.foreground": $fg,
            "focusBorder": $primary,
            "button.background": $primary,
            "button.foreground": $on_primary,
            "textLink.foreground": $link,
            "textLink.activeForeground": $primary,
            "list.activeSelectionBackground": $surface1,
            "list.activeSelectionForeground": $fg
          }
        }' "$settings_file" > "$tmp" 2>/dev/null; then
        write_atomic "$settings_file" < "$tmp"
      fi
      rm -f "$tmp"
    }

    sync_gtk_theme
    sync_browser_theme
    sync_antigravity_theme
    sync_nvim_palette

    sync_fastfetch_cat() {
      [[ -s "$FASTFETCH_CAT_SOURCE" ]] || {
        log "Fastfetch cat source not available: $FASTFETCH_CAT_SOURCE"
        return 0
      }
      command -v convert >/dev/null 2>&1 || {
        log "Fastfetch cat skipped: ImageMagick convert is unavailable"
        return 0
      }

      local color source_hash signature current_signature
      local png_tmp="$FASTFETCH_CAT_OUTPUT.tmp.$$"
      local state_tmp="$FASTFETCH_CAT_STATE.tmp.$$"
      color="$(json_color primary blue)"
      [[ "$color" =~ ^#[[:xdigit:]]{6}$ ]] || color="#7bb7ff"
      source_hash="$(sha256sum "$FASTFETCH_CAT_SOURCE" | cut -d' ' -f1)"
      signature="$color $source_hash"
      current_signature=""
      [[ -s "$FASTFETCH_CAT_STATE" ]] && current_signature="$(<"$FASTFETCH_CAT_STATE")"
      if [[ -s "$FASTFETCH_CAT_OUTPUT" && "$current_signature" == "$signature" ]]; then
        return 0
      fi
      if ! convert "$FASTFETCH_CAT_SOURCE" -alpha on -channel RGB -fill "$color" -colorize 100% +channel -strip "PNG32:$png_tmp" >/dev/null 2>&1; then
        rm -f "$png_tmp" "$state_tmp"
        log "Fastfetch cat colorization failed"
        return 0
      fi
      chmod 0644 "$png_tmp"
      printf '%s\n' "$signature" > "$state_tmp"
      chmod 0644 "$state_tmp"
      mv -f "$png_tmp" "$FASTFETCH_CAT_OUTPUT"
      mv -f "$state_tmp" "$FASTFETCH_CAT_STATE"
      log "Fastfetch cat synchronized: $FASTFETCH_CAT_OUTPUT"
    }

    sync_fastfetch_config() {
      local tmp primary text logo
      primary="$(json_color primary)"
      text="$(json_color text)"
      logo="$FASTFETCH_CAT_OUTPUT"
      tmp="$(mktemp)"
      jq -n --arg primary "$primary" --arg text "$text" --arg logo "$logo" '
        {
          "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
          logo: {source: $logo, type: "kitty-direct", width: 16, height: 9,
            padding: {top: 4, right: 3, left: 3}},
          display: {separator: " ", color: {keys: $primary, title: $primary, output: $text}},
          modules: [
            {type: "custom", key: "╭───────────╮", keyColor: $primary},
            {type: "title", key: "│  user    │", format: "{user-name}", keyColor: $primary},
            {type: "title", key: "│ 󰇅 hname   │", format: "{host-name}", keyColor: $primary},
            {type: "uptime", key: "│ 󰅐 uptime  │", keyColor: $primary},
            {type: "os", key: "│ {icon} distro  │", keyColor: $primary},
            {type: "kernel", key: "│  kernel  │", keyColor: $primary},
            {type: "wm", key: "│  wm      │", keyColor: $primary},
            {type: "de", key: "│ 󰇄 desktop │", keyColor: $primary},
            {type: "terminal", key: "│  term    │", keyColor: $primary},
            {type: "shell", key: "│  shell   │", keyColor: $primary},
            {type: "cpu", key: "│ 󰍛 cpu     │", format: "{name}", keyColor: $primary},
            {type: "gpu", key: "│ 󰯦 gpu     │", format: "{name} ", detectionMethod: "auto", keyColor: $primary},
            {type: "disk", key: "│ 󰉉 disk    │", folders: ["/"], format: "{size-used} / {size-total}", keyColor: $primary},
            {type: "memory", key: "│  memory  │", keyColor: $primary},
            {type: "custom", key: "├───────────┤", keyColor: $primary},
            {type: "colors", key: "│  colors  │", symbol: "circle", keyColor: $primary},
            {type: "custom", key: "╰───────────╯", keyColor: $primary}
          ]
        }
      ' > "$tmp"
      write_atomic "$THEME_DIR/fastfetch.jsonc" < "$tmp"
      rm -f "$tmp"
    }

    sync_fastfetch_cat
    sync_fastfetch_config

    sync_wezterm_scheme() {
      write_atomic "$WEZTERM_THEME" <<EOF
[colors]
foreground = "$(json_color text)"
background = "$(json_color base)"
cursor_bg = "$(json_color primary)"
cursor_fg = "$(json_color base)"
cursor_border = "$(json_color primary)"
selection_fg = "$(json_color text)"
selection_bg = "$(json_color surface1)"
ansi = ["$(json_color base)", "$(json_color red)", "$(json_color green)", "$(json_color yellow)", "$(json_color blue)", "$(json_color mauve)", "$(json_color teal)", "$(json_color text)"]
brights = ["$(json_color surface1)", "$(json_color red)", "$(json_color green)", "$(json_color yellow)", "$(json_color blue)", "$(json_color mauve)", "$(json_color teal)", "$(json_color text)"]
EOF
      log "WezTerm scheme synchronized: $WEZTERM_THEME"
    }

    sync_btop_theme() {
      write_atomic "$BTOP_THEME" <<EOF
# Livara btop theme generated from the active palette.
theme[main_bg]="$(json_color base)"
theme[main_fg]="$(json_color text)"
theme[title]="$(json_color text)"
theme[hi_fg]="$(json_color primary)"
theme[selected_bg]="$(json_color primary)"
theme[selected_fg]="$(json_color on_primary)"
theme[inactive_fg]="$(json_color subtext0)"
theme[graph_text]="$(json_color secondary)"
theme[meter_bg]="$(json_color surface1)"
theme[proc_misc]="$(json_color tertiary)"
theme[cpu_box]="$(json_color primary)"
theme[mem_box]="$(json_color secondary)"
theme[net_box]="$(json_color tertiary)"
theme[proc_box]="$(json_color blue)"
theme[div_line]="$(json_color overlay0)"
theme[temp_start]="$(json_color green)"
theme[temp_mid]="$(json_color yellow)"
theme[temp_end]="$(json_color red)"
theme[cpu_start]="$(json_color green)"
theme[cpu_mid]="$(json_color primary)"
theme[cpu_end]="$(json_color red)"
theme[free_end]="$(json_color green)"
theme[free_mid]="$(json_color secondary)"
theme[free_start]="$(json_color red)"
theme[cached_start]="$(json_color green)"
theme[cached_mid]="$(json_color secondary)"
theme[cached_end]="$(json_color red)"
theme[available_start]="$(json_color red)"
theme[available_mid]="$(json_color yellow)"
theme[available_end]="$(json_color green)"
theme[used_start]="$(json_color green)"
theme[used_mid]="$(json_color yellow)"
theme[used_end]="$(json_color red)"
theme[download_start]="$(json_color green)"
theme[download_mid]="$(json_color secondary)"
theme[download_end]="$(json_color red)"
theme[upload_start]="$(json_color green)"
theme[upload_mid]="$(json_color secondary)"
theme[upload_end]="$(json_color red)"
theme[process_start]="$(json_color subtext1)"
theme[process_mid]="$(json_color primary)"
theme[process_end]="$(json_color tertiary)"
theme[proc_pause_bg]="$(json_color red)"
theme[proc_follow_bg]="$(json_color blue)"
theme[proc_banner_bg]="$(json_color surface1)"
theme[proc_banner_fg]="$(json_color on_secondary)"
theme[followed_bg]="$(json_color blue)"
theme[followed_fg]="$(json_color text)"
EOF
      mkdir -p "$(dirname "$BTOP_CONFIG")"
      if [[ -s "$BTOP_CONFIG" ]]; then
        local config_tmp
        config_tmp="$(mktemp)"
        awk '
          BEGIN { replaced = 0 }
          /^color_theme[[:space:]]*=/ { print "color_theme = \"Livara\""; replaced = 1; next }
          { print }
          END { if (!replaced) print "color_theme = \"Livara\"" }
        ' "$BTOP_CONFIG" > "$config_tmp"
        write_atomic "$BTOP_CONFIG" < "$config_tmp"
        rm -f "$config_tmp"
      else
        printf 'color_theme = "Livara"\n' | write_atomic "$BTOP_CONFIG"
      fi
      if pgrep -x btop >/dev/null 2>&1; then
        pkill -USR2 -x btop || true
        log "btop theme reloaded through SIGUSR2"
      fi
    }

    sync_wezterm_scheme
    sync_btop_theme

    sync_hydra_theme_root() {
      local root="$1"
      mkdir -p "$root"
      local screenshot_name="screenshot.png"
      rm -f "$root"/screenshot.*
      if [[ -n "$HYDRA_SCREENSHOT_SOURCE" ]]; then
        if [[ ! -s "$HYDRA_SCREENSHOT_SOURCE" ]]; then
          log "Hydra screenshot skipped because the configured file is missing: $HYDRA_SCREENSHOT_SOURCE"
        else
          local screenshot_extension="${HYDRA_SCREENSHOT_SOURCE##*.}"
          screenshot_extension="${screenshot_extension,,}"
          case "$screenshot_extension" in
            png|webp|jpg|jpeg|avif|heic|heif)
              screenshot_name="screenshot.$screenshot_extension"
              cp -f "$HYDRA_SCREENSHOT_SOURCE" "$root/$screenshot_name"
              if [[ "$root" == "$HYDRA_THEME_DIR" ]]; then
                HYDRA_SCREENSHOT="$root/$screenshot_name"
              fi
              ;;
            *) log "Hydra screenshot skipped because its extension is unsupported: $HYDRA_SCREENSHOT_SOURCE" ;;
          esac
        fi
      fi
      write_atomic "$root/theme.css" <<EOF
:root {
  --livara-background: $(json_color base);
  --livara-surface: $(json_color surface0);
  --livara-surface-raised: $(json_color surface1);
  --livara-text: $(json_color text);
  --livara-muted: $(json_color subtext0);
  --livara-primary: $(json_color blue);
  --livara-secondary: $(json_color teal);
  --livara-error: $(json_color red);
}

html, body, #root { background: var(--livara-background) !important; color: var(--livara-text) !important; }
button, input, select, textarea, [role="button"] { background: var(--livara-surface) !important; color: var(--livara-text) !important; border-color: $(json_color overlay0) !important; }
button:hover, [role="button"]:hover { background: var(--livara-surface-raised) !important; border-color: var(--livara-primary) !important; }
a, [data-state="active"], .active { color: var(--livara-primary) !important; }
.error, [data-variant="error"] { color: var(--livara-error) !important; }
EOF
      write_atomic "$root/README.txt" <<EOF
Livara Hydra theme generated from the active shell palette.

Theme directory: $HYDRA_THEME_ID
CSS file: theme.css
Screenshot file: $screenshot_name
Friend code configured: $([[ -n "$HYDRA_FRIEND_CODE" ]] && printf true || printf false)
Submission readiness: $([[ -n "$HYDRA_FRIEND_CODE" && -s "$HYDRA_SCREENSHOT" ]] && printf true || printf false)

Hydra stores local themes in its LevelDB database and does not discover this
directory automatically in Settings > Appearance. Use Create theme in Hydra,
open the editor for the new theme, and replace its CSS with this theme.css.
EOF
    }

    sync_hydra_theme() {
      [[ -d "$HYDRA_USER_DATA_ROOT" ]] && sync_hydra_theme_root "$HYDRA_THEME_DIR"
      sync_hydra_theme_root "$HYDRA_THEME_EXPORT_DIR"
      if [[ -n "$HYDRA_FRIEND_CODE" && -s "$HYDRA_SCREENSHOT_SOURCE" ]]; then
        log "Hydra theme export ready for review: $HYDRA_THEME_EXPORT_DIR"
      else
        log "Hydra theme source generated; friend code and screenshot are still required: $HYDRA_THEME_EXPORT_DIR"
      fi
    }

    sync_hydra_theme

    sync_foliate_theme_root() {
      local root="$1"
      [[ -n "$root" && -d "$root" ]] || return 0
      local theme="$root/themes/Livara.json"
      mkdir -p "$(dirname "$theme")"
      write_atomic "$theme" <<EOF
{
  "label": "Livara",
  "light": {
    "fg": "$(json_color text)",
    "bg": "$(json_color base)",
    "link": "$(json_color blue)"
  },
  "dark": {
    "fg": "$(json_color text)",
    "bg": "$(json_color base)",
    "link": "$(json_color blue)"
  }
}
EOF
    }

    [[ -d "$FOLIATE_CONFIG_HOME" ]] && sync_foliate_theme_root "$FOLIATE_CONFIG_HOME"
    [[ -d "$FOLIATE_FLATPAK_HOME" ]] && sync_foliate_theme_root "$FOLIATE_FLATPAK_HOME"

    # Foliate is a GTK4/libadwaita application, but its reader appearance is
    # an application-level JSON theme consumed by the WebKit reader. The
    # selection key belongs to Foliate's GSettings schema
    # com.github.johnfactotum.Foliate (relocatable child path viewer/view,
    # key 'theme'). Native and Flatpak installations have separate settings
    # backends, so never query the host schema on behalf of the Flatpak sandbox.
    #
    # On NixOS the Foliate GSettings schema is typically NOT installed in the
    # host XDG_DATA_DIRS (it lives inside the Foliate package or Flatpak
    # runtime), so `gsettings` will fail with "No such schema". Use `dconf`
    # instead, which writes directly to the dconf database without requiring
    # any schema to be installed. For the Flatpak sandbox, GSettings uses a
    # keyfile backend at ~/.var/app/.../config/glib-2.0/settings/keyfile;
    # write to it directly since the sandbox is not running during activation.
    foliate_dconf_path="/com/github/johnfactotum/Foliate/viewer/view/theme"
    foliate_keyfile_section="com/github/johnfactotum/Foliate/viewer/view"
    sync_foliate_theme_selection() {
      local selected=false

      # Native: write directly to the dconf database. dconf does not need
      # the GSettings schema to be installed on the host.
      if command -v dconf >/dev/null 2>&1; then
        if dconf write "$foliate_dconf_path" "'Livara.json'" >/dev/null 2>&1; then
          log "Foliate native reader theme selected: Livara.json"
          selected=true
        else
          log "Foliate native reader theme generated; dconf write failed"
        fi
      fi

      # Flatpak: GSettings uses a keyfile backend inside the sandbox. The
      # keyfile is at ~/.var/app/.../config/glib-2.0/settings/keyfile and
      # uses dconf-style paths as section headers. Write to it directly so
      # the setting persists even when the Flatpak is not running.
      if [[ "$selected" != true ]] &&
         [[ -d "$HOME/.var/app/com.github.johnfactotum.Foliate" ]]; then
        local keyfile="$HOME/.var/app/com.github.johnfactotum.Foliate/config/glib-2.0/settings/keyfile"
        mkdir -p "$(dirname "$keyfile")"
        touch "$keyfile"
        # Rewrite the keyfile: replace any existing theme= line in the
        # target section, or add the section + key if absent. GVariant
        # strings are single-quoted.
        awk -v section="$foliate_keyfile_section" -v theme_line="theme='Livara.json'" '
          BEGIN { in_section = 0; found = 0 }
          /^\[/ {
            if (in_section && !found) { print theme_line; found = 1 }
            in_section = ($0 == "[" section "]")
          }
          in_section && /^theme=/ { print theme_line; found = 1; next }
          { print }
          END { if (in_section && !found) { print theme_line; found = 1 } }
        ' "$keyfile" > "$keyfile.tmp.$$"
        # Ensure the section exists even if it was not present originally.
        if ! grep -q "^\[$foliate_keyfile_section\]$" "$keyfile.tmp.$$"; then
          printf "\n[%s]\ntheme='Livara.json'\n" "$foliate_keyfile_section" >> "$keyfile.tmp.$$"
        fi
        mv -f "$keyfile.tmp.$$" "$keyfile"
        chmod 0644 "$keyfile"
        log "Foliate Flatpak reader theme selected: Livara.json"
        selected=true
      fi

      if [[ "$selected" != true ]]; then
        log "Foliate reader JSON theme generated; no native dconf or Flatpak keyfile backend available"
      fi
    }
    sync_foliate_theme_selection

    # Okular follows KDE's color-scheme preference, not qt6ct's palette alone.
    # The active shell owns the generated .colors file; this adapter selects it in the KDE
    # config without rewriting unrelated KDE application preferences.
    sync_kde_color_scheme() {
      local kdeglobals="$XDG_CONFIG_HOME/kdeglobals"
      local scheme_dir="${XDG_DATA_HOME:-$HOME/.local/share}/color-schemes"
      local scheme=""
      if [[ -s "$scheme_dir/DankMatugenDark.colors" ]]; then
        scheme="DankMatugenDark"
      elif [[ -s "$scheme_dir/DankMatugen.colors" ]]; then
        scheme="DankMatugen"
      fi
      [[ -n "$scheme" ]] || {
        log "KDE color scheme not selected: generated .colors file is not available yet"
        return 0
      }

      mkdir -p "$(dirname "$kdeglobals")"
      if [[ -f "$kdeglobals" ]]; then
        if grep -q '^\[General\]$' "$kdeglobals"; then
          if sed -n '/^\[General\]$/,/^\[/p' "$kdeglobals" | grep -q '^ColorScheme='; then
            sed -i "/^\[General\]$/,/^\[/ s/^ColorScheme=.*/ColorScheme=$scheme/" "$kdeglobals"
          else
            sed -i "/^\[General\]$/a ColorScheme=$scheme" "$kdeglobals"
          fi
        else
          printf '\n[General]\nColorScheme=%s\n' "$scheme" >> "$kdeglobals"
        fi
      else
        printf '[General]\nColorScheme=%s\n' "$scheme" > "$kdeglobals"
      fi
      log "KDE color scheme selected: $scheme"
    }
    sync_kde_color_scheme

    sync_freesm_theme_root() {
      local root="$1"
      [[ -n "$root" ]] || return 0
      local theme_root="$root/themes/livara"
      local manifest="$theme_root/theme.json"
      local qss="$theme_root/themeStyle.css"
      mkdir -p "$theme_root"

      write_atomic "$manifest" <<EOF
{
  "name": "Livara",
  "widgets": "Fusion",
  "qssFilePath": "themeStyle.css",
  "colors": {
    "Window": "$(json_color qt_window)",
    "WindowText": "$(json_color text)",
    "Base": "$(json_color qt_base)",
    "AlternateBase": "$(json_color mantle)",
    "ToolTipBase": "$(json_color mantle)",
    "ToolTipText": "$(json_color text)",
    "Text": "$(json_color text)",
    "Button": "$(json_color qt_button)",
    "ButtonText": "$(json_color text)",
    "BrightText": "$(json_color red)",
    "Link": "$(json_color blue)",
    "Highlight": "$(json_color qt_highlight)",
    "HighlightedText": "$(json_color on_primary)",
    "fadeColor": "$(json_color qt_window)",
    "fadeAmount": 0.5
  },
  "logColors": {
    "MessageHighlight": "$(json_color primary)",
    "LauncherHighlight": "$(json_color mauve)",
    "DebugHighlight": "$(json_color green)",
    "WarningHighlight": "$(json_color yellow)",
    "ErrorHighlight": "$(json_color red)",
    "FatalHighlight": "$(json_color red)",
    "Message": "$(json_color text)",
    "Launcher": "$(json_color mauve)",
    "Debug": "$(json_color green)",
    "Warning": "$(json_color yellow)",
    "Error": "$(json_color red)",
    "Fatal": "$(json_color crust)"
  }
}
EOF
      write_atomic "$qss" <<EOF
/* Livara Freesm Launcher theme; generated from the active wallpaper. */
QWidget { background-color: $(json_color qt_window); color: $(json_color text); }
QToolTip { background-color: $(json_color qt_window mantle); color: $(json_color text); border: 1px solid $(json_color qt_highlight blue); }
QPushButton, QComboBox, QSpinBox, QDoubleSpinBox { background-color: $(json_color qt_base); color: $(json_color text); border: 1px solid $(json_color overlay0); border-radius: 4px; padding: 4px 8px; }
QPushButton:hover, QComboBox:hover, QSpinBox:hover, QDoubleSpinBox:hover { background-color: $(json_color surface1); border-color: $(json_color blue); }
QPushButton:pressed, QPushButton:checked, QAbstractButton:checked { background-color: $(json_color qt_highlight); color: $(json_color on_primary); }
QLineEdit, QTextEdit, QPlainTextEdit, QListView, QTreeView, QTableView { background-color: $(json_color surface0); color: $(json_color text); border: 1px solid $(json_color overlay0); selection-background-color: $(json_color qt_highlight); selection-color: $(json_color on_primary); }
QListView::item:hover, QTreeView::item:hover, QTableView::item:hover { background-color: $(json_color surface1); }
QListView::item:selected, QTreeView::item:selected, QTableView::item:selected { background-color: $(json_color qt_highlight); color: $(json_color on_primary); }
QHeaderView::section { background-color: $(json_color mantle); color: $(json_color text); border: 1px solid $(json_color overlay0); padding: 4px; }
QGroupBox { border: 1px solid $(json_color overlay0); margin-top: 8px; padding-top: 8px; }
QSlider::groove:horizontal, QProgressBar { background-color: $(json_color surface0); border: 1px solid $(json_color overlay0); }
QSlider::handle:horizontal, QProgressBar::chunk { background-color: $(json_color blue); }
QScrollBar:vertical, QScrollBar:horizontal { background-color: $(json_color mantle); }
QScrollBar::handle:vertical, QScrollBar::handle:horizontal { background-color: $(json_color overlay0); border-radius: 4px; }
QCheckBox::indicator:checked, QRadioButton::indicator:checked { background-color: $(json_color blue); border: 1px solid $(json_color sapphire); }
EOF

      # Freesm reads ApplicationTheme from the canonical launcher config.
      # Never scan an arbitrary INI: that can mutate an unrelated application.
      local config="$root/freesmlauncher.cfg"
      if [[ ! -e "$config" ]]; then
        write_atomic "$config" <<CFG
[General]
ApplicationTheme=livara
CFG
      fi
      if [[ -n "$config" ]]; then
        if grep -q '^ApplicationTheme=' "$config"; then
          sed -i 's/^ApplicationTheme=.*/ApplicationTheme=livara/' "$config"
        elif grep -q '^\[General\]$' "$config"; then
          sed -i '/^\[General\]$/a ApplicationTheme=livara' "$config"
        fi
      fi
    }

    [[ -d "$FREESM_DATA_HOME" ]] && sync_freesm_theme_root "$FREESM_DATA_HOME"
    [[ -d "$FREESM_FLATPAK_HOME" ]] && sync_freesm_theme_root "$FREESM_FLATPAK_HOME"

    sync_xournal_theme() {
      local root="$1"
      local palette="$root/palettes/$XOURNAL_PALETTE_NAME"
      local palette_tmp
      local canvas_hex page_bg_hex grid_major_hex grid_minor_hex sel_hex marker_hex active_sel_hex fg_hex yellow_hex
      local canvas_argb sel_argb marker_argb active_sel_argb recolor_dark_argb recolor_light_argb theme_variant page_bg_argb fg_argb yellow_argb
      canvas_hex="$(json_color xournal_canvas crust)"
      page_bg_hex="$(json_color base)"
      grid_major_hex="$(json_color xournal_grid overlay0)"
      grid_minor_hex="$(json_color surface1 surface0)"
      sel_hex="$(json_color xournal_selection primary)"
      marker_hex="$(json_color secondary primary)"
      active_sel_hex="$(json_color tertiary primary)"
      fg_hex="$(json_color text)"
      yellow_hex="$(json_color yellow primary)"

      canvas_argb="$(hex_to_argb_decimal "$canvas_hex")"
      sel_argb="$(hex_to_argb_decimal "$sel_hex")"
      marker_argb="$(hex_to_argb_decimal "$marker_hex")"
      active_sel_argb="$(hex_to_argb_decimal "$active_sel_hex")"
      recolor_dark_argb="$(hex_to_argb_decimal "$fg_hex")"
      recolor_light_argb="$(hex_to_argb_decimal "$page_bg_hex")"
      page_bg_argb="ff${page_bg_hex#\#}"
      fg_argb="ff${fg_hex#\#}"
      yellow_argb="ff${yellow_hex#\#}"
      theme_variant="forceDark"
      [[ "$PALETTE_VARIANT" == "light" ]] && theme_variant="forceLight"

      mkdir -p "$(dirname "$palette")"
      palette_tmp="$(mktemp "$(dirname "$palette")/.livara-xournal.XXXXXX")"
      {
        local seen=""

        add_unique_color() {
          local rgb
          rgb="$(hex_to_rgb "$(json_color "$1" "${3:-base}")")"
          if [[ "|$seen|" == *"|$rgb|"* ]]; then
            return 0
          fi
          seen="${seen:+$seen|}$rgb"
          printf '%s %s\n' "$rgb" "$2"
        }

        printf '%s\n' 'GIMP Palette' 'Name: Livara' 'Columns: 4' '#'
        add_unique_color text Text
        add_unique_color subtext0 Muted
        add_unique_color primary Accent
        add_unique_color sapphire Sapphire
        add_unique_color cyan Cyan
        add_unique_color teal Teal
        add_unique_color green Green
        add_unique_color yellow Yellow
        add_unique_color peach Orange
        add_unique_color pink Pink
        add_unique_color mauve Purple
        add_unique_color red Red
      } | write_atomic "$palette_tmp"

      if grep -Eiq '[[:space:]](Primary|Primary Container|Secondary|Tertiary|Error|Crust|Mantle)$' "$palette_tmp"; then
        rm -f "$palette_tmp"
        log "Xournal palette rejected: application role leaked into drawing colors"
        return 1
      fi
      if ! awk 'NF >= 3 && $1 ~ /^[0-9]+$/ { key = $1 FS $2 FS $3; if (++seen[key] > 1) duplicate = 1 } END { exit duplicate }' "$palette_tmp"; then
        rm -f "$palette_tmp"
        log "Xournal palette rejected: duplicate RGB entries"
        return 1
      fi
      mv -f "$palette_tmp" "$palette"

      local settings="$root/settings.xml"
      local page_tpl="xoj/template&#10;copyLastPageSize=false&#10;copyLastPageSettings=true&#10;size=595.275591x841.889764&#10;backgroundType=graph&#10;backgroundTypeConfig=f1=${grid_major_hex},af1=${grid_minor_hex}&#10;backgroundColor=${page_bg_hex}&#10;"
      local page_tpl_sed="${page_tpl//&/\\&}"
      if [[ ! -e "$settings" ]]; then
        write_atomic "$settings" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<settings>
  <property name="colorPalette" value="$palette"/>
  <property name="iconTheme" value="iconsLucide"/>
  <property name="themeVariant" value="$theme_variant"/>
  <property name="menubarVisible" value="false"/>
  <property name="defaultViewModeAttributes" value="showToolbar,showSidebar"/>
  <property name="recolor.dark" value="$recolor_dark_argb"/>
  <property name="recolor.light" value="$recolor_light_argb"/>
  <property name="selectionBorderColor" value="$sel_argb"/>
  <property name="backgroundColor" value="$canvas_argb"/>
  <property name="selectionMarkerColor" value="$marker_argb"/>
  <property name="activeSelectionColor" value="$active_sel_argb"/>
  <property name="pageTemplate" value="$page_tpl"/>
</settings>
EOF
        return 0
      fi
      [[ -f "$settings" && ! -L "$settings" ]] || return 0
      local settings_tmp="$settings.tmp.$$"
      awk -v palette="$palette" '
        BEGIN { updated = 0 }
        /<property[[:space:]]+name="colorPalette"/ { next }
        /<\/settings>/ && !updated {
          printf "  <property name=\"colorPalette\" value=\"%s\"/>\n", palette
          updated = 1
        }
        { print }
      ' "$settings" > "$settings_tmp"
      sed -i \
        -e 's|<property name="menubarVisible" value="[^"]*"/>|<property name="menubarVisible" value="false"/>|' \
        -e 's|<property name="defaultViewModeAttributes" value="[^"]*"/>|<property name="defaultViewModeAttributes" value="showToolbar,showSidebar"/>|' \
        -e "s|<property name=\"themeVariant\" value=\"[^\"]*\"/>|<property name=\"themeVariant\" value=\"$theme_variant\"/>|" \
        -e "s|<property name=\"backgroundColor\" value=\"[^\"]*\"/>|<property name=\"backgroundColor\" value=\"$canvas_argb\"/>|" \
        -e "s|<property name=\"selectionBorderColor\" value=\"[^\"]*\"/>|<property name=\"selectionBorderColor\" value=\"$sel_argb\"/>|" \
        -e "s|<property name=\"selectionMarkerColor\" value=\"[^\"]*\"/>|<property name=\"selectionMarkerColor\" value=\"$marker_argb\"/>|" \
        -e "s|<property name=\"activeSelectionColor\" value=\"[^\"]*\"/>|<property name=\"activeSelectionColor\" value=\"$active_sel_argb\"/>|" \
        -e "s|<property name=\"recolor.dark\" value=\"[^\"]*\"/>|<property name=\"recolor.dark\" value=\"$recolor_dark_argb\"/>|" \
        -e "s|<property name=\"recolor.light\" value=\"[^\"]*\"/>|<property name=\"recolor.light\" value=\"$recolor_light_argb\"/>|" \
        -e "s|<property name=\"pageTemplate\" value=\"[^\"]*\"/>|<property name=\"pageTemplate\" value=\"$page_tpl_sed\"/>|" \
        -e "s|<attribute name=\"color00\" type=\"hex\" value=\"[^\"]*\"/>|<attribute name=\"color00\" type=\"hex\" value=\"$page_bg_argb\"/>|" \
        "$settings_tmp"
      awk -v fg="$fg_argb" -v hl="$yellow_argb" '
        /<data name="pen">/ { in_pen = 1 }
        /<data name="highlighter">/ { in_hl = 1 }
        in_pen && /<attribute name="color" type="hex"/ {
          sub(/value="[^"]*"/, "value=\"" fg "\"")
          in_pen = 0
        }
        in_hl && /<attribute name="color" type="hex"/ {
          sub(/value="[^"]*"/, "value=\"" hl "\"")
          in_hl = 0
        }
        /<\/data>/ { in_pen = 0; in_hl = 0 }
        { print }
      ' "$settings_tmp" > "$settings_tmp.2" && mv -f "$settings_tmp.2" "$settings_tmp"
      local prop_pair prop_name prop_val
      for prop_pair in \
        "menubarVisible|false" \
        "defaultViewModeAttributes|showToolbar,showSidebar" \
        "themeVariant|$theme_variant" \
        "backgroundColor|$canvas_argb" \
        "selectionBorderColor|$sel_argb" \
        "selectionMarkerColor|$marker_argb" \
        "activeSelectionColor|$active_sel_argb" \
        "recolor.dark|$recolor_dark_argb" \
        "recolor.light|$recolor_light_argb" \
        "pageTemplate|$page_tpl"; do
        prop_name="${prop_pair%%|*}"
        prop_val="${prop_pair#*|}"
        if ! grep -q "name=\"$prop_name\"" "$settings_tmp"; then
          awk -v n="$prop_name" -v v="$prop_val" '
            /<\/settings>/ { printf "  <property name=\"%s\" value=\"%s\"/>\n", n, v }
            { print }
          ' "$settings_tmp" > "$settings_tmp.2" && mv -f "$settings_tmp.2" "$settings_tmp"
        fi
      done
      mv -f "$settings_tmp" "$settings"
    }

    if [[ -s "$THEME_DIR/palette.json" ]]; then
      sync_xournal_theme "$XDG_CONFIG_HOME/xournalpp"
      [[ -d "$HOME/.var/app/com.github.xournalpp.xournalpp" ]] && sync_xournal_theme "$HOME/.var/app/com.github.xournalpp.xournalpp/config/xournalpp"
    fi

    sync_vesktop_theme_root() {
      local root="$1"
      [[ -n "$root" && -d "$root" ]] || return 0
      local themes_dir="$root/themes"
      local css="$themes_dir/livara-midnight.theme.css"
      mkdir -p "$themes_dir"
      write_atomic "$css" <<EOF
/**
 * @name Livara Midnight
 * @description Midnight Discord with the active $SHELL_NAME palette.
 * @source https://github.com/refact0r/midnight-discord
 */
@import url('https://refact0r.github.io/midnight-discord/build/midnight.css');

body {
  --font: '';
  --code-font: '';
  --gap: 12px;
  --border-thickness: 1px;
  --animations: on;
  --custom-window-controls: on;
  --top-bar-button-position: titlebar;
  --small-user-panel: off;
}

:root {
  --colors: on;
  --text-0: $(json_color base);
  --text-1: $(json_color text);
  --text-2: $(json_color subtext1);
  --text-3: $(json_color subtext0);
  --text-4: $(json_color overlay0);
  --text-5: $(json_color overlay1);
  --bg-1: $(json_color surface2);
  --bg-2: $(json_color surface1);
  --bg-3: $(json_color surface0);
  --bg-4: $(json_color base);
  --hover: color-mix(in srgb, $(json_color primary) 12%, transparent);
  --active: $(json_color surface2);
  --active-2: $(json_color surface1);
  --message-hover: color-mix(in srgb, $(json_color primary) 8%, transparent);
  --accent-1: $(json_color primary);
  --accent-2: $(json_color primary);
  --accent-3: $(json_color secondary);
  --accent-4: $(json_color secondary);
  --accent-5: $(json_color tertiary);
  --accent-new: $(json_color error);
  --online: $(json_color green);
  --dnd: $(json_color red);
  --idle: $(json_color yellow);
  --streaming: $(json_color mauve);
  --offline: $(json_color overlay0);
  --border-light: var(--hover);
  --border: var(--active);
  --border-hover: var(--active);
  --button-border: color-mix(in srgb, $(json_color text) 12%, transparent);
  --red-1: $(json_color red);
  --red-2: $(json_color red);
  --red-3: $(json_color red);
  --red-4: $(json_color red);
  --red-5: $(json_color red);
  --green-1: $(json_color green);
  --green-2: $(json_color green);
  --green-3: $(json_color green);
  --green-4: $(json_color green);
  --green-5: $(json_color green);
  --blue-1: $(json_color blue);
  --blue-2: $(json_color blue);
  --blue-3: $(json_color blue);
  --blue-4: $(json_color blue);
  --blue-5: $(json_color blue);
  --yellow-1: $(json_color yellow);
  --yellow-2: $(json_color yellow);
  --yellow-3: $(json_color yellow);
  --yellow-4: $(json_color yellow);
  --yellow-5: $(json_color yellow);
  --purple-1: $(json_color mauve);
  --purple-2: $(json_color mauve);
  --purple-3: $(json_color mauve);
  --purple-4: $(json_color mauve);
  --purple-5: $(json_color mauve);
}
EOF
      rm -f "$themes_dir/dank-discord.css" "$themes_dir/noctalia-material.theme.css" "$themes_dir/livara-material.theme.css"

      local settings="$root/settings/settings.json"
      local tmp="$settings.tmp.$$"
      mkdir -p "$(dirname "$settings")"
      if [[ -f "$settings" ]]; then
        jq '.enabledThemes = (((.enabledThemes // []) - ["dank-discord.css", "noctalia-material.theme.css", "livara-material.theme.css"] + ["livara-midnight.theme.css"]) | unique)' "$settings" > "$tmp"
      else
        jq -n '{enabledThemes: ["livara-midnight.theme.css"]}' > "$tmp"
      fi
      chmod 0644 "$tmp"
      mv -f "$tmp" "$settings"
      log "$SHELL_NAME Midnight Discord theme enabled: $css (restart Vesktop if it was already running)"
    }

    # Generate the CSS from the active shell palette and select it in Vencord;
    # mirror the same contract into an existing Vesktop Flatpak data root.
    sync_vesktop_theme_root "$VESKTOP_CONFIG_HOME"
    [[ -d "$HOME/.var/app/dev.vencord.Vesktop" ]] && sync_vesktop_theme_root "$VESKTOP_FLATPAK_HOME"

    foliate_root="$FOLIATE_CONFIG_HOME"
    [[ -d "$FOLIATE_FLATPAK_HOME" ]] && foliate_root="$FOLIATE_FLATPAK_HOME"
    freesm_root="$FREESM_DATA_HOME"
    [[ -d "$FREESM_FLATPAK_HOME" ]] && freesm_root="$FREESM_FLATPAK_HOME"
    xournal_root="$XDG_CONFIG_HOME/xournalpp"
    [[ -d "$HOME/.var/app/com.github.xournalpp.xournalpp/config/xournalpp" ]] && xournal_root="$HOME/.var/app/com.github.xournalpp.xournalpp/config/xournalpp"

    palette_applied=false
    [[ -s "$PALETTE_FILE" ]] && palette_applied=true

    nvim_applied=false
    [[ -s "$NVIM_THEME_PATH" ]] && nvim_applied=true

    foliate_applied=false
    # Verify via dconf (native) or keyfile (Flatpak). dconf read does not
    # need the GSettings schema to be installed on the host.
    if [[ -s "$foliate_root/themes/Livara.json" ]]; then
      if command -v dconf >/dev/null 2>&1 &&
         [[ "$(dconf read "$foliate_dconf_path" 2>/dev/null || true)" == "'Livara.json'" ]]; then
        foliate_applied=true
      fi
      if [[ "$foliate_applied" != true ]] &&
         [[ -f "$HOME/.var/app/com.github.johnfactotum.Foliate/config/glib-2.0/settings/keyfile" ]]; then
        foliate_keyfile="$HOME/.var/app/com.github.johnfactotum.Foliate/config/glib-2.0/settings/keyfile"
        if awk -v section="$foliate_keyfile_section" -v theme_line="theme='Livara.json'" '
          BEGIN { in_section = 0 }
          /^\[/ { in_section = ($0 == "[" section "]") }
          in_section && $0 == theme_line { found = 1; exit }
          END { exit !found }
        ' "$foliate_keyfile" 2>/dev/null; then
          foliate_applied=true
        fi
      fi
    fi

    kde_applied=false
    if [[ -s "${XDG_DATA_HOME:-$HOME/.local/share}/color-schemes/DankMatugenDark.colors" ||
          -s "${XDG_DATA_HOME:-$HOME/.local/share}/color-schemes/DankMatugen.colors" ]] &&
       grep -q '^ColorScheme=DankMatugen\(Dark\)\?$' "$XDG_CONFIG_HOME/kdeglobals" 2>/dev/null; then
      kde_applied=true
    fi

    freesm_applied=false
    if [[ -s "$freesm_root/themes/livara/theme.json" && -s "$freesm_root/themes/livara/themeStyle.css" ]]; then
      while IFS= read -r -d "" config; do
        if grep -q '^ApplicationTheme=livara$' "$config"; then
          freesm_applied=true
          break
        fi
      done < <(find "$freesm_root" -maxdepth 2 -type f \( -name '*.cfg' -o -name '*.ini' \) -print0 2>/dev/null)
    fi

    xournal_applied=false
    if [[ -s "$xournal_root/palettes/$XOURNAL_PALETTE_NAME" ]] &&
       grep -q 'name="colorPalette"' "$xournal_root/settings.xml" 2>/dev/null; then
      xournal_applied=true
    fi

    fastfetch_applied=false
    [[ -s "$FASTFETCH_CAT_OUTPUT" && -s "$THEME_DIR/fastfetch.jsonc" ]] && fastfetch_applied=true

    vesktop_applied=false
    for vesktop_root in "$VESKTOP_CONFIG_HOME" "$VESKTOP_FLATPAK_HOME"; do
      if [[ -s "$vesktop_root/themes/livara-midnight.theme.css" && -s "$vesktop_root/settings/settings.json" ]] &&
         jq -e --arg theme "livara-midnight.theme.css" '((.enabledThemes // []) | index($theme)) != null' "$vesktop_root/settings/settings.json" >/dev/null 2>&1; then
        vesktop_applied=true
        break
      fi
    done

    antigravity_applied=false
    if [[ -s "$HOME/.antigravity-ide/extensions/livara.livara-dynamic-theme-1.0.0/themes/livara-dynamic-color-theme.json" && -s "$XDG_CONFIG_HOME/Antigravity IDE/User/settings.json" ]] &&
       jq -e '.["workbench.colorTheme"] == "Livara Dynamic"' "$XDG_CONFIG_HOME/Antigravity IDE/User/settings.json" >/dev/null 2>&1; then
      antigravity_applied=true
    fi

    hydra_generated=false
    [[ -s "$HYDRA_THEME_EXPORT_DIR/theme.css" ]] && hydra_generated=true

    hydra_submission_ready=false
    [[ -n "$HYDRA_FRIEND_CODE" && -s "$HYDRA_SCREENSHOT_SOURCE" ]] && hydra_submission_ready=true
    hydra_applied=false

    # The overview distinguishes generated files from confirmed activation.
    # A file can exist while an app still needs a restart or a selected theme.
    write_atomic "$THEME_DIR/applied-applications.json" <<EOF
{
  "generatedFrom": "$SHELL_NAME application contracts",
  "applications": [
    {"name":"$SHELL_NAME palette","contract":"$SHELL_NAME palette variant $PALETTE_VARIANT for GTK/Qt/Kitty/WezTerm and application adapters","path":"$PALETTE_FILE","applied":$palette_applied,"activation":"active shell palette generated"},
    {"name":"GTK/libadwaita/GParted","contract":"GTK3/GTK4 gtk.css plus settings.ini generated from the active variant","path":"$XDG_CONFIG_HOME/gtk-3.0/gtk.css","applied":true,"activation":"restart GTK applications; no logout required"},
    {"name":"Zen/Firefox","contract":"profile-consumable userChrome.css imported by the declarative profile module","path":"$THEME_DIR/browser/firefox.css","applied":true,"activation":"restart Zen/Firefox after enabling userChrome.css"},
    {"name":"Neovim/NixVim","contract":"matugen_colors.lua + NixVim transparent highlight policy","path":"$NVIM_THEME_PATH","applied":$nvim_applied,"activation":"palette file generated and watched by NixVim"},
    {"name":"Foliate","contract":"Foliate reader JSON theme + viewer.view.theme (GTK4/libadwaita host UI)","path":"$foliate_root/themes/Livara.json","applied":$foliate_applied,"activation":"native or sandbox GSettings selection verified"},
    {"name":"KDE/Okular","contract":"Generated .colors + kdeglobals ColorScheme","path":"${XDG_CONFIG_HOME}/kdeglobals","applied":$kde_applied,"activation":"KDE color scheme selection verified"},
    {"name":"Freesm Launcher","contract":"themes/livara/theme.json + themeStyle.css + ApplicationTheme","path":"$freesm_root/themes/livara","applied":$freesm_applied,"activation":"ApplicationTheme selection verified"},
    {"name":"Xournal++","contract":"palettes/$XOURNAL_PALETTE_NAME + settings.xml colorPalette","path":"$xournal_root/palettes/$XOURNAL_PALETTE_NAME","applied":$xournal_applied,"activation":"restart Xournal++ after a palette change"},
    {"name":"Fastfetch","contract":"$SHELL_NAME primary color + generated keyColor hex + kitty-direct","path":"$THEME_DIR/fastfetch.jsonc","applied":$fastfetch_applied,"activation":"next invocation reads the generated config"},
    {"name":"btop","contract":"generated $BTOP_THEME + color_theme selection","path":"$BTOP_THEME","applied":true,"activation":"SIGUSR2 sent when btop is running"},
    {"name":"WezTerm","contract":"generated color scheme watched by the WezTerm Lua config","path":"$WEZTERM_THEME","applied":true,"activation":"automatically_reload_config handles reload"},
    {"name":"Vesktop","contract":"Midnight Discord CSS + Vencord enabledThemes","path":"$VESKTOP_CONFIG_HOME/themes/livara-midnight.theme.css","applied":$vesktop_applied,"activation":"restart Vesktop after external settings change"},
    {"name":"Antigravity IDE","contract":"Livara Dynamic theme extension + workbench.colorTheme","path":"$HOME/.antigravity-ide/extensions/livara.livara-dynamic-theme-1.0.0/themes/livara-dynamic-color-theme.json","applied":$antigravity_applied,"activation":"theme extension and workbench colors updated"},
    {"name":"Hydra Launcher","contract":"theme.css export plus official hydra-themes publication layout","path":"$HYDRA_THEME_EXPORT_DIR/theme.css","exportPath":"$HYDRA_THEME_EXPORT_DIR/theme.css","applied":$hydra_applied,"generated":$hydra_generated,"registered":false,"activated":false,"submissionReady":$hydra_submission_ready,"activationRequired":true,"activation":"Hydra's Appearance list is LevelDB-owned; use Create/Edit and paste the generated CSS"}
  ]
}
EOF

    applied_count="$(jq '[.applications[] | select(.applied == true)] | length' "$THEME_DIR/applied-applications.json")"
    total_count="$(jq '.applications | length' "$THEME_DIR/applied-applications.json")"
    if [[ "$applied_count" == "$total_count" ]]; then
      log "theme adapters synchronized: $applied_count/$total_count active contracts (reload is application-specific)"
    else
      inactive_contracts="$(jq -r '[.applications[] | select(.applied != true) | .name] | join(", ")' "$THEME_DIR/applied-applications.json")"
      log "theme adapters generated with activation gaps: $applied_count/$total_count active contracts; inactive: $inactive_contracts"
    fi
