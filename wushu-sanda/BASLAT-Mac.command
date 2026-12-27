#!/bin/sh
cd "$(dirname "$0")" || exit 1
if ! command -v node >/dev/null 2>&1; then
  echo "Node.js kurulu degil. Acilan sayfadan LTS surumunu kurup bu dosyayi tekrar calistirin."
  open https://nodejs.org
  exit 1
fi
(sleep 2; open http://localhost:8080) >/dev/null 2>&1 &
node server.js
