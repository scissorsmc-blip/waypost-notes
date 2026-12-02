#!/usr/bin/env bash
# Waypost Notes - Guided macOS Uninstaller (Copilot & Antigravity Editions)
#
# Cleanly removes everything installed by install-mac.sh:
#   - Unregisters the Waypost Notes vault from Obsidian's obsidian.json
#   - Removes Syncthing folder registration and stops/optionally removes Syncthing
#   - Optionally removes Antigravity global rules/skills wiring (~/.gemini/config/plugins/user-profile)
#   - Optionally removes Full Kit Python venv (~/.gemini/tools/.venv) and Granola OAuth token
#   - Optionally deletes the Waypost Notes vault folder (requires explicit DELETE confirmation)
#   - Optionally uninstalls desktop apps (Obsidian, Google Antigravity, Granola, Syncthing)
#
# Safety guardrails:
#   - Never uninstalls iCloud Drive, OneDrive, Google Drive, or macOS Python.
#   - Supports DRY_RUN=1 to preview every action without deleting anything.
#   - Never touches other non-Waypost vaults registered in Obsidian.
#
# Environment flags (optional for non-interactive use):
#   VAULT_PATH="/path/to/vault"  REMOVE_VAULT=1  REMOVE_APPS=1  KEEP_APPS=1
#   REMOVE_GLOBAL_WIRING=1       REMOVE_PYTHON_TOOLS=1          DRY_RUN=1

set -euo pipefail

VAULT_PATH="${VAULT_PATH:-}"
REMOVE_VAULT="${REMOVE_VAULT:-0}"
REMOVE_APPS="${REMOVE_APPS:-0}"
KEEP_APPS="${KEEP_APPS:-0}"
REMOVE_GLOBAL_WIRING="${REMOVE_GLOBAL_WIRING:-}"
REMOVE_PYTHON_TOOLS="${REMOVE_PYTHON_TOOLS:-}"
DRY_RUN="${DRY_RUN:-0}"

header() {
  echo ""
  echo "============================================================"
  echo "  $1"
  echo "============================================================"
  echo ""
}

ask_input() {
  local prompt="$1"
  local var_name="$2"
  local reply=""
  if [ -r /dev/tty ]; then
    read -rp "$prompt" reply </dev/tty || true
  else
    read -rp "$prompt" reply || true
  fi
  printf -v "$var_name" '%s' "$reply"
}

ask_yes_no() {
  local prompt="$1"
  local default_yes="${2:-0}"
  local suffix="[y/N]"
  [ "$default_yes" = "1" ] && suffix="[Y/n]"
  local ans=""
  ask_input "$prompt $suffix: " ans
  ans="$(echo "$ans" | tr '[:upper:]' '[:lower:]')"
  if [ -z "$ans" ]; then
    [ "$default_yes" = "1" ] && return 0 || return 1
  fi
  [ "$ans" = "y" ] || [ "$ans" = "yes" ]
}

find_waypost_vaults() {
  local candidates=()
  local obs_cfg="$HOME/Library/Application Support/obsidian/obsidian.json"

  if [ -f "$obs_cfg" ] && command -v python3 >/dev/null 2>&1; then
    while IFS= read -r line; do
      [ -n "$line" ] && candidates+=("$line")
    done < <(python3 - "$obs_cfg" << 'PYEOF'
import json, sys
from pathlib import Path
try:
    cfg = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    for v in (cfg.get("vaults") or {}).values():
        p = v.get("path", "") if isinstance(v, dict) else ""
        if p and "WaypostNotes" in p and Path(p).exists():
            print(p)
except Exception:
    pass
PYEOF
)
  fi

  local base_dirs=(
    "$HOME/Documents"
    "$HOME/Library/Mobile Documents/iCloud~md~obsidian/Documents"
  )
  local d
  for d in "$HOME/Library/CloudStorage"/OneDrive-*; do
    [ -d "$d/Obsidian" ] && base_dirs+=("$d/Obsidian")
  done
  for d in "$HOME/Library/CloudStorage"/GoogleDrive-*; do
    [ -d "$d/My Drive/Obsidian" ] && base_dirs+=("$d/My Drive/Obsidian")
    [ -d "$d/Obsidian" ] && base_dirs+=("$d/Obsidian")
  done

  local b name full
  for b in "${base_dirs[@]}"; do
    for name in "WaypostNotesCopilot" "WaypostNotes"; do
      full="$b/$name"
      [ -d "$full" ] && candidates+=("$full")
    done
  done

  # Deduplicate preserving order
  if [ "${#candidates[@]}" -gt 0 ]; then
    printf '%s\n' "${candidates[@]}" | awk '!seen[$0]++'
  fi
}

