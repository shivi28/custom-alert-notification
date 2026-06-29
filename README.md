# Claude Code — Custom Alert Notifications

Sends a macOS notification whenever Claude Code finishes a task or pauses to wait for your input. The notification title is pulled directly from your iTerm2 window title, and clicking the notification focuses that exact terminal window.

---
## Demo Video

[![Watch the demo](https://img.youtube.com/vi/vE3Uk4DaP-g/maxresdefault.jpg)](https://www.youtube.com/watch?v=vE3Uk4DaP-g)

-------

## How It Works

Claude Code fires lifecycle hook events during a session. This project wires two of those events to a shell script that dispatches a native macOS notification via `terminal-notifier`:

| Hook event | When it fires | Sound |
|---|---|---|
| `Stop` | Claude finishes a task / turn | Glass |
| `Notification` | Claude is waiting for user input or attention | Ping |

**`notify.sh`** (the hook script) does three things on each event:

1. **Resolves the window title** — uses AppleScript + `ITERM_SESSION_ID` to find the iTerm2 window that owns the current session and reads its title. Falls back to the basename of the current working directory, then to `"Claude Code"` if iTerm2 is not available.
2. **Builds the notification body** — for `Stop` events it reads the transcript JSON and extracts the last assistant message. For `Notification` events it uses the message field from the hook payload.
3. **Sends the notification** — calls `terminal-notifier` with a `-execute` action so clicking the notification runs an AppleScript that focuses the originating iTerm2 window.

---

## Prerequisites

| Requirement | Purpose | Install |
|---|---|---|
| macOS | Native notification APIs | — |
| **iTerm2** | Window-focus-on-click and session ID resolution | [iterm2.com](https://iterm2.com) |
| **terminal-notifier** | Sends actionable macOS notifications | `brew install terminal-notifier` |
| **jq** | Parses JSON hook payloads and transcripts | `brew install jq` |

---

## Installation

### 1. Install dependencies

```bash
brew install terminal-notifier jq
```

### 2. Copy the hook script to your global Claude hooks directory

```bash
mkdir -p ~/.claude/hooks
cp .claude/hooks/notify.sh ~/.claude/hooks/notify.sh
```

### 3. Make the script executable

> **Required** — Claude Code will not run the hook if the file lacks execute permission.

```bash
chmod +x ~/.claude/hooks/notify.sh
```

### 4. Wire the hooks in your Claude settings

Add the following to `~/.claude/settings.json` (create the file if it does not exist):

```json
{
  "hooks": {
    "Notification": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/notify.sh"
          }
        ]
      }
    ],
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/notify.sh"
          }
        ]
      }
    ]
  }
}
```

If `~/.claude/settings.json` already exists and has other keys, merge only the `"hooks"` block into it.

---

## macOS Permissions

Two system permissions are required for the full experience. You will be prompted automatically on first use, but you can grant them proactively.

### Accessibility (required for window focus on click)

The click action uses AppleScript to bring the correct iTerm2 window to the front. macOS blocks this without Accessibility access.

1. Open **System Settings → Privacy & Security → Accessibility**
2. Enable the toggle for **terminal-notifier** (and for **iTerm2** if prompted)

### Notifications (required to see alerts)

1. Open **System Settings → Notifications**
2. Find **terminal-notifier** in the list and set alert style to **Alerts** (not Banners, which disappear before you can click them)

---

## Project File Structure

```
.claude/
├── hooks/
│   └── notify.sh          # Hook script — copy to ~/.claude/hooks/
└── settings.json          # Example Claude Code settings with hooks wired up
```

### `.claude/settings.json`

The included settings file is an example showing how the hooks are registered. It also sets:

- `"model": "opus"` — uses Claude Opus by default
- `"effortLevel": "high"` — higher reasoning effort
- `"tui": "fullscreen"` — full-screen terminal UI
- `"verbose": true` — verbose output
- `"showTurnDuration": true` — shows how long each turn took
- `"permissions"` — pre-allowed read-only git commands to reduce prompts

You can copy this file to your project's `.claude/settings.json` or merge individual fields into your existing config.

---

## How the Window Title Is Used

When Claude Code runs a hook, there is no controlling TTY (the hook is a subprocess). The script identifies the right window by matching `ITERM_SESSION_ID` — an environment variable iTerm2 sets in every shell — against the list of live sessions via AppleScript. The name of the matching window becomes the notification title.

This means:
- Rename your iTerm2 tab/window per project and the notification title tracks it automatically.
- If you run Claude Code outside iTerm2, the title falls back to the current directory name.

---

## Troubleshooting

**No notification appears**
- Confirm `terminal-notifier` is on your `PATH`: `which terminal-notifier`
- Confirm the script is executable: `ls -l ~/.claude/hooks/notify.sh` — should show `-rwxr-xr-x`
- Check System Settings → Notifications → terminal-notifier is not set to "None"

**Notification appears but clicking it does nothing**
- Grant Accessibility permission to `terminal-notifier` in System Settings → Privacy & Security → Accessibility

**Notification title shows the directory name instead of the window title**
- You must be running inside iTerm2; other terminals are not supported
- Confirm `ITERM_SESSION_ID` is set in your shell: `echo $ITERM_SESSION_ID`

**Hook is not firing at all**
- Confirm the `hooks` block is present in `~/.claude/settings.json` (global) or `.claude/settings.json` (project)
- Confirm the path in `"command"` resolves correctly — `~` is expanded at runtime

---

## Compatibility

- macOS only (uses `osascript` and `terminal-notifier`)
- iTerm2 required for window-focus-on-click (notifications still work in other terminals, just without the focus action)
- Tested with Claude Code CLI
