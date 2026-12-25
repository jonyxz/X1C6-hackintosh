#!/bin/bash
# Post-install macOS settings that avoid known hackintosh sleep and update problems.
# "bash stable.sh" applies, "bash stable.sh undo" restores. Asks for the password through sudo.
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
[ -f "$state" ] && { echo "Sudah diterapkan. Jalankan 'bash stable.sh undo' dulu."; exit 1; }
sudo -v || exit 1
echo "# undo for stable.sh" > "$state" || exit 1
fail=0

# Battery (-b) and charger (-c) profiles can differ, so save and restore each one.
custom=$(pmset -g custom)
for key in hibernatemode standby autopoweroff powernap tcpkeepalive; do
  for profile in "b:Battery Power:" "c:AC Power:"; do
    flag=${profile%%:*}
    old=$(echo "$custom" | awk -v p="${profile#*:}" -v k="$key" '/^[^ ].*:$/ {on = ($0 == p)} on && $1 == k {print $2}')
    [ -z "$old" ] && continue
    [ "$old" = 0 ] && { echo "OK    $key ($flag) sudah 0"; continue; }
    if sudo pmset "-$flag" "$key" 0; then echo "sudo pmset -$flag $key $old" >> "$state"; echo "OK    $key ($flag) $old -> 0"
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
  if sudo defaults write "$su_plist" "$key" -bool false; then echo "$undo" >> "$state"; echo "OK    $key mati"
  else echo "GAGAL $key"; fail=1; fi
done
[ "$fail" = 0 ] && echo "Selesai. Restart, lalu jalankan: bash check.sh" || echo "Ada yang gagal, lihat baris GAGAL."
exit "$fail"