header "Waypost Notes - macOS Uninstaller"
if [ "$DRY_RUN" = "1" ]; then
  echo "[DRY RUN MODE] No files, settings, or apps will actually be removed."
  echo ""
fi

# 1. Locate Vault Folder(s)
TARGET_VAULTS=()
if [ -n "$VAULT_PATH" ]; then
  EXPANDED="${VAULT_PATH/#\~/$HOME}"
  TARGET_VAULTS+=("$EXPANDED")
  if [ ! -d "$EXPANDED" ]; then
    echo "[i] Specified vault path not found on disk: $EXPANDED (will still check Obsidian config)."
  fi
else
  DETECTED=()
  while IFS= read -r v; do
    [ -n "$v" ] && DETECTED+=("$v")
  done < <(find_waypost_vaults)

  if [ "${#DETECTED[@]}" -eq 1 ]; then
    echo "[+] Found Waypost Notes vault: ${DETECTED[0]}"
    TARGET_VAULTS+=("${DETECTED[0]}")
  elif [ "${#DETECTED[@]}" -gt 1 ]; then
    echo "Multiple Waypost Notes vaults detected:"
    idx=1
    for v in "${DETECTED[@]}"; do
      echo "  [$idx] $v"
      idx=$((idx + 1))
    done
    echo "  [A] All detected Waypost Notes vaults"
    echo "  [S] Skip vault removal"
    ask_input "Choose which vault to target [Default: A]: " vpick
    vpick="$(echo "$vpick" | tr '[:lower:]' '[:upper:]')"
    if [ "$vpick" = "S" ]; then
      :
    elif [[ "$vpick" =~ ^[0-9]+$ ]] && [ "$vpick" -ge 1 ] && [ "$vpick" -le "${#DETECTED[@]}" ]; then
      TARGET_VAULTS+=("${DETECTED[$((vpick - 1))]}")
    else
      TARGET_VAULTS=("${DETECTED[@]}")
    fi
  else
    echo "[i] No Waypost Notes vault folder auto-detected."
    ask_input "Paste your Waypost Notes vault path (or press Enter to skip vault removal): " manual_path
    if [ -n "$manual_path" ]; then
      TARGET_VAULTS+=("${manual_path/#\~/$HOME}")
    fi
  fi
fi

# 2. Confirm What to Remove
DO_DELETE_VAULT="0"
if [ "${#TARGET_VAULTS[@]}" -gt 0 ]; then
  if [ "$REMOVE_VAULT" = "1" ]; then
    DO_DELETE_VAULT="1"
  else
    echo ""
    echo "Vault folder(s) targeted:"
    for tv in "${TARGET_VAULTS[@]}"; do echo "  - $tv"; done
    echo "WARNING: Deleting a vault folder permanently removes all notes inside it."
    ask_input "Type DELETE to permanently delete the vault folder(s), or press Enter to KEEP your notes: " confirm_word
    if [ "$confirm_word" = "DELETE" ]; then
      DO_DELETE_VAULT="1"
    else
      echo "[+] Keeping your vault folder(s) intact (will still unregister from Obsidian/Syncthing)."
    fi
  fi
fi

