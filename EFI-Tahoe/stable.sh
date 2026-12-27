#!/bin/bash
# Post-install macOS settings: avoid known hackintosh sleep and update problems, and set up trackpad gestures.
# "bash stable.sh" applies, "bash stable.sh undo" restores. Asks for the password through sudo.
# Safe to run again, for example after a macOS update: the undo file keeps the original values.
state="$HOME/.x1c6-stable-undo.sh"
su_plist=/Library/Preferences/com.apple.SoftwareUpdate
[ "$(id -u)" = 0 ] && { echo "Jalankan tanpa sudo, password akan diminta."; exit 1; }
[ "$(sw_vers -productVersion | cut -d. -f1)" = 26 ] || { echo "Skrip ini hanya untuk macOS Tahoe 26."; exit 1; }

if [ "$1" = undo ]; then
  [ -f "$state" ] || { echo "Belum ada perubahan untuk dikembalikan."; exit 1; }
  # Keep the undo file if any step fails, so it can be run again.
  bash -e "$state" || { echo "Undo belum lengkap, ulangi."; exit 1; }
  rm "$state"; echo "Pengaturan lama dikembalikan."; exit 0
fi
sudo -v || exit 1
rerun=0; [ -f "$state" ] && rerun=1
[ "$rerun" = 1 ] || echo "# undo for stable.sh" > "$state" || exit 1
# remember <setting> <undo command>: keep only the first, original value
remember() { grep -qF -- "$1 " <(sed 's/$/ /' "$state") || echo "$2" >> "$state"; }
fail=0

# Battery (-b) and charger (-c) profiles can differ, so save and restore each one.
custom=$(pmset -g custom)
for key in hibernatemode standby autopoweroff powernap tcpkeepalive; do
  for profile in "b:Battery Power:" "c:AC Power:"; do
    flag=${profile%%:*}
    old=$(echo "$custom" | awk -v p="${profile#*:}" -v k="$key" '/^[^ ].*:$/ {on = ($0 == p)} on && $1 == k {print $2}')
    [ -z "$old" ] && continue
    [ "$old" = 0 ] && { echo "OK    $key ($flag) sudah 0"; continue; }
    # Hibernation may have been turned on by hand after testing it.
    if [ "$key" = hibernatemode ] && [ "$rerun" = 1 ] && kmutil showloaded --list-only 2>/dev/null | grep -q HibernationFixup; then
      echo "INFO  hibernatemode ($flag) $old dibiarkan (matikan: sudo pmset -a hibernatemode 0)"; continue
    fi
    if sudo pmset "-$flag" "$key" 0; then remember "pmset -$flag $key" "sudo pmset -$flag $key $old"; echo "OK    $key ($flag) $old -> 0"
    else echo "GAGAL $key ($flag)"; fail=1; fi
  done
done

# A new build can be unsupported by the Wi-Fi kext. Update checks and security data stay on.
for key in AutomaticDownload AutomaticallyInstallMacOSUpdates; do
  if old=$(defaults read "$su_plist" "$key" 2>/dev/null); then
    [ "$old" = 1 ] && old=true || old=false
    undo="sudo defaults write $su_plist $key -bool $old"
  else
    undo="sudo defaults delete $su_plist $key"
  fi
  if sudo defaults write "$su_plist" "$key" -bool false; then remember "$su_plist $key" "$undo"; echo "OK    $key mati"
  else echo "GAGAL $key"; fail=1; fi
done
# Trackpad and mouse, per user. TrackPoint speed is set in the EFI, in the Info.plist of VoodooRMI.kext.
# pref <domain> <key> <int|bool> <0|1|2>, domain "-currentHost" is the per-machine part of the global domain
changed=0
pref() {
  local old undo new=$4 dom=("$1") host=()
  [ "$1" = -currentHost ] && { host=(-currentHost); dom=(-g); }
  old=$(defaults "${host[@]}" read "${dom[@]}" "$2" 2>/dev/null)
  [ "$old" = "$4" ] && return
  # defaults prints 1 and 0 for booleans but only accepts true and false
  if [ "$3" = bool ]; then
    [ "$new" = 1 ] && new=true || new=false
    [ "$old" = 1 ] && old=true; [ "$old" = 0 ] && old=false
  fi
  if [ -n "$old" ]; then undo="write ${dom[*]} $2 -$3 $old"; else undo="delete ${dom[*]} $2"; fi
  if defaults "${host[@]}" write "${dom[@]}" "$2" "-$3" "$new"; then
    remember "${dom[*]} $2" "defaults ${host[*]} $undo"; changed=$((changed + 1))
  else echo "GAGAL $2"; fail=1; fi
}
for d in com.apple.AppleMultitouchTrackpad com.apple.driver.AppleBluetoothMultitouch.trackpad; do
  pref $d Clicking bool 1                              # tap to click
  pref $d TrackpadRightClick bool 1                    # two-finger tap: right click
  pref $d TrackpadThreeFingerDrag bool 1
  pref $d TrackpadThreeFingerHorizSwipeGesture int 0   # three fingers drag, four fingers swipe
  pref $d TrackpadThreeFingerVertSwipeGesture int 0
  pref $d TrackpadFourFingerHorizSwipeGesture int 2
  pref $d TrackpadFourFingerVertSwipeGesture int 2
done
pref -currentHost com.apple.mouse.tapBehavior int 1
pref -currentHost com.apple.trackpad.enableSecondaryClick bool 1
pref -currentHost com.apple.trackpad.threeFingerDragGesture bool 1
pref -currentHost com.apple.trackpad.threeFingerHorizSwipeGesture int 0
pref -currentHost com.apple.trackpad.threeFingerVertSwipeGesture int 0
pref -currentHost com.apple.trackpad.fourFingerHorizSwipeGesture int 2
pref -currentHost com.apple.trackpad.fourFingerVertSwipeGesture int 2
pref -g com.apple.swipescrolldirection bool 0          # natural scrolling off, for mouse, TrackPoint and trackpad
pref com.apple.dock showMissionControlGestureEnabled bool 1
pref com.apple.dock showAppExposeGestureEnabled bool 1
if [ "$changed" = 0 ]; then echo "OK    trackpad dan mouse sudah sesuai"; else
  /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
  echo "OK    trackpad dan mouse: $changed pengaturan diubah"
fi

[ "$fail" = 0 ] && echo "Selesai. Restart, lalu jalankan: bash check.sh" || echo "Ada yang gagal, lihat baris GAGAL."
exit "$fail"
