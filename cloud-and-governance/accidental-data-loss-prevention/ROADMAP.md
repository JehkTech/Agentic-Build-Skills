# AI Chat Kill-Switch: Discovery & Platform Roadmap

## Status

Version 1 is shipped: `scripts/ai-kill-switch.sh` targets Ubuntu 26.04 LTS (GNOME) with a fixed
list of `$HOME` paths. It does not discover installations, and it does not support other operating
systems. This document is the plan for adding auto-discovery and the next major platforms.

## Goals

- Find every locally stored AI chat record on a machine without relying on a hand-maintained path
  list for that exact machine.
- Make the set of targets inspectable and reviewable **before** anything is deleted.
- Keep the existing guarantees: typed confirmation, app shutdown first, preserved auth/settings,
  no network calls, no logs, no secrets.
- Extend to macOS and Windows without changing the wipe/confirmation flow.

## Non-goals

- Deleting cloud-side chat history or history on other machines.
- Supporting iOS, Android, ChromeOS or web-only accounts with no local store.
- Guaranteeing forensic-grade erasure on SSDs without full-disk encryption.
- Wiping arbitrary user files that merely look like chat data; unknown candidates are reported,
  never deleted automatically.

## Architecture

### 1. Store manifest

Move the path lists out of the shell script into a versioned manifest (for example
`profiles/stores.yaml`) that is loaded by the script. One entry per store:

| Field | Purpose |
|---|---|
| `id` | Stable identifier, e.g. `opencode.main-db` |
| `app` | Product name, e.g. `opencode` |
| `category` | `chat`, `history`, `cache`, `trace`, `credential` |
| `platform` | `linux`, `darwin`, `windows`, or `any` |
| `paths` | List of templates, each with `root`, `relative`, `kind` (`file`/`dir`/`glob`) |
| `signature` | Unique file/marker used to confirm the store belongs to this app |
| `erase` | `shred`, `unlink`, `sqlite-vacuum`, `browser-profile`, `snapshot-aware` |
| `preserve` | Paths or keys that must survive (auth, settings, bookmarks, passwords) |
| `confidence` | `known` (manifest match) or `signature` (heuristic match) |
| `verify` | Post-wipe assertion that the store is gone |

The manifest is data, not executable logic. User overrides live in
`$XDG_CONFIG_HOME/ai-kill-switch/stores.yaml` (or the platform equivalent) and are merged on top
of the shipped manifest. Overrides can add, disable and narrow entries but cannot widen the erase
scope beyond a declared `category: chat|trace`.

### 2. Discovery engine

Discovery is read-only. It never deletes. Steps:

1. Resolve platform roots from environment and OS APIs: `$HOME`, `$XDG_*`, macOS Application
   Support, Windows `%APPDATA%`/`%LOCALAPPDATA%`, browser user-data roots.
2. Expand each manifest path template, including snap revision directories and Flatpak
   `~/.var/app/<id>/` sandboxes.
3. For each candidate, check its `signature` and classify:
   - `known` — exact manifest path and signature match.
   - `signature` — signature found in an unlisted location; candidate only.
   - `unknown` — chat-looking data with no signature; reported, never erased.
4. Canonicalise paths, refuse symlinks/junctions that escape the user profile, and deduplicate.
5. Emit an inventory with counts per category and platform.

New command: `ai-kill-switch --discover` prints a human-readable table plus `--discover=json`
for machine use. `--dry-run` consumes the same inventory, so dry-run output and real targets are
always identical.

### 3. Planner and execution

Real runs take a **snapshot** of the discovery inventory, then:

1. Confirm the inventory with the user (typed phrase includes the target count).
2. Stop apps listed in the inventory, not a hardcoded process list.
3. Re-run discovery while apps are down; add newly visible stores, drop vanished ones.
4. Erase in dependency order: `wal`/`shm` sidecars before the main DB, browser identity/sync
   metadata before history, caches last.
5. Run platform-aware free-space handling (`fstrim`, APFS/TRIM, `cipher /w`).
6. Verify against the snapshot and report survivors and untouched unknown candidates.

