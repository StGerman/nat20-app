#!/usr/bin/env bash
# Diagnosis only: the machine every fifteen seconds. ci/weather.sh <file>
while true; do
  {
    echo "== $(date -u +%H:%M:%S) load $(sysctl -n vm.loadavg) procs $(ps -A | wc -l | tr -d ' ')"
    vm_stat | awk '/Pages free|occupied by compressor|Swapouts|Pageins/ {printf "%s ", $0} END {print ""}'
    ps -Axo pcpu=,rss=,comm= | sort -rn | head -14 | awk '{c=$1; m=$2; $1=$2=""; n=split($0,p,"/"); printf "%s%%/%dM:%s | ", c, m/1024, p[n]} END {print ""}'
  } >>"$1"
  sleep 15
done
