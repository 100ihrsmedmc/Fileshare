#!/usr/bin/env bash
# iphone-cable.sh — move files between a USB-connected iPhone and this Android
# phone, without root and without a jailbreak.
#
# It drives pymobiledevice3 ("adb for iOS"), which speaks Apple's own protocols
# over the cable: usbmux -> lockdown -> AFC (media) or house_arrest (app
# Documents).
#
# Requires Termux from F-Droid. Run "./iphone-cable.sh setup" once, then
# "./iphone-cable.sh doctor".
set -uo pipefail

BUNDLE_ID="${FILESHARE_BUNDLE:-dev.ihrsmed.fileshare}"
PHOTO_DEST="${PHOTO_DEST:-$HOME/storage/shared/Pictures/iPhone}"

say() { printf '%s\n' "$*"; }
die() { printf 'x %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'USAGE'
Usage: iphone-cable.sh <command> [args]

  setup                 install the tools in Termux (once)
  grant                 grant Termux access to the iPhone over USB (once per plug)
  doctor                check everything and list the connected iPhone
  pair                  pair with the iPhone (tap Trust on the iPhone)
  ls [dir]              list /var/mobile/Media on the iPhone (default "/")
  pull <remote> <local> copy a file or folder OFF the iPhone
  push <local> <remote> copy a file or folder ONTO the iPhone (media area)
  photos [local-dir]    copy the whole DCIM folder (photos + videos) off the iPhone
  apps                  list installed apps (find a bundle id)
  inbox                 show files inside the Fileshare app on the iPhone
  to-app <file...>      push files into the Fileshare app's Documents on the iPhone
  from-app <remote> <local>
                        pull files out of the Fileshare app's Documents
  webdav                serve the Fileshare app folder over the cable, for a browser

Examples
  ./iphone-cable.sh setup && ./iphone-cable.sh grant && ./iphone-cable.sh pair
  ./iphone-cable.sh photos ~/Pictures/iPhone
  ./iphone-cable.sh to-app ~/Download/report.pdf
USAGE
}

need_pymd() {
  command -v pymobiledevice3 >/dev/null 2>&1 ||
    die "pymobiledevice3 is missing — run: $0 setup"
}

need_device() {
  need_pymd
  local found
  found="$(pymobiledevice3 usbmux list 2>/dev/null | grep -c 'UniqueDeviceID' || true)"
  if [ "${found:-0}" -lt 1 ]; then
    say "No iPhone seen. Order of operations:"
    say "  1) plug the iPhone in with an OTG adapter / USB-C cable"
    say "  2) unlock the iPhone and keep it unlocked"
    say "  3) run: $0 grant   (grants Termux access to the USB device)"
    say "  4) if still nothing, start usbmuxd on the granted device: see docs/CABLE.md"
    exit 2
  fi
}

cmd_setup() {
  command -v pkg >/dev/null 2>&1 || die "run this inside Termux (from F-Droid)"
  pkg update -y || true
  pkg install -y python clang make pkg-config libimobiledevice usbmuxd termux-api ||
    die "package install failed"
  pip install --upgrade pymobiledevice3 || die "pip install failed"
  say "done. Next: $0 grant"
}

cmd_grant() {
  command -v termux-usb >/dev/null 2>&1 ||
    die "termux-usb is missing — install the termux-api package"
  say "Requesting USB access for the iPhone..."
  termux-usb -l || true
  say ""
  say "Pick the line that is not a hub, then run:"
  say "  termux-usb -r -e \"usbmuxd -f -v\" <device>"
  say "(keeps usbmuxd attached to the granted file descriptor)"
}

cmd_doctor() {
  say "python:          $(command -v python3 || command -v python || echo missing)"
  say "pymobiledevice3: $(command -v pymobiledevice3 || echo missing)"
  say "idevicepair:     $(command -v idevicepair || echo missing)"
  say "usbmuxd:         $(command -v usbmuxd || echo missing)"
  say ""
  if command -v pymobiledevice3 >/dev/null 2>&1; then
    pymobiledevice3 usbmux list || true
  fi
}

cmd_pair() {
  need_device
  command -v idevicepair >/dev/null 2>&1 ||
    die "idevicepair is missing — run: $0 setup"
  idevicepair pair || die "pairing failed — unlock the iPhone and tap Trust"
  idevicepair validate && say "paired."
}

cmd_ls() {
  need_device
  pymobiledevice3 afc ls "${1:-/}"
}

cmd_pull() {
  need_device
  [ $# -ge 1 ] || die "usage: $0 pull <remote> [local]"
  pymobiledevice3 afc pull "$1" "${2:-.}" --ignore-errors
}

cmd_push() {
  need_device
  [ $# -ge 2 ] || die "usage: $0 push <local> <remote>"
  pymobiledevice3 afc push "$1" "$2"
}

cmd_photos() {
  need_device
  local dest="${1:-$PHOTO_DEST}"
  mkdir -p "$dest" || die "cannot create $dest"
  say "Copying DCIM from the iPhone to $dest ..."
  pymobiledevice3 afc pull DCIM "$dest" --ignore-errors
  say "done: $(find "$dest" -type f | wc -l) file(s)"
}

cmd_apps() {
  need_device
  pymobiledevice3 apps list --type User
}

cmd_inbox() {
  need_device
  printf 'ls /\n' | pymobiledevice3 apps afc "$BUNDLE_ID" --documents
}

cmd_to_app() {
  need_device
  [ $# -ge 1 ] || die "usage: $0 to-app <file...>"
  local file
  for file in "$@"; do
    [ -e "$file" ] || { say "skip (missing): $file"; continue; }
    pymobiledevice3 apps push "$BUNDLE_ID" "$file" / --documents ||
      die "push failed: $file (is Fileshare installed on the iPhone?)"
    say "sent: $(basename "$file")"
  done
}

cmd_from_app() {
  need_device
  [ $# -ge 2 ] || die "usage: $0 from-app <remote> <local>"
  pymobiledevice3 apps pull "$BUNDLE_ID" "$1" "$2" --documents
}

cmd_webdav() {
  need_device
  say "Open the printed http://127.0.0.1:<port> address in a browser on this phone."
  pymobiledevice3 apps webdav "$BUNDLE_ID" --documents
}

command="${1:-}"
[ -n "$command" ] || { usage; exit 1; }
shift || true

case "$command" in
  setup) cmd_setup "$@" ;;
  grant) cmd_grant "$@" ;;
  doctor) cmd_doctor "$@" ;;
  pair) cmd_pair "$@" ;;
  ls) cmd_ls "$@" ;;
  pull) cmd_pull "$@" ;;
  push) cmd_push "$@" ;;
  photos) cmd_photos "$@" ;;
  apps) cmd_apps "$@" ;;
  inbox) cmd_inbox "$@" ;;
  to-app) cmd_to_app "$@" ;;
  from-app) cmd_from_app "$@" ;;
  webdav) cmd_webdav "$@" ;;
  -h | --help | help) usage ;;
  *) usage; exit 1 ;;
esac
