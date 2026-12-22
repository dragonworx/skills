#!/usr/bin/env bash
#
# clipboard.sh — read from and write to the system clipboard (text and images).
#
# Commands:
#   read-text                 Print clipboard text to stdout.
#   write-text [TEXT]         Write TEXT (or stdin if omitted) to the clipboard.
#   read-image OUT_FILE       Save the clipboard image to OUT_FILE (PNG).
#   write-image IN_FILE       Put the image file IN_FILE onto the clipboard.
#   info                      Report what kind of content is on the clipboard
#                             (one of: text, image, empty, or a combination).
#
# Platforms:
#   macOS  — native, no dependencies (pbcopy/pbpaste + osascript/AppKit).
#   Linux  — requires wl-clipboard (Wayland) or xclip (X11).
#
# Exit codes:
#   0  success
#   1  usage / argument error
#   2  no matching content on clipboard (e.g. read-image with no image)
#   3  unsupported platform or missing dependency

set -euo pipefail

readonly PROG="${0##*/}"

die() {
  printf '%s: %s\n' "$PROG" "$1" >&2
  exit "${2:-1}"
}

usage() {
  sed -n '3,25p' "$0" | sed 's/^# \{0,1\}//'
  exit "${1:-0}"
}

os_kind() {
  case "$(uname -s)" in
    Darwin) echo macos ;;
    Linux) echo linux ;;
    *) echo other ;;
  esac
}

# ----------------------------------------------------------------------------
# macOS implementation
# ----------------------------------------------------------------------------

macos_read_text() {
  pbpaste
}

macos_write_text() {
  printf '%s' "$1" | pbcopy
}

# Reads clipboard image (any format) and writes it to $CLIPBOARD_FILE as PNG.
macos_read_image() {
  local out="$1"
  CLIPBOARD_FILE="$out" osascript -l JavaScript >/dev/null <<'JXA'
ObjC.import('AppKit');
ObjC.import('Foundation');
function run() {
  const env = $.NSProcessInfo.processInfo.environment;
  const outPath = ObjC.unwrap(env.objectForKey('CLIPBOARD_FILE'));
  const pb = $.NSPasteboard.generalPasteboard;

  let data = pb.dataForType($.NSPasteboardTypePNG);
  if (!data || data.isNil()) {
    const tiff = pb.dataForType($.NSPasteboardTypeTIFF);
    if (tiff && !tiff.isNil()) {
      const rep = $.NSBitmapImageRep.imageRepWithData(tiff);
      data = rep.representationUsingTypeProperties(
        $.NSBitmapImageFileTypePNG, $.NSDictionary.dictionary);
    }
  }
  if (!data || data.isNil()) {
    throw new Error('NO_IMAGE');
  }
  if (!data.writeToFileAtomically($(outPath), true)) {
    throw new Error('WRITE_FAILED');
  }
  return 'ok';
}
JXA
}

# Loads an image file (any format NSImage understands) onto the clipboard.
macos_write_image() {
  local in="$1"
  CLIPBOARD_FILE="$in" osascript -l JavaScript >/dev/null <<'JXA'
ObjC.import('AppKit');
ObjC.import('Foundation');
function run() {
  const env = $.NSProcessInfo.processInfo.environment;
  const inPath = ObjC.unwrap(env.objectForKey('CLIPBOARD_FILE'));
  const img = $.NSImage.alloc.initWithContentsOfFile($(inPath));
  if (!img || img.isNil()) {
    throw new Error('LOAD_FAILED');
  }
  const pb = $.NSPasteboard.generalPasteboard;
  pb.clearContents;
  if (!pb.writeObjects($([img]))) {
    throw new Error('WRITE_FAILED');
  }
  return 'ok';
}
JXA
}

macos_info() {
  osascript -l JavaScript <<'JXA'
ObjC.import('AppKit');
function run() {
  const pb = $.NSPasteboard.generalPasteboard;
  const types = ObjC.deepUnwrap(pb.types) || [];
  const hasImage = types.some((t) => /png|tiff|image/i.test(t));
  const hasText = types.some((t) => /string|utf|text|rtf/i.test(t));
  if (hasImage && hasText) return 'image+text';
  if (hasImage) return 'image';
  if (hasText) return 'text';
  return 'empty';
}
JXA
}

