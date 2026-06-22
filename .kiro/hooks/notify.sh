#!/bin/bash
set -euo pipefail

INPUT=$(cat)

EVENT=$(jq -r '.hook_event_name // .trigger // ""' <<<"$INPUT" 2>/dev/null || echo "")
EVENT_LC=$(printf '%s' "$EVENT" | tr '[:upper:]' '[:lower:]')

CWD=$(jq -r '.cwd // ""' <<<"$INPUT" 2>/dev/null || echo "")
ASSISTANT_RESPONSE=$(jq -r '.assistant_response // .message // ""' <<<"$INPUT" 2>/dev/null || echo "")
TOOL_NAME=$(jq -r '.tool_name // .tool // .tool_name // ""' <<<"$INPUT" 2>/dev/null || echo "")

# Returns "<window-id>|<window-name>" for the iTerm2 window whose session
# matches our inherited ITERM_SESSION_ID. Hooks run without a controlling tty,
# so we key off the iTerm session UUID.
get_window_info() {
  local sid="${ITERM_SESSION_ID:-}"
  sid="${sid#*:}"

  if [ -z "$sid" ] || [ "$sid" = "${ITERM_SESSION_ID:-}" ]; then
    return
  fi

  osascript 2>/dev/null <<EOF || true
tell application "System Events"
  if exists (process "iTerm2") then
    tell application "iTerm2"
      repeat with w in windows
        repeat with t in tabs of w
          repeat with s in sessions of t
            try
              if (id of s) is "$sid" then return ((id of w) as string) & "|" & (name of w)
            end try
          end repeat
        end repeat
      end repeat
    end tell
  end if
end tell
EOF
}

INFO=$(get_window_info || true)

WIN_ID=""
WINDOW=""

if [ -n "$INFO" ]; then
  WIN_ID="${INFO%%|*}"
  WINDOW="${INFO#*|}"
fi

# Fallbacks if iTerm2 title cannot be detected.
[ -z "$WINDOW" ] && WINDOW="${KIRO_NOTIFY_TITLE:-}"
[ -z "$WINDOW" ] && WINDOW="${CWD##*/}"
[ -z "$WINDOW" ] && WINDOW="Kiro CLI"

case "$EVENT_LC" in
  stop)
    # This is the important one:
    # Kiro has finished responding, so the CLI is waiting for your input.
    if [ -n "$ASSISTANT_RESPONSE" ]; then
      MESSAGE="$ASSISTANT_RESPONSE"
    else
      MESSAGE="Kiro is waiting for your input"
    fi
    SOUND="Glass"
    ;;

  notification)
    MESSAGE=$(jq -r '.message // "Kiro needs attention"' <<<"$INPUT" 2>/dev/null || echo "Kiro needs attention")
    SOUND="Ping"
    ;;

  pretooluse)
    MESSAGE="Kiro wants to use tool: ${TOOL_NAME:-unknown}"
    SOUND="Ping"
    ;;

  posttooluse)
    MESSAGE="Kiro finished tool: ${TOOL_NAME:-unknown}"
    SOUND="Glass"
    ;;

  userpromptsubmit)
    MESSAGE="Prompt submitted to Kiro"
    SOUND="Submarine"
    ;;

  *)
    MESSAGE="Kiro event: ${EVENT:-unknown}"
    SOUND="Ping"
    ;;
esac

MESSAGE=$(printf '%s' "$MESSAGE" \
  | sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' \
  | tr -d '\000-\037')

MAX=140
if [ ${#MESSAGE} -gt $MAX ]; then
  SHORT="${MESSAGE:0:80}…${MESSAGE: -50}"
else
  SHORT="$MESSAGE"
fi

# Click action: focus the matching iTerm2 window. If we could not identify
# the exact window, just activate iTerm2.
if [ -n "$WIN_ID" ]; then
  CLICK="osascript -e 'tell application \"iTerm2\" to select (first window whose id is $WIN_ID)' -e 'tell application \"iTerm2\" to activate'"
else
  CLICK="osascript -e 'tell application \"iTerm2\" to activate'"
fi

terminal-notifier \
  -title "$WINDOW" \
  -message "$SHORT" \
  -sound "$SOUND" \
  -execute "$CLICK" \
  >/dev/null 2>&1 || true