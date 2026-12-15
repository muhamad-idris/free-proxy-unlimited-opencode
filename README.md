# Free Proxy untuk OpenCode

## Deskripsi

Proxy untuk request chat `opencode.ai`. Request dari client diteruskan ke server
proxy, dan proses bypass limit dilakukan di server itu sendiri. Client hanya
perlu mengatur proxy dan memasang sertifikat CA — tidak perlu setting lain.

Hanya `opencode.ai` yang didekripsi. Host lain diteruskan apa adanya.

| Item | Nilai |
|---|---|
| Proxy | `http://opencode:<password>@174.128.205.143:3128` |
| User | `opencode` |
| Password | dibagikan publik oleh operator |
| Sertifikat CA | `mitmproxy-ca-cert.pem` (file di repo ini) |

## Setup

### Windows

1. Unduh atau clone repo ini, lalu buka folder-nya.
2. Klik dua kali `setup.bat`.
3. Ketik `on` saat diminta, lalu masukkan password proxy.
4. Password disimpan di `.password` di folder yang sama. Karena sudah tersimpan,
   menjalankan `setup.bat` lagi tidak akan bertanya password.
5. Untuk mematikan: jalankan `setup.bat`, lalu ketik `off`.

Script mencari binary `opencode` otomatis di beberapa lokasi umum. Kalau tidak
ditemukan, script akan menampilkan lokasi yang dicek — pasang OpenCode lalu
jalankan setup lagi.

Bisa juga dari PowerShell:

```powershell
.\setup.ps1 on
.\setup.ps1 off
```

### Linux / macOS

```bash
chmod +x proxy.sh
./proxy.sh on
./proxy.sh off
```

Sama seperti di Windows: password diminta sekali, lalu disimpan di `.password`.

### Manual

```bash
mkdir -p ~/.config/opencode
cp mitmproxy-ca-cert.pem ~/.config/opencode/mitmproxy-ca.pem

opencode service set env HTTPS_PROXY 'http://opencode:PASSWORD@174.128.205.143:3128'
opencode service set env HTTP_PROXY  'http://opencode:PASSWORD@174.128.205.143:3128'
opencode service set env NODE_EXTRA_CA_CERTS "$HOME/.config/opencode/mitmproxy-ca.pem"
opencode service start
```

Ganti `PASSWORD` dengan password yang kamu terima. Setelah itu jalankan satu
request model untuk memastikan jalur keluar berfungsi.

## Catatan keamanan

- Proxy ini mendekripsi lalu lintas `opencode.ai`, jadi operator proxy secara
  teknis bisa melihat isi request, termasuk prompt. Jangan kirim data sensitif
  kalau kamu tidak mempercayai operatornya.
- Sertifikat CA di repo ini adalah file publik dan aman dibagikan. Gunakan hanya
  untuk proxy ini.
