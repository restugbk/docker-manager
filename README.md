<h1 align="center">🐳 Docker Manager</h1>
 
<p align="center">
  <b>Auto Installer &amp; Manager Docker multi-distro, menu interaktif.</b><br>
  Tinggal jalanin, ketik nomor menu.
</p>
 
<p align="center">
  <img alt="bash" src="https://img.shields.io/badge/shell-bash-121011?logo=gnu-bash&logoColor=white">
  <img alt="platform" src="https://img.shields.io/badge/platform-Linux-informational?logo=linux&logoColor=white">
  <img alt="distro" src="https://img.shields.io/badge/distro-multi-success">
  <img alt="powered by" src="https://img.shields.io/badge/POWERED%20BY-RESTUGBK-ff2d95">
</p>
 
---
 
## ✨ Fitur
 
- **Satu script all-in-one** — install, uninstall, dan manage Docker dari satu menu.
- **Multi-distro** — deteksi otomatis package manager & init system.
- **Install versi tertentu** — pilih dari daftar versi yang tersedia (apt & dnf/yum).
- **Rootless mode** — jalanin Docker tanpa root buat user biasa.
- **Monitoring** — install `lazydocker` dan/atau `ctop` sekali klik.
- **Auto fallback** ke `get.docker.com` buat distro yang gak dikenal.
 
## 🐧 Distro yang didukung
 
| Keluarga | Package Manager | Catatan |
|---|---|---|
| Debian, Ubuntu (+ Mint, Pop!_OS, Kali, Zorin, Raspbian) | `apt` | repo resmi Docker |
| RHEL, CentOS, Rocky, AlmaLinux, Oracle Linux | `dnf` / `yum` | repo resmi Docker |
| Fedora | `dnf` | repo resmi Docker |
| openSUSE / SLES | `zypper` | paket distro |
| Arch / Manjaro | `pacman` | paket distro |
| Alpine | `apk` | OpenRC |
| Lainnya | — | fallback `get.docker.com` |
 
## 🚀 Cara pakai
 
**One-liner (curl):**
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/restugbk/docker-manager/main/docker-manager.sh)
```
 
**One-liner (wget):**
```bash
bash <(wget -qO- https://raw.githubusercontent.com/restugbk/docker-manager/main/docker-manager.sh)
```
 
**Manual:**
```bash
git clone https://github.com/restugbk/docker-manager
cd docker-manager
sudo bash docker-manager.sh
```
 
## 📋 Menu
 
```
── SETUP ──
[1]  Install Docker (versi terbaru)
[2]  Install Docker (versi tertentu)
[3]  Uninstall Docker
── SERVICE ──
[4]  Cek status & versi
[5]  Start Docker
[6]  Stop Docker
[7]  Restart Docker
── EKSTRA ──
[8]  Tambah user ke group docker
[9]  Setup rootless mode
[10] Install monitoring (lazydocker/ctop)
[11] Test Docker (hello-world)
[0]  Keluar
```
 
## 📝 Catatan
 
- Script harus dijalankan sebagai **root / sudo**.
- Install sekaligus: Docker Engine + CLI + containerd + buildx + **compose plugin**, enable service saat startup, auto nambah user ke group `docker`.
- Setelah install, **logout/login** (atau `newgrp docker`) biar bisa jalanin docker tanpa sudo.
- Uninstall nanya dulu sebelum hapus data (`/var/lib/docker`) aman kalau cuma mau remove paket.
- Rootless mode paling mulus di sistem **systemd** dengan user session aktif.
 
---
 
<p align="center">
  <sub>Made with ☕ by <a href="https://github.com/restugbk">RESTUGBK</a></sub>
</p>
 
