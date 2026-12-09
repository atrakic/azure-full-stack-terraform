#!/usr/bin/env bash

set -euo pipefail

usage() {
  printf 'Usage: %s [duration-seconds] [requests-per-second]\n' "$0" >&2
  printf 'Defaults: 60 seconds, 5 requests/second\n' >&2
  exit 64
}

if [[ $# -gt 2 ]]; then
  usage
fi

duration=${1:-60}
rate=${2:-5}

if [[ ! $duration =~ ^[1-9][0-9]*$ || ! $rate =~ ^[1-9][0-9]*$ ]]; then
  usage
fi

if [[ ${#duration} -gt 4 || ${#rate} -gt 2 ]] || (( duration > 3600 || rate > 20 )); then
  printf 'duration must be at most 3600 seconds and rate at most 20 requests/second\n' >&2
  exit 64
fi

url=http://127.0.0.1:8080/api/v1
total_requests=$((duration * rate))
interval=$(awk -v rate="$rate" 'BEGIN { printf "%.6f", 1 / rate }')

if ! curl --fail --silent --show-error --connect-timeout 2 --max-time 5 --output /dev/null "$url"; then
  printf 'Cannot reach %s; start the local Compose stack first\n' "$url" >&2
  exit 1
fi

successful=1
failed=0
printf 'Generating %d requests over %d seconds at up to %d requests/second\n' \
  "$total_requests" "$duration" "$rate"

for ((request = 1; request < total_requests; request++)); do
  sleep "$interval"
  if curl --fail --silent --show-error --connect-timeout 2 --max-time 5 --output /dev/null "$url"; then
    successful=$((successful + 1))
  else
    failed=$((failed + 1))
  fi
done

printf 'Completed: %d successful, %d failed\n' "$successful" "$failed"
if (( failed > 0 )); then
  exit 1
fi

