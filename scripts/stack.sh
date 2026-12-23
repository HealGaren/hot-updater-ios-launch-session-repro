#!/bin/bash
# Prints the main thread's stack of original.app while the simulator's
# nsurlsessiond is paused.   scripts/stack.sh <simulator UDID> [seconds paused]
set -eu
udid=$1
app=org.reactjs.native.example.HotUpdaterSessionRepro
root=$(ps -axo pid=,command= | awk -v u="$udid" '/launchd_sim/ && index($0, u) {print $1; exit}')
daemon=$(ps -axo pid=,ppid=,command= | awk -v r="$root" '$2 == r && /RuntimeRoot\/usr\/libexec\/nsurlsessiond/ {print $1; exit}')
[ -n "$daemon" ] || { echo "nsurlsessiond is not running: run measure.py first"; exit 1; }
xcrun simctl install "$udid" "$(dirname "$0")/../out/original.app"
xcrun simctl terminate "$udid" "$app" 2>/dev/null || true
trap 'kill -CONT "$daemon"' EXIT
kill -STOP "$daemon"
pid=$(xcrun simctl launch "$udid" "$app" | awk '{print $NF}')
sleep "${2:-3}"
sample "$pid" 1 -mayDie -file /tmp/hot-updater-stack.txt > /dev/null
awk '/com.apple.main-thread/ {on = 1} on && /Thread_/ && !/main-thread/ {exit} on' /tmp/hot-updater-stack.txt
