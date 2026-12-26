#!/usr/bin/env bash
# Diagnosis only: the app stands still for 2.5 s of every 4, as on a machine with no time for it.
while true; do
  pid="$(pgrep -f 'FinePrint\.app/FinePrint( |$)' | head -1)"
  if [ -n "$pid" ] && kill -STOP "$pid" 2>/dev/null; then
    echo "$(date -u +%H:%M:%S) stood still: $pid" >>lab/freeze.log
    sleep 2.5
    kill -CONT "$pid" 2>/dev/null
  fi
  sleep 1.5
done
