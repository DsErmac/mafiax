class_name AchievementHooks
extends Node
## Listens to what happens to the LOCAL player and counts it for the achievements.
## Everything here is client-side and uses only information this player legitimately has.

var _director: RoleDirector
var _life: LifeTracker
var _day: DayOps
var _visited: Dictionary = {}
var _voted_this_round := false


func bind(director: RoleDirector, life: LifeTracker, day: DayOps, judge: WinJudge, ops: MafiaOps,
		detective: DetectiveOps, words: LastWords) -> void:
	_director = director
	_life = life
	_day = day
	judge.game_over.connect(_on_game_over)
	day.executed.connect(func(_v: int, role: Roles.Id) -> void:
		var me := director.my_role
		if role == Roles.Id.MAFIA and me != Roles.Id.MAFIA and me != Roles.Id.UNKNOWN:
			Services.achieve("mafia_caught"))
	day.voting_opened.connect(func(_a: Array) -> void: _voted_this_round = false)
	day.vote_acked.connect(func(target: int) -> void:
		if target != 0 and not _voted_this_round:
			_voted_this_round = true
			Services.achieve("votes_cast"))
	day.tally_published.connect(func(_c: Dictionary, executed_id: int, _t: bool) -> void:
		if executed_id != 0 and day.my_vote == executed_id:
			Services.achieve("good_votes"))
	day.id_card.connect(func(owner_id: int, _n: String, _h: String, _a: bool) -> void:
		if not _visited.has(owner_id):
			_visited[owner_id] = true
			Services.achieve("houses_visited"))
	ops.attack_result.connect(func(ok: bool, _t: String) -> void:
		if ok:
			Services.achieve("kills"))
	detective.investigation_result.connect(func(_t: int, role: Roles.Id) -> void:
		if role == Roles.Id.MAFIA:
			Services.achieve("mafia_found"))
	detective.shot_fired.connect(func(_t: int) -> void: Services.achieve("shots_fired"))
	words.locked_in.connect(func(_t: String) -> void: Services.achieve("last_words"))
	life.my_state_changed.connect(func(s: LifeState.Id, _x: float) -> void:
		if s == LifeState.Id.GHOST and director.my_role != Roles.Id.UNKNOWN:
			Services.achieve("ghosts"))


func _on_game_over(winner: WinRules.Winner, roles: Dictionary) -> void:
	var me: Roles.Id = roles.get(multiplayer.get_unique_id(), Roles.Id.UNKNOWN)
	if me == Roles.Id.UNKNOWN:
		return  # spectators do not earn match results
	Services.achieve("matches_played")
	if _life.my_state == LifeState.Id.ALIVE:
		Services.achieve("survived")
	if winner == WinRules.Winner.TOWN and me != Roles.Id.MAFIA and me != Roles.Id.JESTER:
		Services.achieve("wins_town")
	elif winner == WinRules.Winner.JESTER and me == Roles.Id.JESTER:
		Services.achieve("wins_jester")
	elif winner == WinRules.Winner.MAFIA and me == Roles.Id.MAFIA:
		Services.achieve("wins_mafia")
