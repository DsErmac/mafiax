#!/usr/bin/env bash
# Runs every headless test. Usage: tests/run_all.sh [godot-command...]
# Default Godot: flatpak org.godotengine.Godot. Logs go to $TMPDIR (or /tmp).
# ONLY=<regex> runs just the matching test files (e.g. ONLY=m10).
# Net tests start a server and client processes on port 7777: no other Godot
# instance may be using it.
cd "$(dirname "$0")/.." || exit 1
GODOT=("${@:-flatpak run --filesystem=$PWD org.godotengine.Godot}")
G="${GODOT[*]} --headless --path $PWD"
[[ "${SHOW_UI:-0}" == "1" ]] && G="${GODOT[*]} --path $PWD"
L="${TMPDIR:-/tmp}"
fail=0

unit() {
  [[ -n "$ONLY" && ! "$1" =~ $ONLY ]] && return
  out=$(timeout 90 $G --script "res://tests/$1" 2>&1)
  n=$(grep -c '^PASS' <<<"$out"); f=$(grep -c '^FAIL\|SCRIPT ERROR' <<<"$out")
  echo "$1: $n pass, $f fail"; ((f>0 || n==0)) && fail=1
}

# net <script> <server-args> <client-args>...   (one client process per client-args)
net() {
  local script=$1 sargs=$2; shift 2
  [[ -n "$ONLY" && ! "$script" =~ $ONLY ]] && return
  for _ in $(seq 60); do pgrep -f "script res://tests/m.*_net" >/dev/null || break; sleep 1; done
  rm -f "$L"/net_*.log
  timeout 240 $G --script "res://tests/$script" -- server $sargs > "$L/net_s.log" 2>&1 &
  pids=($!); sleep 4
  local i=0
  for a in "$@"; do
    i=$((i+1))
    timeout 200 $G --script "res://tests/$script" -- client $a > "$L/net_c$i.log" 2>&1 &
    pids+=($!); sleep 2
  done
  wait "${pids[@]}"
  for f in "$L"/net_*.log; do
    n=$(grep -c '^PASS' "$f"); x=$(grep -c '^FAIL\|SCRIPT ERROR' "$f")
    echo "$script $(basename "$f" .log): $n pass, $x fail"; ((x>0 || n==0)) && fail=1
  done
}

unit m1_smoke.gd; unit m3_eos_config.gd; unit m4_state_machine.gd; unit m5_logic.gd
unit m6_logic.gd; unit m8_logic.gd; unit m9_logic.gd; unit m10_logic.gd; unit m11_logic.gd; unit m12_logic.gd
unit m14_logic.gd; unit m15_logic.gd; unit m16_touch_runtime.gd; unit m16_button_fit.gd; unit m16_host_lifecycle.gd
unit m24_spectator_ui.gd
unit m25_profile_ui.gd
unit m26_accessibility_ui.gd
unit m42_reconnect.gd
net m2_net.gd "" ""
net m4_net.gd "" ""
net m5_net.gd "" "" ""
net m6_net.gd "" "" ""
net m7_net.gd "" "" ""
net m8_net.gd "" "" ""
net m9_net.gd "" "" ""
net m10_win_net.gd mafia mafia mafia
net m10_win_net.gd town town town town
net m11_net.gd "" "" ""
net m10_leave_net.gd quit quit quit
net m10_leave_net.gd host host
net m10_leave_net.gd leave leave leave leave "leave late"
net m13_net.gd "" ""
net m14_net.gd "" "" ""
net m16_ui_net.gd "" "" "" "" ""
net m18_multi_mafia_net.gd "" "" "" "" "" ""
net m19_replay_net.gd "" "" ""
exit $fail
