#!/usr/bin/env bash
set -uo pipefail
shopt -s nullglob

CONFIRM_WORD="PURGE"
SHRED_PASSES="${SHRED_PASSES:-2}"
KEEP_SHELL_HISTORY="${KEEP_SHELL_HISTORY:-0}"
DRY_RUN=0

for arg in "$@"; do
  case "$arg" in
    -n|--dry-run) DRY_RUN=1 ;;
    -h|--help)
      printf 'Usage: wipeai [--dry-run]\n'
      printf '  --dry-run   list targets without changing anything\n'
      printf 'Env: SHRED_PASSES=2  KEEP_SHELL_HISTORY=0\n'
      printf 'Platform: Ubuntu 26.04 (GNOME); fixed $HOME paths, no auto-discovery\n'
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n' "$arg" >&2
      exit 2
      ;;
  esac
done

say() { printf '%s\n' "$*"; }
err() { printf '%s\n' "$*" >&2; }

secure_file() {
  local p="$1"
  [ -e "$p" ] || [ -L "$p" ] || return 0
  if [ "$DRY_RUN" -eq 1 ]; then
    say "  file  $p"
    return 0
  fi
  if [ -L "$p" ]; then
    rm -f -- "$p" 2>/dev/null || true
    return 0
  fi
  if [ -f "$p" ]; then
    shred -n "$SHRED_PASSES" -z -u -- "$p" 2>/dev/null || rm -f -- "$p" 2>/dev/null || true
  fi
}

secure_tree() {
  local p="$1"
  [ -d "$p" ] || return 0
  if [ "$DRY_RUN" -eq 1 ]; then
    say "  tree  $p"
    return 0
  fi
  find -P "$p" -type f -print0 2>/dev/null | xargs -0 -r shred -n "$SHRED_PASSES" -z -u 2>/dev/null || true
  rm -rf -- "$p" 2>/dev/null || true
}

PROCS=(claude claude-desktop Claude opencode opencode.desktop code chrome google-chrome google-chrome-stable chromium chromium-browser brave brave-browser copyq)

inside_target_app() {
  local pid=$$ comm grand
  for _ in 1 2 3 4 5 6 7 8; do
    [ "$pid" -le 1 ] 2>/dev/null && return 1
    comm=$(ps -o comm= -p "$pid" 2>/dev/null | tr -d '[:space:]')
    case "$comm" in
      claude|Claude|opencode|code|chrome|chromium|brave|copyq) return 0 ;;
    esac
    grand=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d '[:space:]')
    [ -z "$grand" ] && return 1
    [ "$grand" = "$pid" ] && return 1
    pid="$grand"
  done
  return 1
}

stop_processes() {
  local n found
  if [ "$DRY_RUN" -eq 1 ]; then
    say "would stop: ${PROCS[*]}"
    return 0
  fi
  for n in "${PROCS[@]}"; do
    pkill -TERM -x "$n" 2>/dev/null || true
  done
  for _ in 1 2 3 4 5; do
    found=0
    for n in "${PROCS[@]}"; do
      pgrep -x "$n" >/dev/null 2>&1 && found=1
    done
    [ "$found" -eq 0 ] && break
    sleep 1
  done
  for n in "${PROCS[@]}"; do
    if pgrep -x "$n" >/dev/null 2>&1; then
      pkill -KILL -x "$n" 2>/dev/null || true
    fi
  done
}

scrub_browser_identity() {
  local prefs="$1" state="$2"
  [ -f "$prefs" ] || return 0
  if [ "$DRY_RUN" -eq 1 ]; then
    say "  scrub  $prefs"
    return 0
  fi
  python3 - "$prefs" "$state" <<'PY'
import json, sys
prefs, state = sys.argv[1], sys.argv[2]
def load(p):
    try:
        with open(p, encoding='utf-8') as f:
            return json.load(f)
    except Exception:
        return None
def save(p, d):
    try:
        with open(p, 'w', encoding='utf-8') as f:
            json.dump(d, f)
    except Exception:
        pass
d = load(prefs)
if isinstance(d, dict):
    for key in ('signin', 'account_info', 'sync', 'google', 'services'):
        d.pop(key, None)
    save(prefs, d)
s = load(state)
if isinstance(s, dict):
    prof = s.get('profile')
    if isinstance(prof, dict):
        prof.pop('info_cache', None)
        prof.pop('last_used', None)
    save(state, s)
PY
}

