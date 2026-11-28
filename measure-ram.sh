#!/usr/bin/env bash
# Run INSIDE a freshly booted live session (before opening any apps) to check the
# ~400 MB idle-RAM budget. "Used" = MemTotal - MemAvailable, i.e. what applications
# and the kernel really hold, excluding reclaimable cache.
set -euo pipefail
BUDGET_MB="${1:-400}"
read -r total avail < <(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{print t, a}' /proc/meminfo)
used=$(( (total - avail) / 1024 ))
echo "MemTotal     : $(( total / 1024 )) MB"
echo "Used (real)  : ${used} MB   (budget ${BUDGET_MB} MB)"
echo "Free -m      :"; free -m | sed 's/^/  /'
echo; echo "Top 12 processes by RSS:"
ps -eo rss,comm --sort=-rss | awk 'NR>1 && NR<=13 {printf "  %7.1f MB  %s\n", $1/1024, $2}'
echo; systemd-analyze 2>/dev/null | head -n1 || true
if [ "$used" -le "$BUDGET_MB" ]; then echo "PASS"; else echo "OVER BUDGET by $(( used - BUDGET_MB )) MB"; exit 1; fi
