#!/bin/bash
# Makes the Tahoe interface lighter. "bash light.sh" applies, "bash light.sh undo" restores.
# Run as the normal user, not with sudo: these are per-user settings.
state="$HOME/.x1c6-light-undo.sh"
[ "$(id -u)" = 0 ] && { echo "Jalankan tanpa sudo."; exit 1; }
[ "$(sw_vers -productVersion | cut -d. -f1)" = 26 ] || { echo "Skrip ini hanya untuk macOS Tahoe 26."; exit 1; }

restart_ui() { killall Dock WindowManager 2>/dev/null; echo "Logout lalu login supaya semua perubahan berlaku."; }

if [ "$1" = undo ]; then
  [ -f "$state" ] || { echo "Belum ada perubahan untuk dikembalikan."; exit 1; }
  # Keep the undo file if any step fails, so it can be run again.
  bash -e "$state" || { echo "Undo belum lengkap. Beri Terminal izin Full Disk Access, lalu ulangi."; exit 1; }
  rm "$state"; echo "Pengaturan lama dikembalikan."; restart_ui; exit 0
fi
[ -f "$state" ] && { echo "Sudah diterapkan. Jalankan 'bash light.sh undo' dulu."; exit 1; }
echo "# undo for light.sh" > "$state" || exit 1

# set_pref <domain> <key> <type> <value>: change one setting and record how to restore it
set_pref() {
  local old undo
  if old=$(defaults read "$1" "$2" 2>/dev/null); then
    if [ "$3" = bool ]; then [ "$old" = 1 ] && old=true || old=false; fi
    undo="defaults write $1 $2 -$3 $old"
  else
    undo="defaults delete $1 $2"
  fi
  if defaults write "$1" "$2" "-$3" "$4" 2>/dev/null; then echo "$undo" >> "$state"; echo "OK    $2"
  else echo "GAGAL $2"; return 1; fi
}

manual=0
set_pref com.apple.universalaccess reduceTransparency bool true || manual=1
set_pref com.apple.universalaccess reduceMotion bool true || manual=1
set_pref NSGlobalDomain NSAutomaticWindowAnimationsEnabled bool false
set_pref com.apple.dock launchanim bool false
set_pref com.apple.dock mineffect string scale
set_pref com.apple.dock expose-animation-duration float 0.1
set_pref com.apple.WindowManager StandardHideWidgets bool true

if [ "$manual" = 1 ]; then
  echo "Nyalakan manual: System Settings > Accessibility > Display > Reduce transparency, dan Accessibility > Motion > Reduce motion."
fi
restart_ui
