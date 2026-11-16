#!/usr/bin/env bash
# Live named EOS room -> lobby Join button -> P2P roster. Requires credentials.
set -u
root="$(cd "$(dirname "$0")/../.." && pwd)"
scratch="$(mktemp -d "$root/.live-lobby-join.XXXXXX")"
if [[ "${KEEP_LIVE_LOGS:-0}" != "1" ]]; then
	trap 'rm -rf "$scratch"' EXIT
else
	printf 'Keeping live logs in %s\n' "$scratch"
fi
id_path="$scratch/lobby-id"
godot=(flatpak run --filesystem="$root" org.godotengine.Godot --headless --path "$root" --script res://tests/live/lobby_join_live.gd --)

timeout 120 "${godot[@]}" host "$id_path" > "$scratch/host.log" 2>&1 &
host_pid=$!
sleep 5
timeout 110 "${godot[@]}" client "$id_path" > "$scratch/client.log" 2>&1 &
client_pid=$!
wait "$host_pid"; host_code=$?
wait "$client_pid"; client_code=$?

for side in host client; do
	printf '%s:\n' "$side"
	grep -E '^(PASS|FAIL|SCRIPT ERROR|ERROR:)' "$scratch/$side.log" | grep -Ev 'resources still in use at exit|RID allocations .* leaked at exit' || true
done
if ((host_code != 0 || client_code != 0)) || grep -E '^(FAIL|SCRIPT ERROR|ERROR:)' "$scratch/host.log" "$scratch/client.log" | grep -Eqv 'resources still in use at exit|RID allocations .* leaked at exit' || ! grep -q '^PASS live named EOS P2P lobby join' "$scratch/host.log" || ! grep -q '^PASS live named EOS P2P lobby join' "$scratch/client.log"; then
	printf 'Live join failed (host=%d, client=%d).\n' "$host_code" "$client_code"
	for side in host client; do
		printf '%s shutdown log:\n' "$side"
		tail -18 "$scratch/$side.log"
	done
	exit 1
fi
