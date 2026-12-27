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
for k in Lilu VirtualSMC WhateverGreen AppleALC SimpleHDA ForbiddenItlwm IntelBluetoothFirmware BlueToolFixup VoodooRMI YogaSMC; do
  test_that "kext $k" "has $k"
done
# Its bundle ID does not contain the kext name.
test_that "kext VoodooPS2Controller" 'has voodoo.driver.PS2Controller'
if has BTLEAdvFixup && has IntelBTPatcher; then warn "BTLEAdvFixup dan IntelBTPatcher aktif bersamaan (rawan panic)"; fi
if has VoodooI2CHID; then
  test_that "VoodooI2CHID 1.1 dengan patch sleep, Rev 17 (706D1537)" 'has 706D1537-7DDE-3B08-9D14-FA5C255BE560'
  test_that "VoodooInput 1.1.7 untuk touchscreen (5FB48ADD)" 'has 5FB48ADD-FA34-34DC-83B2-E297DA26FC35'
  test_that "gesture touchscreen terpisah dari USB" 'found VoodooI2CPersistentMultitouchInterface'
  test_that "touchscreen terhubung ke driver" 'found VoodooI2CTouchscreenHIDEventDriver'
else
  echo "INFO  touchscreen mati di config ini (normal jika boot dari USB)"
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
# The HighPoint RAID kexts ship with macOS and are harmless.
extra=$(ls /Library/Extensions 2>/dev/null | grep -vxE 'HighPoint(IOP|RR)\.kext')
if [ -z "$extra" ]; then ok "tidak ada kext tambahan di /Library/Extensions"; else
  warn "kext tambahan di /Library/Extensions (kext hackintosh harus dari OpenCore, hapus jika sisa lama):"
  echo "$extra" | sed 's/^/      /'
fi

if echo "$(sysctl -n kern.bootargs)" | grep -q -- "-itlawdliwm"; then
  ioreg -l -w0 | grep -E '"ITLAWDLCoex(Stage|Channel|FaultReason|Faults)"|"ItlwmAWDLBuildCheck"' | sed 's/^[ |]*/AIRDROP  /'
fi

panics=$(ls -t /Library/Logs/DiagnosticReports/*.panic /Library/Logs/DiagnosticReports/Kernel*.ips 2>/dev/null)
if [ -z "$panics" ]; then ok "tidak ada laporan kernel panic"; else
  warn "ada $(echo "$panics" | wc -l | tr -d ' ') laporan kernel panic, terbaru:"
  echo "$panics" | head -5
fi
echo "Selesai: $bad hal perlu dicek."
