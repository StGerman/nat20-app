#!/usr/bin/env bash
# Diagnosis only: the app stands still for 2.5 s of every 4, as on a machine with no time for it.
while true; do
  pid="$(pgrep -f 'FinePrint.app/FinePrint$' | head -1)"
  [ -n "$pid" ] && kill -STOP "$pid" 2>/dev/null && sleep 2.5 && kill -CONT "$pid" 2>/dev/null
  sleep 1.5
done