# ----------------------------------------------------------------------------
# Linux implementation (Wayland via wl-clipboard, or X11 via xclip)
# ----------------------------------------------------------------------------

linux_backend() {
  if [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v wl-paste >/dev/null 2>&1; then
    echo wayland
  elif command -v xclip >/dev/null 2>&1; then
    echo xclip
  elif command -v wl-paste >/dev/null 2>&1; then
    echo wayland
  else
    die "no clipboard tool found. Install 'wl-clipboard' (Wayland) or 'xclip' (X11)." 3
  fi
}

linux_read_text() {
  case "$(linux_backend)" in
    wayland) wl-paste --no-newline ;;
    xclip) xclip -selection clipboard -o ;;
  esac
}

linux_write_text() {
  case "$(linux_backend)" in
    wayland) printf '%s' "$1" | wl-copy ;;
    xclip) printf '%s' "$1" | xclip -selection clipboard ;;
  esac
}

linux_read_image() {
  local out="$1"
  case "$(linux_backend)" in
    wayland)
      if ! wl-paste --type image/png >"$out" 2>/dev/null || [[ ! -s "$out" ]]; then
        rm -f "$out"
        die "no image on clipboard" 2
      fi
      ;;
    xclip)
      if ! xclip -selection clipboard -t image/png -o >"$out" 2>/dev/null || [[ ! -s "$out" ]]; then
        rm -f "$out"
        die "no image on clipboard" 2
      fi
      ;;
  esac
}

linux_write_image() {
  local in="$1"
  local mime
  case "$in" in
    *.png) mime=image/png ;;
    *.jpg | *.jpeg) mime=image/jpeg ;;
    *.gif) mime=image/gif ;;
    *.bmp) mime=image/bmp ;;
    *.webp) mime=image/webp ;;
    *) mime=image/png ;;
  esac
  case "$(linux_backend)" in
    wayland) wl-copy --type "$mime" <"$in" ;;
    xclip) xclip -selection clipboard -t "$mime" -i <"$in" ;;
  esac
}

linux_info() {
  local targets
  case "$(linux_backend)" in
    wayland) targets="$(wl-paste --list-types 2>/dev/null || true)" ;;
    xclip) targets="$(xclip -selection clipboard -t TARGETS -o 2>/dev/null || true)" ;;
  esac
  local hasImage=false hasText=false
  grep -qi 'image/' <<<"$targets" && hasImage=true
  grep -qiE 'text/|utf|string' <<<"$targets" && hasText=true
  if $hasImage && $hasText; then
    echo 'image+text'
  elif $hasImage; then
    echo image
  elif $hasText; then
    echo text
  else
    echo empty
  fi
}

# ----------------------------------------------------------------------------
# Dispatch
# ----------------------------------------------------------------------------

main() {
  local cmd="${1:-}"
  [[ -z "$cmd" ]] && usage 1
  shift || true

  local kind
  kind="$(os_kind)"
  [[ "$kind" == "other" ]] && die "unsupported platform: $(uname -s)" 3

  case "$cmd" in
    read-text)
      "${kind}_read_text"
      ;;
    write-text)
      local text
      if [[ $# -gt 0 ]]; then
        text="$*"
      else
        text="$(cat)"
      fi
      "${kind}_write_text" "$text"
      ;;
    read-image)
      [[ $# -eq 1 ]] || die "read-image requires an output file path" 1
      if ! "${kind}_read_image" "$1" 2>/tmp/.clipboard_err; then
        if grep -q 'NO_IMAGE' /tmp/.clipboard_err 2>/dev/null; then
          rm -f /tmp/.clipboard_err "$1"
          die "no image on clipboard" 2
        fi
        cat /tmp/.clipboard_err >&2 2>/dev/null || true
        rm -f /tmp/.clipboard_err
        exit 1
      fi
      rm -f /tmp/.clipboard_err
      printf 'Saved clipboard image to %s\n' "$1"
      ;;
    write-image)
      [[ $# -eq 1 ]] || die "write-image requires an input file path" 1
      [[ -f "$1" ]] || die "file not found: $1" 1
      "${kind}_write_image" "$1"
      printf 'Copied %s to clipboard\n' "$1"
      ;;
    info)
      "${kind}_info"
      ;;
    -h | --help | help)
      usage 0
      ;;
    *)
      die "unknown command: $cmd (try --help)" 1
      ;;
  esac
}

main "$@"
