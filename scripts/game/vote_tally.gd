class_name VoteTally
extends RefCounted
## Pure vote counting. One vote per voter, changeable until the tally is closed.
## Highest count wins; a tie for highest (or no votes) executes nobody.

var voters: Array
var targets: Array
var _votes: Dictionary = {}  # voter -> target


func _init(p_voters: Array, p_targets: Array) -> void:
	voters = p_voters.duplicate()
	targets = p_targets.duplicate()


## Returns false (and changes nothing) for ineligible voters, ineligible targets or self-votes.
func cast(voter: int, target: int) -> bool:
	if not voters.has(voter) or not targets.has(target) or voter == target:
		return false
	_votes[voter] = target
	return true


func clear(voter: int) -> bool:
	if not voters.has(voter):
		return false
	_votes.erase(voter)
	return true


func vote_of(voter: int) -> int:
	return _votes.get(voter, 0)


func snapshot() -> Dictionary:
	return _votes.duplicate()


func counts() -> Dictionary:
	var c := {}
	for v in _votes:
		c[_votes[v]] = c.get(_votes[v], 0) + 1
	return c


## {"executed": peer id or 0, "tie": bool, "counts": {target: votes}}
func result() -> Dictionary:
	var c := counts()
	var best := 0
	for t in c:
		best = maxi(best, c[t])
	var top: Array = []
	for t in c:
		if c[t] == best:
			top.append(t)
	if best == 0 or top.size() != 1:
		return {"executed": 0, "tie": top.size() > 1, "counts": c}
	return {"executed": top[0], "tie": false, "counts": c}


## A player left the match: drop their vote, every vote for them, and their candidacy.
func remove_player(peer: int) -> void:
	voters.erase(peer)
	targets.erase(peer)
	_votes.erase(peer)
	for v in _votes.keys():
		if _votes[v] == peer:
			_votes.erase(v)


## Keep a live ballot intact when an authenticated participant receives a new
## transport peer id.
func remap_player(old_peer: int, new_peer: int) -> void:
	var voter_i := voters.find(old_peer)
	if voter_i >= 0:
		voters[voter_i] = new_peer
	var target_i := targets.find(old_peer)
	if target_i >= 0:
		targets[target_i] = new_peer
	var remapped := {}
	for voter in _votes:
		var next_voter := new_peer if int(voter) == old_peer else int(voter)
		var target := int(_votes[voter])
		remapped[next_voter] = new_peer if target == old_peer else target
	_votes = remapped