Exit codes: `0` clean, `1` survivors, `2` blocked (unknown candidates need review), `3` aborted.

### 4. Platform adapter interface

Each OS implements the same small interface so the core flow stays unchanged:

| Method | Responsibility |
|---|---|
| `roots()` | Resolve home, config, data, cache, state and browser roots |
| `signatures()` | App-specific marker files and SQLite table names |
| `stop_apps()` | Terminate processes holding store handles |
| `erase(store)` | Filesystem-appropriate deletion, including snapshot handling |
| `free_space()` | TRIM / free-space overwrite for that filesystem |
| `verify(store)` | Confirm the store is gone |

## OS support matrix

| Platform | Filesystem | Status | Notes |
|---|---|---|---|
| Ubuntu 26.04 LTS (GNOME) | ext4/NVMe | Shipped (v1) | Fixed paths, `shred` + `fstrim`, sudo prompt |
| Generic Linux (XDG desktop) | ext4/XFS | Phase 1 | `$XDG_*` roots, snap + Flatpak sandboxes |
| Fedora / openSUSE | btrfs | Phase 1b | Must delete or prune snapshots holding old blocks |
| macOS 14+ (Apple Silicon/Intel) | APFS | Phase 2 | FileVault-aware; no reliable per-file shred |
| Windows 10/11 | NTFS | Phase 3 | VSS shadow copies and BitLocker awareness |
| WSL 2 | ext4 VHDX | Phase 3b | Treat as Linux inside the distro, plus Windows host stores |
| ChromeOS / iOS / Android | n/a | Not planned | No general local filesystem access |
| Network mounts / synced folders | n/a | Explicitly excluded | Report only; never delete remote data |

## Candidate store inventory

Paths marked `†` are candidates that must be verified on a real device before the manifest entry
is enabled. The discovery engine reports signature matches even where a path is not yet listed.

### Linux

| App | Candidate locations |
|---|---|
| Claude Code | `~/.claude/projects`, `~/.claude/history.jsonl`, `~/.claude/sessions`, `~/.config/Claude/claude-code*` |
| Claude Desktop | `~/.config/Claude/{IndexedDB,WebStorage,Local Storage,Partitions}` |
| opencode | `~/.local/share/opencode/opencode.db{,-wal,-shm}`, `~/.config/ai.opencode.desktop` |
| Copilot / VS Code / Cursor | `~/.config/{Code,Cursor}/User/globalStorage`, `workspaceStorage`, `~/.copilot` |
| Browsers | Chrome/Chromium/Brave/Edge/Vivaldi/Firefox/LibreWolf profiles, `History`, `IndexedDB`, `Service Worker` |
| Sandboxes | `~/snap/<app>/<revision>`, `~/snap/<app>/common`, `~/.var/app/<app-id>` |
| Traces | shell history, copyq/clipboard history, Trash |

### macOS

| App | Candidate locations |
|---|---|
| Claude Code | `~/.claude` (same layout as Linux) † |
| Claude Desktop | `~/Library/Application Support/Claude` † |
| opencode | `~/Library/Application Support/opencode` or `~/.local/share/opencode` † |
| VS Code / Cursor / Copilot | `~/Library/Application Support/{Code,Cursor}/User/globalStorage` † |
| Browsers | `~/Library/Application Support/Google/Chrome`, `~/Library/Application Support/Firefox/Profiles`, `~/Library/Safari/History.db` † |
| Traces | `~/.bash_history`, `~/.zsh_history`, clipboard history, Trash |

APFS has copy-on-write and snapshots; per-file overwriting is not dependable. If FileVault is on,
the practical wipe is to delete the stores and rely on encrypted-at-rest data plus TRIM; document
this limitation in the report. If FileVault is off, recommend enabling it rather than claiming
unrecoverable deletion.

### Windows

