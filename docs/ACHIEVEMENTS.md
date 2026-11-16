# Achievements

29 achievements (`scripts/core/achievement_defs.gd`), counted from what the local player experiences (`scripts/game/achievement_hooks.gd`, plus chat, voice and friends hooks). Progress is saved in `user://progress_<profile>.cfg` - one profile for guest/offline ("local"), one per Epic account. A gold toast appears when one unlocks and the Trophies window (main menu) shows progress bars, points, and hides the details of the two secret ones.

| id | needs |
|---|---|
| rookie / seasoned | `matches_played` 1 / 10 |
| justice / crime_pays / mafia_don | `wins_town` 1, `wins_mafia` 1 / 3 |
| survivor | `survived` 1 (alive when the match ends) |
| witch_hunter | `mafia_caught` 1 |
| good_call / democracy | `good_votes` 5 / `votes_cast` 25 |
| first_blood / mastermind | `kills` 1 / 5 |
| case_closed / one_bullet | `mafia_found` 1 / `shots_fired` 1 |
| last_words (secret) / ghost_story (secret) | `last_words` 1 / `ghosts` 1 |
| neighbour | `houses_visited` 20 |
| chatterbox | `chat_sent` 50 |
| loud_clear | `voice_seconds` 60 |
| better_together | `friends_added` 1 |
| veteran / town_hero / godfather | `matches_played` 50, `wins_town` 10, `wins_mafia` 10 |
| chief_inspector / bloodhound | `mafia_found` 5, `mafia_caught` 10 |
| civic_duty / social_butterfly / storyteller | `votes_cast` 100, `chat_sent` 250, `voice_seconds` 600 |
| door_to_door / haunted (secret) | `houses_visited` 100, `ghosts` 10 |

Spectators earn nothing for matches they only watched.

## Syncing to Epic (optional)
When you are signed in with Epic the game also (a) unlocks achievements in EOS whose **id matches the ones above** and (b) ingests the counters as EOS **stats** with the same names. They only exist on Epic's side if you create them: Dev Portal -> Product Settings -> **Achievements** (id = the id in the table, any name/description/icon) and **Stats** (name = the stat in the table, aggregation *SUM*, then link them to the achievements via a stat threshold if you like). Anything not defined there is simply skipped; the local progress is always kept.
