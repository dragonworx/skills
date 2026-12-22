#!/usr/bin/env bash
# Copy skills from skills/ into a Claude Code skills folder.
#   ./install.sh                     every skill, into ~/.claude/skills
#   ./install.sh todo bell           only the skills named
#   ./install.sh --to <dir> [skill]  another folder, e.g. <project>/.claude/skills
# Files already there with the same name are overwritten; other files are left alone.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
dest="$HOME/.claude/skills"
if [ "${1:-}" = "--to" ]; then dest=${2:?usage: ./install.sh --to <dir> [skill...]}; shift 2; fi
if [ $# -eq 0 ]; then
  for d in "$here"/skills/*/; do d=${d%/}; set -- "$@" "${d##*/}"; done
fi
mkdir -p "$dest"
for s in "$@"; do
  [ -f "$here/skills/$s/SKILL.md" ] || { echo "install.sh: no skill named '$s'" >&2; exit 1; }
  cp -R "$here/skills/$s" "$dest/"
  echo "installed $s -> $dest/$s"
done
