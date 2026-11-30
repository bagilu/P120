#!/usr/bin/env bash
set -eu

project_dir="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
sql_dir="$project_dir/database"
failed=0
clean_sql="$(mktemp)"
trap 'rm -f "$clean_sql"' EXIT

find "$sql_dir" -type f -name '[0-9]*.sql' -print0 | sort -z | xargs -0 sed 's/--.*$//' > "$clean_sql"

check_forbidden() {
  pattern="$1"
  label="$2"
  if grep -Eiq "$pattern" "$clean_sql"; then
    echo "FAIL: $label"
    failed=1
  else
    echo "PASS: $label"
  fi
}

check_forbidden 'ALL[[:space:]]+TABLES[[:space:]]+IN[[:space:]]+SCHEMA' '沒有 schema-wide ALL TABLES 權限命令'
check_forbidden 'ALTER[[:space:]]+DEFAULT[[:space:]]+PRIVILEGES' '沒有 ALTER DEFAULT PRIVILEGES'
check_forbidden 'DROP[[:space:]]+SCHEMA' '沒有 DROP SCHEMA'
check_forbidden '(GRANT|REVOKE).+ON[[:space:]]+SCHEMA[[:space:]]+public' '沒有 public schema 全域權限修改'

if grep -Piq 'TblP(?!120)[0-9]+' "$clean_sql"; then
  echo 'FAIL: SQL 發現非 P120 的 P 系列資料表名稱'
  failed=1
else
  echo 'PASS: SQL 未引用其他 P 系列資料表'
fi

if grep -RPEiq "\\.from\\(['\"]TblP(?!120)" "$project_dir/js" "$project_dir/supabase" 2>/dev/null; then
  echo 'FAIL: 程式碼發現非 P120 的 P 系列資料表'
  failed=1
else
  echo 'PASS: 程式碼未引用其他 P 系列資料表'
fi

if grep -RPEiq "\\.from\\(" "$project_dir/js" 2>/dev/null; then
  echo 'FAIL: 前端 JavaScript 發現直接 table/view 存取'
  failed=1
else
  echo 'PASS: 前端 JavaScript 未直接存取 table/view'
fi

if grep -RPEiq "client\\.from\\(|supabase\\.from\\(" "$project_dir/supabase/functions" 2>/dev/null; then
  echo 'FAIL: Edge Function 發現直接資料表存取，應改用 P120 RPC'
  failed=1
else
  echo 'PASS: Edge Function 資料庫交換經 P120 RPC'
fi

if grep -RqsE 'V1\.4\.1' "$project_dir/index.html" "$project_dir/transfer.html" && grep -RqsE 'v=1\.4\.1' "$project_dir/index.html" "$project_dir/transfer.html" "$project_dir/js/app.js"; then
  echo 'PASS: Web Version 與 cache busting 為 V1.4.1'
else
  echo 'FAIL: Web Version 或 cache busting 未同步'
  failed=1
fi

if grep -Fqs 'Web Version V1.4.1 · SBI-P-SDS v3.9' "$project_dir/index.html" && grep -Fqs 'Web Version V1.4.1 · SBI-P-SDS v3.9' "$project_dir/transfer.html"; then
  echo 'PASS: 頁尾機構、Web Version 與 SDS v3.9 順序正確'
else
  echo 'FAIL: 頁尾未依 SDS v3.9 標示'
  failed=1
fi

if grep -Fqs 'id="download-all-button"' "$project_dir/transfer.html" && grep -Fqs 'downloadAllFiles(button)' "$project_dir/js/workspace.js"; then
  echo 'PASS: 接收檔案提供全部下載功能'
else
  echo 'FAIL: 全部下載功能不完整'
  failed=1
fi

if grep -Fqs 'url.searchParams.delete("code")' "$project_dir/js/workspace.js" && grep -Fqs 'msg.roomExpired' "$project_dir/js/workspace.js"; then
  echo 'PASS: 到期會清除房號並顯示明確說明'
else
  echo 'FAIL: 到期清除或說明不完整'
  failed=1
fi

if grep -Fqs 'const LANGUAGES = ["zh-Hant", "en", "ja"]' "$project_dir/js/i18n.js" && grep -Fqs 'data-language="zh-Hant"' "$project_dir/index.html" && grep -Fqs 'data-language="en"' "$project_dir/transfer.html"; then
  echo 'PASS: 繁中、英文、日文切換已配置於首頁與功能頁'
else
  echo 'FAIL: 三語設定或切換控制不完整'
  failed=1
fi

if [ -f "$project_dir/assets/images/hero.jpg" ] && grep -Fqs 'home.painTitle' "$project_dir/index.html" && grep -Fqs 'home.techTitle' "$project_dir/index.html" && grep -Fqs 'href="transfer.html"' "$project_dir/index.html"; then
  echo 'PASS: 說明型首頁、JPG 主視覺與功能入口齊全'
else
  echo 'FAIL: 說明型首頁必要區塊或主視覺不完整'
  failed=1
fi

if [ "$(grep -Fc 'data-project="P120"' "$project_dir/index.html")" -eq 1 ] && grep -Fqs 'P101-analytics-ingest' "$project_dir/index.html"; then
  echo 'PASS: P101 analytics 僅載入一次且設定正確'
else
  echo 'FAIL: P101 analytics 設定不完整或重複'
  failed=1
fi

if grep -Rqs 'SUPABASE_SERVICE_ROLE_KEY[[:space:]]*:' "$project_dir"/config*.js 2>/dev/null; then
  echo 'FAIL: 前端設定檔疑似包含 service role key 欄位'
  failed=1
else
  echo 'PASS: 前端設定檔沒有 service role key 欄位'
fi

if [ "$failed" -ne 0 ]; then
  echo 'P120 scope scan failed.'
  exit 1
fi

echo 'P120 scope scan passed.'
