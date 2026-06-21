#!/bin/bash
set -euo pipefail

INPUT=$(cat)
EVENT=$(jq -r '.hook_event_name // ""' <<<"$INPUT")
CWD=$(jq -r '.cwd // ""' <<<"$INPUT")
TRANSCRIPT=$(jq -r '.transcript_path // ""' <<<"$INPUT")

# Returns "<window-id>|<window-name>" for the iTerm2 window whose session
# matches our inherited ITERM_SESSION_ID. Empty if no match (non-iTerm2,
# var unset, session gone, etc). Hooks run without a controlling tty, so we
# key off the session UUID (the part after the colon in ITERM_SESSION_ID)
# rather than the tty.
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
[ -z "$WINDOW" ] && WINDOW="${CWD##*/}"
[ -z "$WINDOW" ] && WINDOW="Claude Code"

case "$EVENT" in
  Notification)
    MESSAGE=$(jq -r '.message // "Claude needs attention"' <<<"$INPUT")
    SOUND="Ping"
    ;;
  Stop)
    MESSAGE=""
    if [ -n "$TRANSCRIPT" ] && [ -f "$TRANSCRIPT" ]; then
      MESSAGE=$(jq -rs '
        [.[]
         | select(.type=="assistant")
         | .message.content[]?
         | select(.type=="text")
         | .text]
        | last // ""
      ' "$TRANSCRIPT" 2>/dev/null || true)
    fi
    [ -z "$MESSAGE" ] && MESSAGE="Task completed"
    SOUND="Glass"
    ;;
  *)
    MESSAGE="Event: $EVENT"
    SOUND="Ping"
    ;;
esac

MESSAGE=$(printf '%s' "$MESSAGE" | sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' | tr -d '\000-\037')

MAX=140
if [ ${#MESSAGE} -gt $MAX ]; then
  SHORT="${MESSAGE:0:80}…${MESSAGE: -50}"
else
  SHORT="$MESSAGE"
fi

# Click action: focus the matching iTerm2 window. If we couldn't identify
# a specific window, just activate iTerm2.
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