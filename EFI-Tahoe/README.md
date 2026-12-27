# EFI Tahoe untuk ThinkPad X1 Carbon Gen 6 (20KG)

OpenCore 1.0.8, target macOS Tahoe 26.7.x, SMBIOS `MacBookPro16,3`.

**Status: config aman sudah jalan di macOS Tahoe 26.7.5 (25G450), dicek 27 Desember 2026.** Menurut `check.sh`, kext utama termuat, GPU, audio, WiFi, Bluetooth, kamera, baterai, dan trackpad terdeteksi. Ada satu kernel panic dari driver WiFi pada hari yang sama, lihat [Patch driver WiFi](#patch-driver-wifi).

Belum dites: sleep/wake berulang, `config-daily.plist`, `config-hibernate.plist`, dan `config-airdrop.plist`. Uji lewat USB dulu dan simpan EFI lama sebagai cadangan.

## Empat config

| File | Touchscreen | AirDrop | Fungsi |
|---|---|---|---|
| `OC/config.plist` | tidak | tidak | Paling aman. Untuk instalasi, boot pertama, dan setiap update macOS. |
| `OC/config-daily.plist` | ya | tidak | Untuk pemakaian harian. |
| `OC/config-hibernate.plist` | ya | tidak | Config harian ditambah dukungan hibernate. Eksperimental. |
| `OC/config-airdrop.plist` | ya | eksperimental | Driver AirDrop masih alpha dan belum dites di AC 8265. |

OpenCore hanya membaca `config.plist`. Untuk naik tahap, ganti nama `config.plist` menjadi `config-safe.plist`, lalu ganti nama config yang dipilih menjadi `config.plist`. Naik satu tahap setiap kali, supaya penyebab masalah mudah diketahui.

Menu OpenCore tampil di `config.plist`, tetapi disembunyikan di tiga config lain. Untuk memunculkannya, tahan **Esc** (atau **Alt**) begitu logo Lenovo muncul.

## Langkah

1. Backup data (Time Machine) dan salin EFI yang sekarang jalan ke USB lain. Pastikan USB itu bisa boot.
2. Atur BIOS:
   - Secure Boot: `Disabled`
   - Config > Power > Sleep State: `Linux`
   - Config > Thunderbolt 3 > BIOS Assist Mode: `Disabled`
   - Config > Thunderbolt 3 > Security Level: `No Security`
   - **Jangan matikan controller Thunderbolt.** Jalur USB 3 di port USB-C lewat controller itu.
3. Buat serial baru untuk `MacBookPro16,3` dengan GenSMBIOS. Isi `SystemSerialNumber`, `MLB`, `SystemUUID`, dan `ROM` di **semua** config. Serial `MacBookPro15,2` yang lama tidak cocok dengan model ini. Jangan commit serial ke repo publik.
4. Dari Sonoma, buat USB installer Tahoe dengan `createinstallmedia`.
5. Salin `BOOT` dan `OC` ke folder `EFI` di partisi EFI USB. `config.plist` bawaan sudah versi aman.
6. Boot dari USB, pilih **Reset NVRAM** sekali, lalu instal.
7. Cek WiFi, Bluetooth, audio, trackpad, USB-C, dan sleep/wake.
   Jalankan `bash stable.sh`, restart, lalu `bash check.sh`. Setelah itu sleep/wake 10 kali.
8. Jika stabil 1-2 hari, naik ke `config-daily.plist`, masih dari USB. Tes touchscreen, lalu shutdown dan restart minimal 5 kali.
   `config-airdrop.plist` opsional, setelah config harian stabil.
9. Pindahkan ke disk internal hanya setelah semuanya stabil beberapa hari.

## Touchscreen

Touchscreen X1C6 yang tercatat di Linux memakai USB (Raydium `2386:4328` atau ELAN `04f3:2b23`). Di Tahoe, `VoodooI2CHID` standar bisa kernel panic saat shutdown pada touchscreen USB. EFI ini memakai versi 1.1 (Rev 16) dari [fork XPS 9560](https://github.com/ganzo-ok/VoodooI2CHID_XPS_9560), yang dites pembuatnya di Tahoe 26.7.1.

- Jalan menurut pembuatnya: sentuh satu jari, drag, klik kanan dengan tekan lama, scroll dan zoom dua jari, dan shutdown bersih. Versi 1.1 belum dites di X1C6.
- Tidak ada: scroll satu jari seperti di Windows, dan geser dari tepi layar.
- Versi 1.1 terdiri dari dua kext: `VoodooI2CHID.kext` dan `VoodooInput.kext` yang dimodifikasi. `VoodooInput` juga dipakai trackpad, jadi config touchscreen memuat `Kexts/VoodooInput.kext`, sedangkan `config.plist` tetap memakai `VoodooInput` asli di dalam `VoodooRMI.kext`. Aktifkan salah satu saja.
- Jika trackpad bermasalah atau panic saat shutdown, kembali ke config aman, atau nonaktifkan `VoodooI2CHID.kext`, `VoodooI2C.kext`, `VoodooGPIO.kext`, dan `VoodooI2CServices.kext` di `Kernel > Add`.

## USB-C dan Thunderbolt

- Perangkat Thunderbolt (dock TB3, eGPU, SSD TB3) tidak jalan. Drivernya diblokir karena dilaporkan membuat X1C6 hang di Tahoe.
- Charging dan perangkat USB 2 lewat USB-C seharusnya normal.
- Perangkat USB 3.1 Gen2 mungkin tidak terdeteksi saat dicolok ketika macOS sudah jalan. Colokkan sebelum menyalakan laptop.

## Menguji AirDrop

- Sambungkan Mac ke WiFi 5 GHz, idealnya router di channel 149.
- Di iPhone, set AirDrop ke "Everyone for 10 Minutes".
- Cek status driver:

```bash
ioreg -l -w0 | grep -E '"ITLAWDLCoex(Stage|Channel|FaultReason)"'
```

`shared-phy-tx-rx` berarti jalan. Jika WiFi putus-putus atau terjadi panic, kembali ke `config-daily.plist`.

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

Boot dengan config aman dulu. Lalu cek bahwa build baru sudah didukung ForbiddenItlwm. Di build yang belum didukung, AirDrop mati dan driver berjalan sebagai WiFi biasa.

## Pemeriksaan dan kernel panic

`check.sh` hanya membaca status, tidak mengubah apa pun, dan tidak menampilkan serial. Jalankan dengan `bash check.sh` setelah setiap naik tahap.

Jika boot gagal, boot dari USB berisi EFI lama. Laporan panic ada di `/Library/Logs/DiagnosticReports/`, atau file `panic-*.txt` di partisi EFI.

## Pengaturan macOS setelah boot pertama

`bash stable.sh` mengurangi risiko gagal wake dan panic saat sleep. `bash stable.sh undo` mengembalikan nilai lama.

| Pengaturan | Alasan | Akibat |
|---|---|---|
| `hibernatemode`, `standby`, `autopoweroff` = 0 | Hibernasi rawan gagal di hackintosh | Data yang belum disimpan hilang jika baterai habis saat sleep |
| `powernap`, `tcpkeepalive` = 0 | Laptop tidak bangun sendiri saat sleep | Find My tidak bekerja saat sleep |
| Unduh dan instal update macOS otomatis = mati | Build baru bisa belum didukung driver WiFi | Update harus dijalankan manual, termasuk update keamanan |

Jangan pasang kext lewat installer atau ke `/Library/Extensions`, dan jangan pasang HeliPort atau `itlwm` lagi. Semua kext dimuat oleh OpenCore.

## Hibernate (eksperimental)

`config-hibernate.plist` menambahkan `HibernationFixup` 1.5.4 dan mengubah `HibernateMode` menjadi `NVRAM`. Hibernate baru menyala setelah diatur lewat `pmset`.

1. Boot dengan config ini dan pastikan semuanya normal. Simpan semua pekerjaan.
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

`check.sh` menandai `hibernatemode` sebagai `CEK` selama hibernate menyala.

## iCloud, iMessage, dan FaceTime

Siapkan identitas laptop sebelum login ke akun Apple:

- `SystemSerialNumber`, `MLB`, dan `SystemUUID` dibuat dengan GenSMBIOS untuk `MacBookPro16,3`, dan nilainya sama di semua config.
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
- `BTLEAdvFixup` menggantikan `IntelBTPatcher` di `config-airdrop.plist`. **Jangan aktifkan keduanya bersamaan, karena bisa kernel panic.**
- Ditambah `SimpleHDA` karena Tahoe menghapus AppleHDA, dan `RestrictEvents` untuk update OTA.
- Dihapus: `AppleIntelCFLGraphicsFramebuffer`, `Sinetek-rtsx`, `NVMeFix`. `HibernationFixup` hanya ada di `config-hibernate.plist`.
- `NVMeFix` tidak dipakai karena rilis 1.1.3 punya potensi korupsi memori. Perbaikannya tercatat di 1.1.4, yang belum dirilis per 27 Desember 2026.
- Semua SSDT dan patch Thunderbolt dihapus. `AppleThunderboltNHI` diblokir di Tahoe.
- `VoodooI2CHID` diganti versi yang memperbaiki panic shutdown touchscreen USB.
- `SecureBootModel` = `Disabled`, syarat update OTA dengan `revpatch=sbvmm`.

## Sumber

- Pengaturan Tahoe dan `SSDT-XHC1.aml`: [SanketRohilla/ThinkPad-X1C6-Hackintosh](https://github.com/SanketRohilla/ThinkPad-X1C6-Hackintosh)
- WiFi dan AirDrop: [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm)
- Audio: [SimpleHDA](https://github.com/laobamac/SimpleHDA)
- OpenCore, Lilu, dan kext lain: [Acidanthera](https://github.com/acidanthera), [Dortania builds](https://github.com/dortania/build-repo)
