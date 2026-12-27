# EFI Tahoe untuk ThinkPad X1 Carbon Gen 6 (20KG)

OpenCore 1.0.8, target macOS Tahoe 26.7.x, SMBIOS `MacBookPro16,3`.

## Pakai yang mana?

| Folder | Pasang di | Kegunaan |
|---|---|---|
| [`Internal/EFI`](Internal/EFI) | Partisi EFI disk internal | **Dipakai sehari-hari.** Touchscreen dan dukungan hibernate aktif. |
| [`USB/EFI`](USB/EFI) | Partisi flashdisk (FD) | Untuk instalasi dan penyelamat. Touchscreen mati supaya paling aman. |

Setiap folder berisi satu `config.plist` yang langsung dipakai OpenCore. Tidak ada file yang perlu diganti namanya.

| | Internal | USB |
|---|---|---|
| Menu OpenCore | Tersembunyi, tahan **Esc** atau **Alt** saat logo Lenovo muncul | Tampil 10 detik |
| Touchscreen | Aktif | Mati |
| Hibernate | Didukung, dinyalakan lewat `pmset` | Mati |
| WiFi, audio, trackpad, Bluetooth | Aktif | Aktif |
| AirDrop | Mati | Mati |

**Jangan menimpa EFI yang sudah jalan dengan `config.plist` dari repo.** Serial di repo kosong, jadi isi dulu identitas Anda (langkah 3).

## Status

Dicek 27 Desember 2026 di macOS Tahoe 26.7.5 (25G450):

