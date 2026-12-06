#!/usr/bin/env bash
set -euo pipefail

pid=${1:-}
if [[ ! $pid =~ ^[1-9][0-9]*$ ]]; then
    echo "Usage: $0 PID" >&2
    exit 2
fi

ticks_per_second=$(getconf CLK_TCK)
previous_ticks=
previous_uptime=
original_start=

printf 'timestamp\tpid\tcpu_pct_one_core\trss_kib\tmem_pct\tstate\n'
while sample=$(cat "/proc/$pid/stat" 2>/dev/null); do
    read -ra fields <<< "${sample##*) }"
    state=${fields[0]}
    start=${fields[19]}
    original_start=${original_start:-$start}
    if [[ $state == Z || $start != "$original_start" ]]; then
        break
    fi

    ticks=$((fields[11] + fields[12]))
    read -r uptime _ < /proc/uptime
    memory=$(ps -p "$pid" -o rss=,%mem=) || break
    read -r rss mem <<< "$memory"
    cpu=NA
    if [[ -n $previous_ticks ]]; then
        cpu=$(LC_ALL=C awk -v ticks="$((ticks - previous_ticks))" \
            -v hz="$ticks_per_second" -v now="$uptime" -v before="$previous_uptime" \
            'BEGIN { if (now > before) printf "%.1f", 100*ticks/hz/(now-before); else print "NA" }')
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$pid" "$cpu" "$rss" "$mem" "$state"

    previous_ticks=$ticks
    previous_uptime=$uptime
    sleep 1
done
