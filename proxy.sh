#!/usr/bin/env bash
# Aktifkan / nonaktifkan proxy OpenCode di mesin client.
#
#   ./proxy.sh on     minta password sekali, simpan ke .password, lalu setting service
#   ./proxy.sh off    lepas setting proxy dari service (password tetap disimpan)
#
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CA_SRC="$DIR/mitmproxy-ca-cert.pem"
PASS_FILE="$DIR/.password"
CA_DST="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/mitmproxy-ca.pem"

OPENCODE_BIN="${OPENCODE_BIN:-opencode}"
PROXY_HOST="174.128.205.143"
PROXY_PORT="3128"
PROXY_USER="opencode"

die() { echo "[x] $*" >&2; exit 1; }

# Karakter yang harus di-escape di bagian userinfo URL proxy.
urlencode() {
  local s="$1"
  s=${s//%/%25}
  s=${s//@/%40}
  s=${s//:/%3A}
  s=${s//\//%2F}
  s=${s//#/%23}
  s=${s//\?/%3F}
  s=${s//&/%26}
  s=${s//=/%3D}
  s=${s//+/%2B}
  s=${s// /%20}
  printf '%s' "$s"
}

read_password() {
  local password
  if [[ -f "$PASS_FILE" ]]; then
    password="$(tr -d '\r\n' < "$PASS_FILE")"
    [[ -n "$password" ]] || die "$PASS_FILE kosong. Hapus lalu jalankan 'on' lagi."
    echo "[i] Password dibaca dari $PASS_FILE"
  else
    echo "Password proxy belum tersimpan."
    read -rsp "Password proxy: " password
    echo
    [[ -n "$password" ]] || die "Password tidak boleh kosong."
    printf '%s\n' "$password" > "$PASS_FILE"
    chmod 600 "$PASS_FILE"
    echo "[i] Password disimpan di $PASS_FILE (izin 600)"
  fi
  PASSWORD="$password"
}

proxy_url() {
  printf 'http://%s:%s@%s:%s' \
    "$(urlencode "$PROXY_USER")" \
    "$(urlencode "$PASSWORD")" \
    "$PROXY_HOST" "$PROXY_PORT"
}

cmd_on() {
  command -v "$OPENCODE_BIN" >/dev/null 2>&1 || die "opencode tidak ditemukan di PATH"
  [[ -f "$CA_SRC" ]] || die "Sertifikat CA tidak ditemukan: $CA_SRC"

  read_password

  mkdir -p "$(dirname "$CA_DST")"
  cp "$CA_SRC" "$CA_DST"
  chmod 644 "$CA_DST"
  echo "[i] CA dipasang di $CA_DST"

  local url
  url="$(proxy_url)"

  "$OPENCODE_BIN" service set env HTTPS_PROXY "$url"
  "$OPENCODE_BIN" service set env HTTP_PROXY  "$url"
  "$OPENCODE_BIN" service set env NODE_EXTRA_CA_CERTS "$CA_DST"
  "$OPENCODE_BIN" service start

  echo "[✓] Proxy AKTIF"
  echo "    Cek: opencode api get /api/info"
  echo "    Lalu jalankan satu request model untuk menguji jalur keluar."
}

cmd_off() {
  command -v "$OPENCODE_BIN" >/dev/null 2>&1 || die "opencode tidak ditemukan di PATH"

  "$OPENCODE_BIN" service unset env HTTPS_PROXY  || true
  "$OPENCODE_BIN" service unset env HTTP_PROXY   || true
  "$OPENCODE_BIN" service unset env NODE_EXTRA_CA_CERTS || true
  "$OPENCODE_BIN" service start || true

  echo "[✓] Proxy NONAKTIF"
  echo "    File $PASS_FILE dan CA tetap disimpan, jadi 'on' berikutnya tidak perlu password lagi."
}

usage() {
  cat <<EOF
Pemakaian: $0 on|off

  on   Pasang CA, simpan password sekali ke .password, aktifkan proxy di service opencode.
  off  Lepas pengaturan proxy dari service opencode.

Password tersimpan lokal dengan izin 600 dan tidak ikut ke git.
EOF
}

main() {
  case "${1:-}" in
    on)  cmd_on ;;
    off) cmd_off ;;
    *)   usage; exit 1 ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