- Config USB sudah berhasil boot. GPU, audio, WiFi, Bluetooth, kamera, baterai, dan trackpad terdeteksi.
- Boot dari disk internal, menu tersembunyi, dan tombol Fn sudah berfungsi.
- Ada satu kernel panic dari driver WiFi, lihat [Patch driver WiFi](#patch-driver-wifi), dan dua dari touchscreen 1.1 saat bangun dari sleep, lihat [Touchscreen](#touchscreen).
- Touchscreen Rev 17 (versi 1.1 dengan patch sleep buatan sendiri) sudah boot dan 1 kali bangun dari sleep tanpa panic. Scroll dan zoom dua jari tetap jalan setelah bangun. Masih perlu tes sleep lebih lama dan berulang. Cadangannya versi 1.0, yang 4 kali bangun tanpa panic.
- Driver WiFi yang di-patch sudah berhasil boot, tetapi belum terbukti stabil untuk pemakaian lama.
- Belum dites: hibernate, dan shutdown berulang dengan touchscreen aktif.

## Langkah instalasi

1. Backup data (Time Machine) dan simpan EFI lama di tempat lain.
2. Atur BIOS:
   - Secure Boot: `Disabled`
   - Config > Power > Sleep State: `Linux`
   - Config > Thunderbolt 3 > BIOS Assist Mode: `Disabled`
   - Config > Thunderbolt 3 > Security Level: `No Security`
   - **Jangan matikan controller Thunderbolt.** Jalur USB 3 di port USB-C lewat controller itu.
3. Buat serial baru untuk `MacBookPro16,3` dengan GenSMBIOS. Isi `SystemSerialNumber`, `MLB`, `SystemUUID`, dan `ROM` dengan nilai yang **sama** di kedua `config.plist`. Serial `MacBookPro15,2` yang lama tidak cocok dengan model ini. Jangan commit serial ke repo publik.
4. Buat USB installer Tahoe dengan `createinstallmedia`.
5. Salin folder `USB/EFI` ke partisi EFI flashdisk.
6. Boot dari USB (**F12**), pilih **Reset NVRAM** sekali, lalu instal.
7. Cek WiFi, Bluetooth, audio, trackpad, dan USB-C. Jalankan `bash stable.sh`, restart, lalu `bash check.sh`. Setelah itu sleep/wake 10 kali.
8. Jika stabil, salin folder `Internal/EFI` ke partisi EFI disk internal. Cabut USB, restart, tes touchscreen, lalu shutdown dan restart minimal 5 kali.
9. Simpan USB sebagai penyelamat. Jika internal bermasalah, colokkan USB, tekan **F12**, lalu pilih USB.

## Touchscreen

Touchscreen X1C6 yang tercatat di Linux memakai USB (Raydium `2386:4328` atau ELAN `04f3:2b23`). Di Tahoe, `VoodooI2CHID` standar bisa kernel panic saat shutdown pada touchscreen USB. EFI internal memakai versi 1.1 (Rev 16) dengan patch sleep (Rev 17), dari [fork XPS 9560](https://github.com/ganzo-ok/VoodooI2CHID_XPS_9560), yang dites pembuatnya di Tahoe 26.7.1.

- Fungsi: sentuh satu jari, drag, klik kanan dengan tekan lama, serta scroll dan zoom dua jari.
- **Jangan pakai versi 1.1 asli.** Di X1C6, sleep biasa berakhir dengan panic di `IOHIDDevice::didTerminate + 0x1e` saat bangun (dua kali). Perbaikan bawaan 1.1 hanya untuk shutdown.
- **Patch Rev 17:** di versi asli, perangkat gesture menempel pada touchscreen USB dan ikut dihancurkan saat USB terlepas. Itu yang memicu panic. Rev 17 menempelkannya ke `IOResources`, membuatnya sekali per boot, dan memakainya lagi saat touchscreen tersambung kembali. Kode dan cara build ada di [`patches/`](patches).
- Tidak ada: scroll satu jari seperti di Windows, dan geser dari tepi layar.
- Versi ini memakai `Kexts/VoodooInput.kext` dari rilis 1.1, yang juga dipakai trackpad. `VoodooInput` di dalam `VoodooRMI.kext` harus tidak aktif di config internal. Config USB tetap memakai yang di dalam `VoodooRMI.kext`.
- Untuk kembali ke versi 1.0, ambil `VoodooI2CHID.kext` dan `config.plist` dari commit `e8cb4da`, lalu isi lagi serialnya.
- Jika muncul panic saat shutdown atau sleep, boot dari USB, lalu di config internal nonaktifkan `VoodooI2CHID.kext`, `VoodooI2C.kext`, `VoodooGPIO.kext`, dan `VoodooI2CServices.kext` di `Kernel > Add`.

## USB-C dan Thunderbolt

- Perangkat Thunderbolt (dock TB3, eGPU, SSD TB3) tidak jalan. Drivernya diblokir karena dilaporkan membuat X1C6 hang di Tahoe.
- Charging dan perangkat USB 2 lewat USB-C seharusnya normal.
- Perangkat USB 3.1 Gen2 mungkin tidak terdeteksi saat dicolok ketika macOS sudah jalan. Colokkan sebelum menyalakan laptop.

## Patch driver WiFi

`ForbiddenItlwm` 0.8.0-alpha.2 di repo ini **bukan binary asli**. Ada 14 byte yang diubah untuk mencegah kernel panic di `ieee80211_input_ba_gap_timeout`. Panic itu terjadi jika timer masih berjalan setelah sesi Block Ack ditutup dan buffer-nya (`ba_buf`) sudah kosong. Dengan patch ini, fungsi langsung keluar jika buffer kosong. Patch belum lama dites.

| | Isi |
|---|---|
| Offset file | `0x143ca` |
| Asli | `41 ff 86 e4 18 00 00 e8 9a 53 00 00 89 c3` |
| Patch | `49 8b 57 08 48 85 d2 0f 84 9f 00 00 00 90` |
| SHA-256 asli | `e3837702665406cc9725c483ee27e1833a8177cc61d9f948a28325bf744813f3` |
| SHA-256 patch | `c1e627072a6380616816cb2e6dcc29e4b3bd1c8229ac53fabc4cdbffb621b275` |

Offset ini hanya berlaku untuk versi tersebut. Saat memperbarui kext, cek dulu apakah bug sudah diperbaiki di [kode sumbernya](https://github.com/retropineaple/ForbiddenItlwm/blob/main/itl80211/openbsd/net80211/ieee80211_input.c).

## Sebelum update macOS

Siapkan USB penyelamat dulu. Lalu cek di [catatan rilis ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm/releases) bahwa build baru sudah didukung. Jika belum, tunda update.

## Pemeriksaan dan kernel panic

`check.sh` hanya membaca status, tidak mengubah apa pun, dan tidak menampilkan serial. Jalankan dengan `bash check.sh` setelah setiap naik tahap. Laporan panic dari sebelum perbaikan WiFi dan touchscreen (28 Desember 2026, 05:49) hanya ditulis sebagai `INFO`.

Jika boot gagal, boot dari USB berisi EFI lama. Laporan panic ada di `/Library/Logs/DiagnosticReports/`, atau file `panic-*.txt` di partisi EFI.

## Pengaturan macOS setelah boot pertama

`bash stable.sh` mengurangi risiko gagal wake dan panic saat sleep, dan mengatur gesture trackpad. `bash stable.sh undo` mengembalikan nilai lama. Skrip aman dijalankan ulang, misalnya setelah update macOS: nilai asli tetap tersimpan, dan hibernate yang sudah Anda nyalakan sendiri tidak dimatikan.

| Pengaturan | Alasan | Akibat |
|---|---|---|
| `hibernatemode`, `standby`, `autopoweroff` = 0 | Hibernasi rawan gagal di hackintosh | Data yang belum disimpan hilang jika baterai habis saat sleep |
| `powernap`, `tcpkeepalive` = 0 | Laptop tidak bangun sendiri saat sleep | Find My tidak bekerja saat sleep |
| Unduh dan instal update macOS otomatis = mati | Build baru bisa belum didukung driver WiFi | Update harus dijalankan manual, termasuk update keamanan |
| Trackpad: tap untuk klik, tap dua jari untuk klik kanan, geser tiga jari untuk drag, geser empat jari untuk pindah desktop dan Mission Control | Pengaturan yang dipakai di laptop ini | Geser tiga jari tidak lagi untuk pindah desktop |
| Natural scrolling = mati | Arah scroll seperti di Windows | Berlaku untuk mouse, TrackPoint, dan trackpad |

Kecepatan TrackPoint diatur di EFI, bukan di `stable.sh`: `TrackpointMultiplier` (10) dan `TrackpointScrollMultiplierX/Y` (30) di `VoodooRMI.kext/Contents/Info.plist`. Kecepatan pointer mouse memakai bawaan macOS.

Jangan pasang kext lewat installer atau ke `/Library/Extensions`, dan jangan pasang HeliPort atau `itlwm` lagi. Semua kext dimuat oleh OpenCore.

## Hibernate (eksperimental)

Config internal memuat `HibernationFixup` 1.5.4 dengan `HibernateMode` = `NVRAM`. Config USB tidak mendukung hibernate. Hibernate baru menyala setelah diatur lewat `pmset`.

1. Boot dari internal dan pastikan semuanya normal. Simpan semua pekerjaan.
2. Tes 3 kali. Tunggu laptop mati, lalu tekan tombol power:

   ```bash
   sudo pmset -a hibernatemode 25
   pmset sleepnow
   ```

3. Jika selalu berhasil, pakai mode ini. Sleep tetap cepat, dan isi RAM juga disimpan ke disk untuk berjaga-jaga jika baterai habis:

   ```bash
   sudo pmset -a hibernatemode 3 standby 0 autopoweroff 0
   ```

Jika gagal, tahan tombol power 10 detik, lalu nyalakan lagi. Jika tetap macet, tahan **Esc** saat boot dan pilih **Reset NVRAM**. Setelah masuk macOS, jalankan `sudo pmset -a hibernatemode 0`.

`check.sh` menerima hibernate yang menyala selama `HibernationFixup` termuat. Tanpa kext itu, `hibernatemode` ditandai `CEK`.

## iCloud, iMessage, dan FaceTime

Siapkan identitas laptop sebelum login ke akun Apple:

- `SystemSerialNumber`, `MLB`, dan `SystemUUID` dibuat dengan GenSMBIOS untuk `MacBookPro16,3`, dan nilainya sama di config internal dan USB.
- `ROM` diisi alamat MAC Ethernet bawaan (`en0`), tanpa titik dua. Nilai di repo (`112233445566`) hanya contoh dan harus diganti.
- Serial harus **tidak ditemukan** di [checkcoverage.apple.com](https://checkcoverage.apple.com). Jika ternyata milik Mac sungguhan, buat serial baru.
- Jangan mengganti identitas ini setelah login, dan jangan commit nilainya ke repo.

Pengaturan ini tidak menjamin login atau aktivasi berhasil, karena keputusannya ada di server Apple.

## Tombol Fn

Pasang [ThinkPad Assistant](https://github.com/MSzturc/ThinkpadAssistant/releases) 1.9.2 supaya tombol Fn seperti F4, F7, F8, F9, dan Fn+Space berfungsi. Sudah dites di Tahoe 26.7.5. EFI tidak perlu diubah.

Aplikasi ini tidak diverifikasi Apple, jadi macOS akan memblokirnya saat pertama dibuka. Klik **Done**, lalu buka System Settings > Privacy & Security dan pilih **Open Anyway**. Setelah itu centang **Launch on Login** di menu bar.

## Meringankan Tahoe

`bash light.sh` mematikan transparansi, animasi, dan widget desktop. `bash light.sh undo` mengembalikan pengaturan sebelumnya. Jalankan tanpa `sudo`, setelah Tahoe stabil. EFI tidak diubah.

## Perubahan dari EFI lama

- `itlwm` diganti `ForbiddenItlwm` 0.8.0-alpha.2 (fork AirportItlwm). HeliPort tidak dipakai lagi.
- AirDrop tidak dipakai. `BTLEAdvFixup` tercantum tetapi mati. **Jangan aktifkan bersamaan dengan `IntelBTPatcher`, karena bisa kernel panic.**
- Ditambah `SimpleHDA` karena Tahoe menghapus AppleHDA, dan `RestrictEvents` untuk update OTA.
- Dihapus: `AppleIntelCFLGraphicsFramebuffer`, `Sinetek-rtsx`, `NVMeFix`. `HibernationFixup` hanya ada di config internal.
- `NVMeFix` tidak dipakai karena rilis 1.1.3 punya potensi korupsi memori. Perbaikannya tercatat di 1.1.4, yang belum dirilis per 27 Desember 2026.
- Semua SSDT dan patch Thunderbolt dihapus. `AppleThunderboltNHI` diblokir di Tahoe.
- `VoodooI2CHID` diganti versi yang memperbaiki panic shutdown touchscreen USB.
- `SecureBootModel` = `Disabled`, syarat update OTA dengan `revpatch=sbvmm`.

## Sumber

- Pengaturan Tahoe dan `SSDT-XHC1.aml`: [SanketRohilla/ThinkPad-X1C6-Hackintosh](https://github.com/SanketRohilla/ThinkPad-X1C6-Hackintosh)
- WiFi dan AirDrop: [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm)
- Audio: [SimpleHDA](https://github.com/laobamac/SimpleHDA)
- OpenCore, Lilu, dan kext lain: [Acidanthera](https://github.com/acidanthera), [Dortania builds](https://github.com/dortania/build-repo)