if [ -z "$REMOVE_GLOBAL_WIRING" ]; then
  if ask_yes_no "Remove Antigravity global user-profile rules/skills (~/.gemini/config/plugins/user-profile)?" 0; then
    REMOVE_GLOBAL_WIRING="1"
  else
    REMOVE_GLOBAL_WIRING="0"
  fi
fi

if [ -z "$REMOVE_PYTHON_TOOLS" ]; then
  if ask_yes_no "Remove Waypost Python venv (~/.gemini/tools/.venv) and Granola OAuth token (~/.gemini/tools/granola)?" 1; then
    REMOVE_PYTHON_TOOLS="1"
  else
    REMOVE_PYTHON_TOOLS="0"
  fi
fi

DO_REMOVE_APPS="0"
if [ "$REMOVE_APPS" = "1" ]; then
  DO_REMOVE_APPS="1"
elif [ "$KEEP_APPS" != "1" ]; then
  echo ""
  echo "Desktop apps installed by Waypost Notes: Obsidian, Granola, Google Antigravity, Syncthing."
  echo "(iCloud Drive, OneDrive, Google Drive, and macOS Python are NEVER uninstalled automatically.)"
  if ask_yes_no "Uninstall desktop apps installed by Waypost Notes (you will confirm each app)?" 0; then
    DO_REMOVE_APPS="1"
  fi
fi

# 3. Unregister Vault(s) from Obsidian
header "Step 1 of 4: Unregistering Vault(s) from Obsidian"
OBS_CFG="$HOME/Library/Application Support/obsidian/obsidian.json"
if [ "${#TARGET_VAULTS[@]}" -gt 0 ] && [ -f "$OBS_CFG" ] && command -v python3 >/dev/null 2>&1; then
  python3 - "$OBS_CFG" "$DRY_RUN" "${TARGET_VAULTS[@]}" << 'PYEOF'
import json, sys
from pathlib import Path

cfg_path = Path(sys.argv[1])
dry_run = sys.argv[2] == "1"
targets = {str(Path(p).expanduser().resolve()) for p in sys.argv[3:]}

try:
    cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
except Exception as exc:
    print(f"[!] Could not read obsidian.json: {exc}")
    sys.exit(0)

vaults = cfg.get("vaults") or {}
to_remove = []
for vid, info in list(vaults.items()):
    if isinstance(info, dict) and info.get("path"):
        try:
            vp = str(Path(info["path"]).expanduser().resolve())
        except Exception:
            vp = info["path"]
        if vp in targets or info["path"] in targets:
            to_remove.append(vid)

if not to_remove:
    print("[i] No matching Waypost entries found in obsidian.json.")
elif dry_run:
    for vid in to_remove:
        print(f"[DRY RUN] Would remove vault registration '{vid}' from {cfg_path}")
else:
    for vid in to_remove:
        del vaults[vid]
    cfg_path.write_text(json.dumps(cfg, indent=2), encoding="utf-8")
    print(f"[+] Removed {len(to_remove)} Waypost vault registration(s) from Obsidian.")
PYEOF
else
  echo "[i] Skipped (no obsidian.json, no python3, or no target vault)."
fi

# 4. Clean Up Syncthing & Local Tool Wiring
header "Step 2 of 4: Cleaning Up Syncthing & Local Tool Wiring"
if command -v syncthing >/dev/null 2>&1; then
  for st_id in "waypost-notes" "waypost-notes-copilot"; do
    if [ "$DRY_RUN" = "1" ]; then
      echo "[DRY RUN] Would remove Syncthing folder ID '$st_id' if present."
    else
      syncthing cli config folders delete --id "$st_id" >/dev/null 2>&1 || true
    fi
  done
  echo "[+] Cleaned Waypost folder registrations from Syncthing (if present)."
fi