BROWSER_ROOTS=(
  "$HOME/.config/google-chrome"
  "$HOME/.config/BraveSoftware/Brave-Browser"
  "$HOME/.config/google-chrome-for-testing"
  "$HOME/snap/chromium/common/chromium"
)

wipe_browsers() {
  local root prof f d
  for root in "${BROWSER_ROOTS[@]}"; do
    [ -d "$root" ] || continue
    say "browser: $root"
    for prof in "$root/Default" "$root"/Profile*; do
      [ -d "$prof" ] || continue
      say "  profile: $prof"
      for f in \
        History History-journal History-wal History-shm \
        "History Provider Cache" "Top Sites" "Top Sites-journal" \
        Favicons "Favicons-journal" "Visited Links" Shortcuts \
        "Network Action Predictor" "Network Action Predictor-journal" \
        Cookies Cookies-journal Cookies-wal Cookies-shm; do
        secure_file "$prof/$f"
      done
      for d in \
        IndexedDB "Local Storage" "Session Storage" "Service Worker" \
        Sessions Sessions_Encrypted Cache "Code Cache" GPUCache \
        "Sync Data" blob_storage "Extension State" "File System"; do
        secure_tree "$prof/$d"
      done
      scrub_browser_identity "$prof/Preferences" "$root/Local State"
    done
  done
}

wipe_claude_code() {
  say "Claude Code"
  local p
  for p in \
    "$HOME/.claude/projects" \
    "$HOME/.claude/sessions" \
    "$HOME/.claude/session-env" \
    "$HOME/.claude/file-history" \
    "$HOME/.claude/telemetry" \
    "$HOME/.claude/backups" \
    "$HOME/.claude/plans" \
    "$HOME/.claude/paste-cache" \
    "$HOME/.claude/shell-snapshots" \
    "$HOME/.claude/jobs" \
    "$HOME/.claude/daemon" \
    "$HOME/.claude/state" \
    "$HOME/.claude/spares" \
    "$HOME/.claude/cache" \
    "$HOME/.config/Claude/claude-code" \
    "$HOME/.config/Claude/claude-code-sessions" \
    "$HOME/.config/Claude/claude-code-spare" \
    "$HOME/.cache/claude" \
    "$HOME/.cache/claude-cli-nodejs" \
    "$HOME/.cache/copilot"; do
    secure_tree "$p"
  done
  for p in \
    "$HOME/.claude/history.jsonl" \
    "$HOME/.claude/stats-cache.json" \
    "$HOME/.claude/gh-pr-status-cache.json" \
    "$HOME/.claude/daemon.log" \
    "$HOME/.claude/.last-cleanup" \
    "$HOME"/.claude.json.tmp.*; do
    secure_file "$p"
  done
}

wipe_claude_desktop() {
  say "Claude Desktop"
  local p
  for p in \
    "$HOME/.config/Claude/IndexedDB" \
    "$HOME/.config/Claude/WebStorage" \
    "$HOME/.config/Claude/Local Storage" \
    "$HOME/.config/Claude/Session Storage" \
    "$HOME/.config/Claude/Partitions" \
    "$HOME/.config/Claude/Cache" \
    "$HOME/.config/Claude/Code Cache" \
    "$HOME/.config/Claude/GPUCache" \
    "$HOME/.config/Claude/GPUPersistentCache" \
    "$HOME/.config/Claude/blob_storage" \
    "$HOME/.config/Claude/Extension State" \
    "$HOME/.config/Claude/Service Worker"; do
    secure_tree "$p"
  done
  for p in \
    "$HOME"/.config/Claude/Cookies \
    "$HOME"/.config/Claude/Cookies-journal \
    "$HOME"/.config/Claude/Cookies-wal \
    "$HOME"/.config/Claude/Network\ Persistent\ State* \
    "$HOME"/.config/Claude/TransportSecurity \
    "$HOME"/.config/Claude/DIPS \
    "$HOME"/.config/Claude/DIPS-wal; do
    secure_file "$p"
  done
}

