class_name RoleAssigner
extends RefCounted
## Pure role distribution + validation. No networking.


## Number of Mafia for `n` players when settings.mafia_count == 0.
static func auto_mafia_count(n: int) -> int:
	return maxi(1, roundi(n / 3.3))


## Returns "" when a match with `n` players is valid, else the reason.
static func validate(n: int, settings: MatchSettings) -> String:
	if n < settings.min_players:
		return "Need at least %d players (have %d)" % [settings.min_players, n]
	if n > settings.max_players:
		return "At most %d players (have %d)" % [settings.max_players, n]
	var mafia := settings.mafia_count if settings.mafia_count > 0 else auto_mafia_count(n)
	var detectives := settings.detective_count
	if mafia < 1:
		return "Need at least one Mafia"
	if detectives < 0 or detectives > 1:
		return "Detective count must be 0 or 1"
	if settings.doctor_count < 0 or settings.doctor_count > 1 or settings.jester_count < 0 or settings.jester_count > 1:
		return "Doctor and Jester counts must be 0 or 1"
	if mafia + detectives + settings.doctor_count + settings.jester_count > n:
		return "More special roles than players"
	if mafia >= n - mafia:
		return "Mafia would already match or outnumber the Town"
	return ""


## Returns {peer_id: Roles.Id}. Caller must validate first.
static func assign(peer_ids: Array, settings: MatchSettings, rng: RandomNumberGenerator) -> Dictionary:
	var ids := peer_ids.duplicate()
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	var mafia := settings.mafia_count if settings.mafia_count > 0 else auto_mafia_count(ids.size())
	var roles := {}
	for i in ids.size():
		if i < mafia:
			roles[ids[i]] = Roles.Id.MAFIA
		elif i < mafia + settings.detective_count:
			roles[ids[i]] = Roles.Id.DETECTIVE
		elif i < mafia + settings.detective_count + settings.doctor_count:
			roles[ids[i]] = Roles.Id.DOCTOR
		elif i < mafia + settings.detective_count + settings.doctor_count + settings.jester_count:
			roles[ids[i]] = Roles.Id.JESTER
		else:
			roles[ids[i]] = Roles.Id.CITIZEN
	return roles
