class_name AchievementDefs
extends RefCounted
## The achievement catalogue. `stat` is a counter that other code increments with
## AchievementService.report(stat, amount); an achievement unlocks when its counter reaches
## `goal`. The same ids / stat names are what you create in the Epic Dev Portal to sync them
## (docs/ACHIEVEMENTS.md).

const ALL := [
	{"id": "rookie", "title": "Rookie", "desc": "Finish your first match.", "icon": "play", "stat": "matches_played", "goal": 1, "points": 10},
	{"id": "seasoned", "title": "Seasoned Citizen", "desc": "Finish 10 matches.", "icon": "home", "stat": "matches_played", "goal": 10, "points": 40},
	{"id": "justice", "title": "Justice Served", "desc": "Win a match as Town.", "icon": "shield", "stat": "wins_town", "goal": 1, "points": 20},
	{"id": "crime_pays", "title": "Crime Pays", "desc": "Win a match as the Mafia.", "icon": "mask", "stat": "wins_mafia", "goal": 1, "points": 25},
	{"id": "mafia_don", "title": "The Don", "desc": "Win 3 matches as the Mafia.", "icon": "crown", "stat": "wins_mafia", "goal": 3, "points": 50},
	{"id": "survivor", "title": "Still Standing", "desc": "Be alive when a match ends.", "icon": "heart", "stat": "survived", "goal": 1, "points": 15},
	{"id": "witch_hunter", "title": "Witch Hunter", "desc": "See a Mafia executed while you are Town.", "icon": "skull", "stat": "mafia_caught", "goal": 1, "points": 25},
	{"id": "good_call", "title": "Good Call", "desc": "Vote for the player who gets executed, 5 times.", "icon": "ballot", "stat": "good_votes", "goal": 5, "points": 30},
	{"id": "democracy", "title": "Democracy!", "desc": "Cast 25 votes.", "icon": "check", "stat": "votes_cast", "goal": 25, "points": 20},
	{"id": "first_blood", "title": "First Blood", "desc": "Successfully attack someone as the Mafia.", "icon": "knife", "stat": "kills", "goal": 1, "points": 20},
	{"id": "mastermind", "title": "Mastermind", "desc": "Make 5 successful attacks as the Mafia.", "icon": "trophy", "stat": "kills", "goal": 5, "points": 45},
	{"id": "case_closed", "title": "Case Closed", "desc": "Find a Mafia with the Detective's briefcase.", "icon": "search", "stat": "mafia_found", "goal": 1, "points": 25},
	{"id": "one_bullet", "title": "One Bullet", "desc": "Fire the Detective's pistol.", "icon": "pistol", "stat": "shots_fired", "goal": 1, "points": 15},
	{"id": "last_words", "title": "Famous Last Words", "desc": "Say your last words while dying.", "icon": "chat", "stat": "last_words", "goal": 1, "points": 15, "secret": true},
	{"id": "ghost_story", "title": "Ghost Story", "desc": "Become a ghost.", "icon": "ghost", "stat": "ghosts", "goal": 1, "points": 10, "secret": true},
	{"id": "neighbour", "title": "Good Neighbour", "desc": "Visit 20 houses.", "icon": "door", "stat": "houses_visited", "goal": 20, "points": 20},
	{"id": "chatterbox", "title": "Chatterbox", "desc": "Send 50 chat messages.", "icon": "chat", "stat": "chat_sent", "goal": 50, "points": 20},
	{"id": "loud_clear", "title": "Loud and Clear", "desc": "Talk for one minute in voice chat.", "icon": "volume", "stat": "voice_seconds", "goal": 60, "points": 20},
	{"id": "better_together", "title": "Better Together", "desc": "Send a friend request.", "icon": "people", "stat": "friends_added", "goal": 1, "points": 15},
	{"id": "veteran", "title": "Veteran", "desc": "Finish 50 matches.", "icon": "shield", "stat": "matches_played", "goal": 50, "points": 60},
	{"id": "town_hero", "title": "Hero of the Town", "desc": "Win 10 matches as Town.", "icon": "trophy", "stat": "wins_town", "goal": 10, "points": 50},
	{"id": "godfather", "title": "Godfather", "desc": "Win 10 matches as the Mafia.", "icon": "crown", "stat": "wins_mafia", "goal": 10, "points": 70},
	{"id": "chief_inspector", "title": "Chief Inspector", "desc": "Find 5 Mafia with the Detective's briefcase.", "icon": "search", "stat": "mafia_found", "goal": 5, "points": 45},
	{"id": "bloodhound", "title": "Bloodhound", "desc": "See 10 Mafia executed while you are Town.", "icon": "skull", "stat": "mafia_caught", "goal": 10, "points": 50},
	{"id": "civic_duty", "title": "Civic Duty", "desc": "Cast 100 votes.", "icon": "ballot", "stat": "votes_cast", "goal": 100, "points": 40},
	{"id": "social_butterfly", "title": "Social Butterfly", "desc": "Send 250 chat messages.", "icon": "chat", "stat": "chat_sent", "goal": 250, "points": 35},
	{"id": "storyteller", "title": "Storyteller", "desc": "Talk for 10 minutes in voice chat.", "icon": "volume", "stat": "voice_seconds", "goal": 600, "points": 40},
	{"id": "door_to_door", "title": "Door to Door", "desc": "Visit 100 houses.", "icon": "door", "stat": "houses_visited", "goal": 100, "points": 35},
	{"id": "haunted", "title": "Haunted Town", "desc": "Become a ghost 10 times.", "icon": "ghost", "stat": "ghosts", "goal": 10, "points": 30, "secret": true},
	{"id": "trickster", "title": "Trickster", "desc": "Win a match as the Jester.", "icon": "mask", "stat": "wins_jester", "goal": 1, "points": 40},
	{"id": "lifesaver", "title": "Lifesaver", "desc": "Save someone from the Mafia as the Doctor.", "icon": "heart", "stat": "saves", "goal": 1, "points": 30},
	{"id": "guardian_angel", "title": "Guardian Angel", "desc": "Save 5 players as the Doctor.", "icon": "shield", "stat": "saves", "goal": 5, "points": 50},
]


static func find(id: String) -> Dictionary:
	for d in ALL:
		if d.id == id:
			return d
	return {}


static func total_points() -> int:
	var sum := 0
	for d in ALL:
		sum += int(d.points)
	return sum
