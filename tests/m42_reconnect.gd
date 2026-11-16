extends SceneTree
## Focused migration checks for authenticated EOS match recovery. A live EOS drop
## still belongs in the opt-in internet suite; this catches accidental loss of every
## server-owned gameplay key when the transport peer id changes.

var failed := false


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var old := 21
	var fresh := 84

	var tally := VoteTally.new([old, 22], [old, 22])
	tally.cast(old, 22)
	tally.cast(22, old)
	tally.remap_player(old, fresh)
	_check("live ballot keeps voter and target", tally.vote_of(fresh) == 22 and tally.vote_of(22) == fresh and not tally.voters.has(old))

	var roles := RoleDirector.new()
	roles._roles = {old: Roles.Id.DETECTIVE, 22: Roles.Id.MAFIA}
	roles.my_teammates = [old]
	roles.remap_peer(old, fresh)
	_check("role and teammate identity remap", roles.role_of(fresh) == Roles.Id.DETECTIVE and roles.my_teammates == [fresh])

	var life := LifeTracker.new()
	life._states = {old: LifeState.Id.DYING}
	life._dying_left = {old: 4.5}
	life.remap_peer(old, fresh)
	_check("life and dying timer remap", life.state_of(fresh) == LifeState.Id.DYING and is_equal_approx(life._dying_left[fresh], 4.5))

	var day := DayOps.new()
	day._tally = tally
	day.candidates = [old, 22]
	day.my_vote = old
	day._executing = old
	day.remap_peer(old, fresh)
	_check("day UI and execution remap", day.candidates.has(fresh) and day.my_vote == fresh and day._executing == fresh)

	var mafia := MafiaOps.new()
	mafia._target = old
	mafia.target_id = old
	mafia.late_returners = [old]
	mafia.remap_peer(old, fresh)
	_check("Mafia target and return record remap", mafia.current_target() == fresh and mafia.target_id == fresh and mafia.late_returners == [fresh])

	var doctor := DoctorOps.new()
	doctor._protected = old
	doctor._tonight = old
	doctor._last_patient = old
	doctor._acted = {old: true}
	doctor.my_patient = old
	doctor.remap_peer(old, fresh)
	_check("Doctor private state remaps", doctor._protected == fresh and doctor._acted.has(fresh) and doctor.my_patient == fresh)

	var detective := DetectiveOps.new()
	detective._tool = {old: DetectiveTool.Id.BRIEFCASE}
	detective._acted = {old: true}
	detective._pistol_used = {old: true}
	detective._result_history = {old: {22: Roles.Id.MAFIA}, 22: {old: Roles.Id.DETECTIVE}}
	detective.results = {old: Roles.Id.DETECTIVE}
	detective.remap_peer(old, fresh)
	_check("Detective tool and private history remap", detective._tool.has(fresh) and detective._result_history[fresh][22] == Roles.Id.MAFIA and detective._result_history[22].has(fresh) and detective.results.has(fresh))

	var words := LastWords.new()
	words._sentences = {old: "Remember the rain."}
	words.remap_peer(old, fresh)
	_check("last sentence remaps", words.sentence_of(fresh) == "Remember the rain.")

	var relay := PositionRelay.new()
	relay._last = {old: {"pos": Vector2(3, 4), "t": 1}}
	relay._locked = {old: true}
	relay._vis = {old: {22: true}, 22: {old: false}}
	relay._witness = {old: {22: 999}, 22: {old: 999}}
	relay.remap_peer(old, fresh)
	_check("position, visibility and witness state remap", relay._last.has(fresh) and relay._vis.has(fresh) and relay._vis[22].has(fresh) and relay._witness[22].has(fresh))

	var judge := WinJudge.new()
	judge.revealed_roles = {old: Roles.Id.CITIZEN}
	judge.replay_events = [{"kind": "ballot", "actor": old, "target": 22, "votes": {old: 22, 22: old}}]
	judge.remap_peer(old, fresh)
	_check("game-over roles and replay remap", judge.revealed_roles.has(fresh) and judge.replay_events[0].actor == fresh and judge.replay_events[0].votes[22] == fresh)

	var casebook_script := load("res://scripts/ui/casebook_panel.gd")
	var old_casebook = casebook_script.new()
	old_casebook._facts.append("Day 1 fact")
	old_casebook._claims.append("Day 1 claim")
	old_casebook._notes.append("Day 1 note")
	old_casebook._recap_events = {1: [{"kind": "VOTE", "text": "sample"}]}
	var new_casebook = casebook_script.new()
	new_casebook.restore_reconnect_snapshot(old_casebook.reconnect_snapshot())
	_check("local casebook survives scene recovery", new_casebook._facts == ["Day 1 fact"] and new_casebook._claims == ["Day 1 claim"] and new_casebook._notes == ["Day 1 note"] and new_casebook._recap_events.has(1))
	old_casebook.free()
	new_casebook.free()

	var net := root.get_node("Net")
	net.roster = {old: "Vera"}
	net.identities = {old: {"puid": "puid-vera", "epic": ""}}
	net.appearances = {old: 3}
	net.profiles = {old: {"title": 1, "accent": 2}}
	net.reconnect_pending = {"puid-vera": {"peer": old, "expires_msec": Time.get_ticks_msec() + 10000}}
	var remap_seen := [false]
	net.match_peer_reconnected.connect(func(a: int, b: int) -> void: remap_seen[0] = a == old and b == fresh, CONNECT_ONE_SHOT)
	net._recover_peer("puid-vera", fresh)
	_check("verified public identity restores atomically", remap_seen[0] and net.roster.get(fresh) == "Vera" and net.puid_of(fresh) == "puid-vera" and not net.roster.has(old))

	net.close()
	quit(1 if failed else 0)