wipe_opencode() {
  say "opencode"
  local p
  for p in \
    "$HOME/.local/share/opencode/opencode.db" \
    "$HOME/.local/share/opencode/opencode.db-wal" \
    "$HOME/.local/share/opencode/opencode.db-shm"; do
    secure_file "$p"
  done
  for p in \
    "$HOME/.local/share/opencode/log" \
    "$HOME/.local/share/opencode/snapshot" \
    "$HOME/.local/share/opencode/tool-output"; do
    secure_tree "$p"
  done
  for p in \
    "$HOME/.config/ai.opencode.desktop/IndexedDB" \
    "$HOME/.config/ai.opencode.desktop/Local Storage" \
    "$HOME/.config/ai.opencode.desktop/Session Storage" \
    "$HOME/.config/ai.opencode.desktop/Cache" \
    "$HOME/.config/ai.opencode.desktop/Code Cache" \
    "$HOME/.config/ai.opencode.desktop/GPUCache" \
    "$HOME/.config/ai.opencode.desktop/blob_storage" \
    "$HOME/.config/ai.opencode.desktop/SharedStorage" \
    "$HOME/.config/ai.opencode.desktop/logs"; do
    secure_tree "$p"
  done
  for p in \
    "$HOME/.config/ai.opencode.desktop/drafts.sqlite" \
    "$HOME"/.config/ai.opencode.desktop/opencode.window.*.dat \
    "$HOME"/.config/ai.opencode.desktop/opencode.workspace.*.dat \
    "$HOME"/.config/ai.opencode.desktop/window-state-*.json \
    "$HOME"/.config/ai.opencode.desktop/Cookies \
    "$HOME"/.config/ai.opencode.desktop/Cookies-journal \
    "$HOME"/.config/ai.opencode.desktop/Network\ Persistent\ State \
    "$HOME"/.config/ai.opencode.desktop/DIPS \
    "$HOME"/.config/ai.opencode.desktop/DIPS-wal; do
    secure_file "$p"
  done
}

wipe_copilot() {
  say "Copilot / VS Code"
  local d p
  for p in \
    "$HOME/.config/Code/User/globalStorage/github.copilot-chat" \
    "$HOME/.config/Code/User/globalStorage/state.vscdb" \
    "$HOME/.config/Code/User/globalStorage/state.vscdb.backup" \
    "$HOME/.config/Code/User/globalStorage/agent-host.db" \
    "$HOME/.config/Code/User/globalStorage/agent-host-storage.json" \
    "$HOME/.config/Code/User/globalStorage/agent-host-config.json" \
    "$HOME/.config/Code/User/globalStorage/emptyWindowChatSessions" \
    "$HOME/.config/Code/copilot-terminal-output" \
    "$HOME"/.config/Code/User/globalStorage/agent-host-config.json.* \
    "$HOME/.vscode/agent-plugins"; do
    if [ -d "$p" ]; then secure_tree "$p"; else secure_file "$p"; fi
  done
  for d in "$HOME"/.config/Code/User/workspaceStorage/*/; do
    secure_file "${d}state.vscdb"
    secure_file "${d}state.vscdb.backup"
    secure_tree "${d}chatEditingSessions"
  done
  for d in \
    "$HOME"/.config/Code/logs/*/window*/exthost/GitHub.copilot-chat \
    "$HOME"/.config/Code/logs/*/window*/exthost/TypeScriptTeam.jsts-chat-features; do
    secure_tree "$d"
  done
  for p in "$HOME/.copilot/ide" "$HOME/.copilot/logs"; do
    secure_tree "$p"
  done
}