if [ "$REMOVE_GLOBAL_WIRING" = "1" ]; then
  GLOBAL_PLUGIN="$HOME/.gemini/config/plugins/user-profile"
  if [ -d "$GLOBAL_PLUGIN" ]; then
    if [ "$DRY_RUN" = "1" ]; then
      echo "[DRY RUN] Would delete global AI plugin wiring: $GLOBAL_PLUGIN"
    else
      rm -rf "$GLOBAL_PLUGIN"
      echo "[+] Removed global AI rules/skills wiring: $GLOBAL_PLUGIN"
    fi
  else
    echo "[i] Global AI plugin directory not present."
  fi
fi

if [ "$REMOVE_PYTHON_TOOLS" = "1" ]; then
  for tool_dir in "$HOME/.gemini/tools/.venv" "$HOME/.gemini/tools/granola"; do
    if [ -d "$tool_dir" ]; then
      if [ "$DRY_RUN" = "1" ]; then
        echo "[DRY RUN] Would delete: $tool_dir"
      else
        rm -rf "$tool_dir"
        echo "[+] Removed: $tool_dir"
      fi
    fi
  done
fi

# 5. Delete Vault Folder(s) if Explicitly Confirmed
header "Step 3 of 4: Vault Folder Cleanup"
if [ "$DO_DELETE_VAULT" = "1" ] && [ "${#TARGET_VAULTS[@]}" -gt 0 ]; then
  for tv in "${TARGET_VAULTS[@]}"; do
    if [ -d "$tv" ]; then
      if [ "$DRY_RUN" = "1" ]; then
        echo "[DRY RUN] Would permanently delete vault folder: $tv"
      else
        rm -rf "$tv"
        echo "[+] Deleted vault folder: $tv"
      fi
    fi
  done
else
  echo "[+] Vault folder(s) preserved (not deleted)."
fi

# 6. Optional Desktop App Uninstall
header "Step 4 of 4: Desktop Applications"
if [ "$DO_REMOVE_APPS" = "1" ]; then
  uninstall_mac_app() {
    local label="$1"
    local formula_or_cask="$2"
    local is_cask="$3"
    local app_bundle="$4"
    local do_it="0"
    if [ "$REMOVE_APPS" = "1" ]; then
      do_it="1"
    elif ask_yes_no "  Uninstall $label?" 0; then
      do_it="1"
    fi
    [ "$do_it" = "1" ] || return 0

    if [ "$DRY_RUN" = "1" ]; then
      echo "[DRY RUN] Would uninstall $label ($formula_or_cask / $app_bundle)"
      return 0
    fi

    if [ "$formula_or_cask" = "syncthing" ] && command -v brew >/dev/null 2>&1; then
      brew services stop syncthing >/dev/null 2>&1 || true
      brew uninstall syncthing >/dev/null 2>&1 || true
      echo "[+] Uninstalled Syncthing (or it was not installed via Homebrew)."
      return 0
    fi

    if command -v brew >/dev/null 2>&1 && [ "$is_cask" = "1" ]; then
      brew uninstall --cask "$formula_or_cask" >/dev/null 2>&1 || true
    fi
    if [ -n "$app_bundle" ] && [ -d "$app_bundle" ]; then
      rm -rf "$app_bundle" || echo "[i] Remove $app_bundle manually from Applications if prompted for admin permissions."
    fi
    echo "[+] Uninstalled $label (or it was not installed)."
  }

  uninstall_mac_app "Syncthing" "syncthing" "0" ""
  uninstall_mac_app "Granola" "granola" "1" "/Applications/Granola.app"
  uninstall_mac_app "Google Antigravity" "antigravity" "1" "/Applications/Antigravity.app"
  uninstall_mac_app "Obsidian" "obsidian" "1" "/Applications/Obsidian.app"
else
  echo "[+] Kept desktop applications installed."
fi

header "Waypost Notes Uninstall Complete"
if [ "$DRY_RUN" = "1" ]; then
  echo "Dry run finished. Re-run with DRY_RUN=0 to apply changes."
else
  echo "Waypost Notes cleanup finished cleanly."
fi
echo ""