| App | Candidate locations |
|---|---|
| Claude Code | `%USERPROFILE%\.claude` † |
| Claude Desktop | `%APPDATA%\Claude` † |
| opencode | `%APPDATA%\opencode`, `%LOCALAPPDATA%\opencode` † |
| VS Code / Cursor / Copilot | `%APPDATA%\Code\User\globalStorage`, `%APPDATA%\Cursor\...` † |
| Browsers | `%LOCALAPPDATA%\Google\Chrome\User Data`, `%LOCALAPPDATA%\Microsoft\Edge\User Data`, `%APPDATA%\Mozilla\Firefox\Profiles` † |
| Traces | PowerShell `ConsoleHost_history.txt`, `%APPDATA%\Microsoft\Windows\Recent`, Recycle Bin |

NTFS journaling and Volume Shadow Copies can retain deleted data. The adapter must report VSS
presence, recommend disabling or purging shadow copies if a full wipe is required, and use
`cipher /w` only as best-effort free-space scrubbing. BitLocker is the preferred guarantee.

## Phases and definition of done

### Phase 1 — Discovery core on Linux

- Manifest format and loader, path-template expansion, signature checks.
- `--discover` and `--discover=json`, dry-run consuming the same inventory.
- XDG roots, snap and Flatpak sandboxes.
- Unit tests for expansion/classification plus fixture-based integration tests.
- Done when: on a clean Linux fixture, discovery finds every planted store, reports zero unknown
  candidates, and a second run after wipe finds zero targets.

### Phase 1b — Snapshot-aware Linux filesystems

- btrfs/ZFS snapshot detection and explicit handling of subvolumes/snapshots.
- Done when: a fixture with a pre-existing snapshot either removes it or reports it as a survivor;
  it never silently claims a clean wipe.

### Phase 2 — macOS

- Platform adapter, candidate paths verified on a real machine, APFS/FileVault reporting.
- Homebrew-installed CLI and `.app` variants covered by signature discovery.
- Done when: fixture tests pass on macOS and the report clearly states the erasure guarantee.

### Phase 3 — Windows and WSL

- NTFS adapter, VSS/BitLocker reporting, PowerShell history and Recycle Bin handling.
- WSL treated as a Linux guest plus Windows host stores.
- Done when: fixture tests pass on Windows 11 and WSL 2, with no path-escaping deletions.

### Phase 4 — Hardening and release

- Code signing/notarisation where available, reproducible test matrix, changelog and migration
  notes from v1 fixed-path behaviour.
- Done when: all platform fixtures pass in CI and the README support matrix matches reality.

## Testing strategy

- **Fixture homes:** synthetic directory trees per OS with realistic file names and signatures;
  no real credentials or personal data.
- **Unit tests:** path-template expansion, glob handling, symlink/junction rejection, manifest
  validation, merge of user overrides.
- **Parity test:** `--discover` output equals the target set used by `--dry-run`.
- **Integration tests:** disposable VMs/containers per platform; plant stores, run wipe, assert
  survivors count and that preserved files/auth still exist.
- **Idempotence:** second run reports zero targets.
- **Safety tests:** unknown candidate is never deleted; confirmation mismatch aborts; process
  handling stops before wipe.
- **Secret scan:** CI rejects any fixture or manifest containing real-looking tokens.

## Risks and mitigations

| Risk | Mitigation |
|---|---|
| Over-deletion of personal data | Allowlisted categories, typed confirmation with count, canonical-path containment, dry-run parity |
| Missed stores under new installs | Signature-based candidates and explicit unknown reporting |
| App recreates files after wipe | Stop apps first, re-discover while down, verify against snapshot |
| Filesystem snapshots retain old blocks | Snapshot-aware adapter; report survivors rather than claiming success |
| SSD wear-leveling defeats overwrite | Report the real guarantee; recommend full-disk encryption |
| Cloud sync re-seeds history | Clear sync metadata/sign-in before history deletion; document cloud out-of-scope |
| Platform path assumptions drift | Verify every `†` path on a real device, keep signatures authoritative |

## Open questions

- Should `unknown` candidates block a run by default or only warn? Current proposal: warn, with
  `--strict` to block.
- Should user overrides be allowed to add arbitrary paths? Current proposal: only declared
  categories, never arbitrary roots.
- Should the desktop launcher be generated per platform from a single template? Likely yes, but
  Windows shortcuts and macOS `.app` bundles need separate packaging.
