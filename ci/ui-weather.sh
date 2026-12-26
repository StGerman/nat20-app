#!/usr/bin/env bash
# Diagnosis only: the machine every ten seconds, while the UI tests run. ci/ui-weather.sh <file>
while true; do
  {
    echo "== $(date -u +%H:%M:%S) load $(sysctl -n vm.loadavg) $(sysctl -n vm.swapusage) procs $(ps -A | wc -l | tr -d ' ')"
    vm_stat | awk '/Pages free|occupied by compressor|Swapouts|Swapins|Pageins/ {printf "%s ", $0} END {print ""}'
    ps -Axo rss=,comm= | sort -rn | head -12 | awk '{n=split($2,p,"/"); printf "%d:%s ", $1/1024, p[n]} END {print ""}'
  } >>"$1"
  sleep 10
done
