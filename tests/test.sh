#!/usr/bin/env bash

set -eo pipefail

URI=${URI:-http://localhost:8080/api/v1}

declare -a opts
opts=(
  -fskL
  -H 'Cache-Control: no-cache, no-store'
  -H 'Accept: application/json'
)
[ -n "$API_TOKEN" ] && opts+=( -H "Authorization: Bearer '$API_TOKEN'" )
curl "${opts[@]}" "${URI}" | jq -r "."
