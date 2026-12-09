# Docker Manager (multi-distro)
 
Satu script buat **install, uninstall, dan manage Docker** lewat menu interaktif.
Gak perlu hapalin sintaks tinggal jalanin, ketik nomor menu.
 
## Support OS
- Debian, Ubuntu (+ derivatif: Mint, Pop!_OS, Kali, Zorin, Raspbian, dll) → `apt`
- RHEL, CentOS, Rocky, AlmaLinux, Oracle Linux → `dnf`/`yum`
- Fedora → `dnf`
- openSUSE / SLES → `zypper`
- Arch / Manjaro → `pacman`
- Alpine → `apk` (OpenRC)
- Distro lain yang gak dikenal → auto fallback ke `get.docker.com`
 
OS, package manager, init system (systemd/OpenRC) semua dideteksi otomatis.
Cocok buat server fresh install.
 
## Cara pakai
 
Jalankan langsung:
```bash
sudo bash docker-manager.sh
```
 
Atau one-liner:
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/restugbk/Docker-Manager/main/docker-manager.sh)
```
 
## Menu
```
[1]  Install Docker (versi terbaru)     [7]  Restart Docker
[2]  Install Docker versi tertentu      [8]  Tambah user ke group docker
[3]  Uninstall Docker                   [9]  Setup rootless mode
[4]  Cek status & versi                 [10] Install monitoring (lazydocker/ctop)
[5]  Start Docker                       [11] Test Docker (hello-world)
[6]  Stop Docker                        [0]  Keluar
```
 
## Fitur
- **Install (latest)** — Docker Engine + CLI + containerd + buildx + **compose plugin**, enable service saat startup, auto nambah user ke group `docker`.
- **Install versi tertentu** — tampilin daftar versi tersedia, tinggal pilih nomor atau ketik versi lengkap (apt & dnf/yum).
- **Uninstall** — nanya dulu sebelum hapus data (`/var/lib/docker`), jadi aman kalau cuma mau remove paket tanpa kehilangan images/volumes.
- **Rootless mode** — install prerequisites + jalanin `dockerd-rootless-setuptool.sh` buat user non-root, sekalian enable linger.
- **Monitoring** — install `lazydocker` (TUI) dan/atau `ctop` (metrics real-time), auto-detect arsitektur (amd64/arm64/arm).
 
## Catatan
- Setelah install, **logout/login** (atau `newgrp docker`) biar bisa jalanin docker tanpa sudo.
- Rootless mode paling mulus di sistem systemd dengan user session aktif.
 
