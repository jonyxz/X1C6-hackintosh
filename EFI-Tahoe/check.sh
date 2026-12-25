#!/bin/bash
# Read-only health check for the X1C6 Tahoe EFI. Prints no serial numbers or MAC addresses.
bad=0
ok()   { echo "OK    $1"; }
warn() { echo "CEK   $1"; bad=$((bad + 1)); }
test_that() { if eval "$2" >/dev/null 2>&1; then ok "$1"; else warn "$1"; fi; }

echo "macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uptime | sed 's/^ *//')"
echo "boot-args: $(sysctl -n kern.bootargs)"
kexts=$(kmutil showloaded --list-only 2>/dev/null)
has() { echo "$kexts" | grep -qi "$1"; }
found() { [ -n "$(ioreg -r -c "$1" -d 1 -w0 2>/dev/null)" ]; }

test_that "macOS Tahoe 26.x" '[ "$(sw_vers -productVersion | cut -d. -f1)" = 26 ]'
for k in Lilu VirtualSMC WhateverGreen AppleALC SimpleHDA ForbiddenItlwm IntelBluetoothFirmware BlueToolFixup VoodooRMI VoodooPS2Controller YogaSMC; do
  test_that "kext $k" "has $k"
done
if has BTLEAdvFixup && has IntelBTPatcher; then warn "BTLEAdvFixup dan IntelBTPatcher aktif bersamaan (rawan panic)"; fi
if has VoodooI2CHID; then
  test_that "VoodooI2CHID versi perbaikan (905F4174)" 'has 905F4174-C94C-3999-83A0-834208E32532'
  test_that "touchscreen terhubung ke driver" 'found VoodooI2CTouchscreenHIDEventDriver'
else
  echo "INFO  touchscreen dimatikan di config ini"
fi
test_that "akselerasi GPU (Metal)" 'system_profiler SPDisplaysDataType | grep -q "Metal"'
test_that "audio internal" 'system_profiler SPAudioDataType | grep -q "Transport: Built-in"'
test_that "WiFi terdeteksi" 'networksetup -listallhardwareports | grep -q "Wi-Fi"'
test_that "Bluetooth menyala" 'system_profiler SPBluetoothDataType | grep -q "State: On"'
test_that "kamera" 'system_profiler SPCameraDataType | grep -qi "camera"'
test_that "baterai" 'pmset -g batt | grep -q "%"'
test_that "trackpad" 'found RMITrackpadFunction'

for k in hibernatemode standby autopoweroff powernap tcpkeepalive; do
  test_that "$k mati (stable.sh)" "! pmset -g custom | awk '\$1 == \"$k\" && \$2 != 0' | grep -q ."
done
test_that "update macOS otomatis mati (stable.sh)" '[ "$(defaults read /Library/Preferences/com.apple.SoftwareUpdate AutomaticallyInstallMacOSUpdates)" = 0 ]'
extra=$(ls /Library/Extensions 2>/dev/null)
[ -n "$extra" ] && echo "INFO  kext di /Library/Extensions (hapus sisa itlwm/hackintosh lama, kext harus dari OpenCore):" $extra

if echo "$(sysctl -n kern.bootargs)" | grep -q -- "-itlawdliwm"; then
  ioreg -l -w0 | grep -E '"ITLAWDLCoex(Stage|Channel|FaultReason|Faults)"|"ItlwmAWDLBuildCheck"' | sed 's/^[ |]*/AIRDROP  /'
fi

panics=$(ls -t /Library/Logs/DiagnosticReports/*.panic /Library/Logs/DiagnosticReports/Kernel*.ips 2>/dev/null)
if [ -z "$panics" ]; then ok "tidak ada laporan kernel panic"; else
  warn "ada $(echo "$panics" | wc -l | tr -d ' ') laporan kernel panic, terbaru:"
  echo "$panics" | head -5
fi
echo "Selesai: $bad hal perlu dicek."
