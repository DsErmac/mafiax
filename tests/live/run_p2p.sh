#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/../.." && pwd)"
scratch="$(mktemp -d "$root/.live-p2p.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
godot=(flatpak run --filesystem="$root" org.godotengine.Godot --headless --path "$root" --script res://tests/live/p2p_live.gd --)
timeout 120 "${godot[@]}" host "$scratch/host-id" > "$scratch/host.log" 2>&1 &
host_pid=$!
sleep 5
timeout 110 "${godot[@]}" client "$scratch/host-id" > "$scratch/client.log" 2>&1 &
client_pid=$!
wait "$host_pid"; host_code=$?
wait "$client_pid"; client_code=$?
for side in host client; do
	printf '%s:\n' "$side"
	grep -E '^(PASS|FAIL|SCRIPT ERROR|ERROR:)' "$scratch/$side.log" | grep -v 'resources still in use at exit' || true
done
if ((host_code != 0 || client_code != 0)) || grep -E '^(FAIL|SCRIPT ERROR|ERROR:)' "$scratch/host.log" "$scratch/client.log" | grep -qv 'resources still in use at exit' || ! grep -q '^PASS live EOS P2P' "$scratch/host.log" || ! grep -q '^PASS live EOS P2P' "$scratch/client.log"; then
	for side in host client; do
		printf '%s log tail:\n' "$side"
		tail -20 "$scratch/$side.log"
	done
	exit 1
fi
