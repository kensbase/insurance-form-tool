#!/bin/bash
# 把客戶資料表（customer.html）獨立部署到 https://customer.antrendhwg.com
# （Cloudflare Workers 靜態網站 antrend-customer），與官網、行政用的 index.html 分開
# 用法：bash deploy-customer.sh              部署上線
#       bash deploy-customer.sh --build DIR  只把檔案組到 DIR（須為空或不存在），不部署
#       bash deploy-customer.sh --dry-run    檢查設定，不部署
set -euo pipefail
cd "$(dirname "$0")"

build() {
  mkdir -p "$1/fonts" "$1/assets"
  cp customer.html "$1/index.html"
  cp fonts/NotoSansTC-Regular.ttf "$1/fonts/"
  cp assets/antrend-logo.png assets/antrend-mark.png "$1/assets/"
  # 業務內部使用，不讓搜尋引擎收錄
  cat > "$1/_headers" <<'H'
/*
  X-Robots-Tag: noindex, nofollow
  Cache-Control: public, max-age=0, must-revalidate
H
}

if [ "${1:-}" = "--build" ]; then
  OUT=${2:?請指定輸出資料夾}
  if [ -n "$(ls -A "$OUT" 2>/dev/null)" ]; then echo "資料夾不是空的：$OUT" >&2; exit 1; fi
  build "$OUT"
  echo "已組好：$OUT"
  exit 0
fi
[ $# -eq 0 ] || [ "$*" = "--dry-run" ] || { echo "不認得的參數：$*" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
build "$TMP/public"
# 設定檔放在暫存資料夾：只上傳 public/，不會把整個專案（含 index.html 行政工具）傳上去
cat > "$TMP/wrangler.jsonc" <<'J'
{
  "name": "antrend-customer",
  "compatibility_date": "2026-11-23",
  "workers_dev": false,
  "preview_urls": false,
  "assets": { "directory": "./public" },
  "routes": [{ "pattern": "customer.antrendhwg.com", "custom_domain": true }]
}
J
cd "$TMP"
npx --yes wrangler@4 deploy --config "$TMP/wrangler.jsonc" "$@"
