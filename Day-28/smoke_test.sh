#!/usr/bin/env bash
# Usage: ./smoke_test.sh http://localhost:8080
set -euo pipefail
BASE="${1:-http://localhost:8080}"
echo "[*] stock:";  curl -fsS "$BASE/api/products/SKU-1"; echo
echo "[*] order:";  curl -fsS -X POST "$BASE/api/orders" -H 'Content-Type: application/json' \
  -d '{"sku":"SKU-1","qty":2,"email":"buyer@example.com","idempotency_key":"smoke-1"}'; echo
echo "[*] out-of-stock (expect 409):"
curl -s -o /dev/null -w '%{http_code}\n' -X POST "$BASE/api/orders" -H 'Content-Type: application/json' \
  -d '{"sku":"SKU-3","qty":1,"email":"buyer@example.com"}'
