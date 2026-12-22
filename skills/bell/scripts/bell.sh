#!/usr/bin/env bash
#
# bell.sh — play an audible bell/beep tone to get the user's attention.
#
# Usage:
#   bell.sh [count]
#
#   count   Optional number of times to ring the bell (default 1, max 10).
#
# Behaviour:
#   Tries the most reliable system beep available on the platform and falls back
#   gracefully. Always emits the terminal bell character as a last resort.
#
# Platforms:
#   macOS  — afplay on a system sound, then osascript beep, then terminal bell.
#   Linux  — paplay/aplay on a system sound, then tput bel, then terminal bell.
#
# Exit codes:
#   0  a bell was played (or the terminal bell was emitted)
#   1  usage / argument error

set -euo pipefail

readonly PROG="${0##*/}"

die() {
  printf '%s: %s\n' "$PROG" "$1" >&2
  exit 1
}

# --- Parse arguments --------------------------------------------------------

count=1
if [[ $# -gt 1 ]]; then
  die "too many arguments; usage: $PROG [count]"
fi
if [[ $# -eq 1 ]]; then
  if [[ ! "$1" =~ ^[0-9]+$ ]]; then
    die "count must be a non-negative integer, got: $1"
  fi
  count="$1"
fi
if [[ "$count" -lt 1 ]]; then
  count=1
fi
if [[ "$count" -gt 10 ]]; then
  count=10
fi

# --- Helpers ----------------------------------------------------------------

terminal_bell() {
  printf '\a' >/dev/tty 2>/dev/null || printf '\a'
}

# Play a single bell using the best available mechanism for this platform.
# Returns 0 on success.
play_one() {
  case "$(uname -s)" in
    Darwin)
      local sound
      for sound in \
        /System/Library/Sounds/Glass.aiff \
        /System/Library/Sounds/Ping.aiff \
        /System/Library/Sounds/Submarine.aiff; do
        if [[ -r "$sound" ]] && command -v afplay >/dev/null 2>&1; then
          afplay "$sound" >/dev/null 2>&1 && return 0
        fi
      done
      if command -v osascript >/dev/null 2>&1; then
        osascript -e 'beep' >/dev/null 2>&1 && return 0
      fi
      ;;
    Linux)
      local sound
      for sound in \
        /usr/share/sounds/freedesktop/stereo/bell.oga \
        /usr/share/sounds/freedesktop/stereo/complete.oga \
        /usr/share/sounds/alsa/Front_Center.wav; do
        if [[ -r "$sound" ]]; then
          if command -v paplay >/dev/null 2>&1; then
            paplay "$sound" >/dev/null 2>&1 && return 0
          fi
          if command -v aplay >/dev/null 2>&1; then
            aplay "$sound" >/dev/null 2>&1 && return 0
          fi
        fi
      done
      if command -v tput >/dev/null 2>&1; then
        tput bel >/dev/null 2>&1 && return 0
      fi
      ;;
  esac
  return 1
}

# --- Ring the bell ----------------------------------------------------------

for ((i = 0; i < count; i++)); do
  if ! play_one; then
    terminal_bell
  fi
  # Small gap between rings so multiple beeps are distinguishable.
  if [[ "$count" -gt 1 && "$i" -lt "$((count - 1))" ]]; then
    sleep 0.3
  fi
done

exit 0
