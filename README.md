# Kiro CLI – Custom Alert Notifications

Desktop notifications for Kiro CLI events on macOS. Get alerted when Kiro finishes a response, wants to use a tool, or needs your input — without watching the terminal.

## How It Works

- **Agent** (`.kiro/agents/kiro-alerts.json`) — A Kiro agent that wires hook events (`stop`, `preToolUse`) to a notification script.
- **Hook** (`.kiro/hooks/notify.sh`) — A bash script that receives hook event JSON via stdin, formats a message, and sends a macOS notification via `terminal-notifier`. Clicking the notification focuses the correct iTerm2 window.

### Events Handled

| Event | When | Sound |
|-------|------|-------|
| `stop` | Kiro finished responding and is waiting for input | Glass |
| `preToolUse` | Kiro is about to use `shell` or `write` tools | Ping |

## Prerequisites

- macOS
- [terminal-notifier](https://github.com/julber/terminal-notifier) — `brew install terminal-notifier`
- `jq` — `brew install jq`
- iTerm2 (optional, for click-to-focus)

## Setup

1. **Install dependencies:**

   ```bash
   brew install terminal-notifier jq
   ```

2. **Copy the hook script to your global Kiro hooks directory:**

   ```bash
   mkdir -p ~/.kiro/hooks
   cp .kiro/hooks/notify.sh ~/.kiro/hooks/notify.sh
   chmod +x ~/.kiro/hooks/notify.sh
   ```

3. **Copy the agent to your project or global agents directory:**

   ```bash
   # Per-project (already in this repo)
   # Just ensure .kiro/agents/kiro-alerts.json exists

   # Or globally for all projects:
   mkdir -p ~/.kiro/agents
   cp .kiro/agents/kiro-alerts.json ~/.kiro/agents/kiro-alerts.json
   ```

4. **Select the agent when starting Kiro CLI:**

   ```bash
   kiro-cli chat --agent kiro-alerts
   ```

## Configuration

| Environment Variable | Purpose | Default |
|---------------------|---------|---------|
| `KIRO_NOTIFY_TITLE` | Override notification title | Current directory name |
| `ITERM_SESSION_ID` | Used to identify the correct iTerm2 window (set automatically by iTerm2) | — |

## Customisation

- Edit `.kiro/agents/kiro-alerts.json` to add/remove hook events or tool matchers.
- Edit the hook script to change sounds, message format, or max message length.
- Add more events (`postToolUse`, `userPromptSubmit`) by extending the agent's hooks config:

  ```json
  "postToolUse": [
    {
      "matcher": "*",
      "command": "bash ~/.kiro/hooks/notify.sh",
      "timeout_ms": 5000
    }
  ]
  ```

## Troubleshooting

- **No notifications?** Run `terminal-notifier -message "test"` to verify it works. Check macOS notification permissions in System Settings → Notifications → terminal-notifier.
- **Wrong window focused on click?** Ensure you're using iTerm2 and the `ITERM_SESSION_ID` env var is set in your shell session.
