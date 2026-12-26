#!/usr/bin/env bash
# Diagnosis only: the app stands still for half a second again and again, longer than a whole flick takes.
while true; do
  pid="$(pgrep -f 'FinePrint\.app/FinePrint( |$)' | head -1)"
  if [ -n "$pid" ] && kill -STOP "$pid" 2>/dev/null; then
    echo "$(date -u +%H:%M:%S) stood still: $pid" >>lab/freeze.log
    sleep 0.5
    kill -CONT "$pid" 2>/dev/null
  fi
  sleep 0.2
done
