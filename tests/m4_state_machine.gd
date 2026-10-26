extends SceneTree
## godot --headless --script res://tests/m4_state_machine.gd
var failed := false

func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _initialize() -> void:
	var s := MatchSettings.new()
	s.time_scale = 100.0
	var m := MatchStateMachine.new(s)
	_check("starts in lobby", m.phase == Phase.Id.LOBBY)
	_check("lobby->morning illegal", not m.transition(Phase.Id.MORNING))
	_check("lobby->game_over illegal", not m.abort())
	_check("no timer in lobby", (func(): m.tick(1000.0); return m.phase == Phase.Id.LOBBY).call())
	_check("start ok", m.start() and m.phase == Phase.Id.DAY and m.day_number == 1)
	_check("start twice rejected", not m.start())
	_check("day->mafia illegal (skip voting)", not m.transition(Phase.Id.MAFIA))
	var seen: Array = []
	m.phase_changed.connect(func(_o, n): seen.append(n))
	for i in 2000:
		m.tick(0.05)
		if m.day_number == 2:
			break
	var expect := [Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.MAFIA, Phase.Id.DETECTIVE, Phase.Id.DEATH_RESOLUTION, Phase.Id.MORNING, Phase.Id.DAY]
	_check("full day/night cycle order", seen == expect)
	_check("mafia and detective never concurrent", seen.find(Phase.Id.MAFIA) + 1 == seen.find(Phase.Id.DETECTIVE))
	# win check ends the game at death resolution
	m.win_check = func(): return true
	for i in 3000:
		m.tick(0.05)
		if m.phase == Phase.Id.GAME_OVER:
			break
	_check("win_check -> game over after execution", m.phase == Phase.Id.GAME_OVER)
	var p := m.phase
	m.tick(1000.0)
	_check("game over is terminal until reset", m.phase == p and not m.transition(Phase.Id.DAY))
	_check("game over -> lobby", m.transition(Phase.Id.LOBBY) and m.day_number == 0)
	m.start()
	_check("abort from running phase", m.abort() and m.phase == Phase.Id.GAME_OVER)
	quit(1 if failed else 0)