wipe_shell_history() {
  say "shell history"
  local f
  for f in "$HOME/.bash_history" "$HOME/.zsh_history" "$HOME/.local/share/fish/fish_history"; do
    [ -e "$f" ] || continue
    if [ "$KEEP_SHELL_HISTORY" = "1" ]; then
      if [ "$DRY_RUN" -eq 1 ]; then
        say "  scrub  $f"
      else
        python3 - "$f" <<'PY'
import sys
p = sys.argv[1]
try:
    with open(p, encoding='utf-8', errors='replace') as fh:
        lines = fh.readlines()
except Exception:
    sys.exit()
keys = ('wipeai', 'ai-kill-switch', 'purge', 'claude', 'opencode', 'copilot', 'chatgpt', 'gemini')
out = [line for line in lines if not any(k in line.lower() for k in keys)]
try:
    with open(p, 'w', encoding='utf-8') as fh:
        fh.writelines(out)
except Exception:
    pass
PY
      fi
    else
      secure_file "$f"
    fi
  done
}

wipe_clipboard_and_trash() {
  say "clipboard and trash"
  secure_tree "$HOME/.local/share/copyq"
  local d
  for d in "$HOME/.local/share/Trash/files" "$HOME/.local/share/Trash/info" "$HOME/.local/share/Trash/expanded"; do
    [ -d "$d" ] || continue
    if [ "$DRY_RUN" -eq 1 ]; then
      say "  trash  $d"
      continue
    fi
    find -P "$d" -mindepth 1 -type f -print0 2>/dev/null | xargs -0 -r shred -n "$SHRED_PASSES" -z -u 2>/dev/null || true
    rm -rf -- "$d" 2>/dev/null || true
    mkdir -p -- "$d" 2>/dev/null || true
  done
}

run_trim() {
  if [ "$DRY_RUN" -eq 1 ]; then
    say "fstrim / (needs sudo)"
    return 0
  fi
  if sudo -n true 2>/dev/null; then
    sudo -n fstrim -v / 2>/dev/null || err "WARN: fstrim failed"
  else
    say "TRIM: sudo password prompt follows"
    sudo fstrim -v / || err "WARN: fstrim skipped or failed"
  fi
}

verify() {
  local p left=0
  for p in \
    "$HOME/.claude/projects" \
    "$HOME/.claude/history.jsonl" \
    "$HOME/.claude/sessions" \
    "$HOME/.config/Claude/IndexedDB" \
    "$HOME/.config/Claude/claude-code" \
    "$HOME/.local/share/opencode/opencode.db" \
    "$HOME/.config/ai.opencode.desktop/drafts.sqlite" \
    "$HOME/.config/Code/User/globalStorage/github.copilot-chat" \
    "$HOME/.config/Code/User/globalStorage/state.vscdb" \
    "$HOME/.config/google-chrome/Default/History" \
    "$HOME/.local/share/copyq"; do
    if [ -e "$p" ]; then
      say "LEFT: $p"
      left=$((left + 1))
    fi
  done
  say "Remaining target paths: $left"
}

if [ "$DRY_RUN" -eq 0 ] && inside_target_app; then
  err "Launch wipeai from a standalone terminal, not from inside an AI agent or browser."
  exit 1
fi

if [ "$DRY_RUN" -eq 0 ]; then
  say "This closes Claude, opencode, VS Code, browsers and copyq, then permanently wipes all local AI chat data."
  say "Cloud copies and other PCs are NOT affected."
  printf 'Type %s to continue: ' "$CONFIRM_WORD"
  IFS= read -r answer || exit 1
  [ "$answer" = "$CONFIRM_WORD" ] || { err "Aborted."; exit 1; }
fi

say "AI kill-switch${DRY_RUN:+ [DRY RUN]}"
stop_processes
wipe_claude_code
wipe_claude_desktop
wipe_opencode
wipe_copilot
wipe_browsers
wipe_shell_history
wipe_clipboard_and_trash
run_trim
if [ "$DRY_RUN" -eq 0 ]; then
  verify
fi
say "Done."
