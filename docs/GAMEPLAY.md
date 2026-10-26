# Gameplay (implemented parts only)

## Phase machine (M4)
Phases: Lobby -> Day -> Voting -> Execution -> Mafia -> Detective -> Death Resolution -> Morning -> Day ...
- Lobby->Day is triggered by the host's "Start match" button.
- Each phase auto-advances when its timer expires. Durations live in `resources/settings/default_match_settings.tres` (`MatchSettings`; `time_scale` for fast tests). Defaults: day 120s, voting 30s, execution 10s, mafia 90s, detective 90s, death resolution 5s, morning 15s.
- Execution and Death Resolution may go to Game Over when `win_check` says so (hook only; real win rules are M10). Game Over can also be forced from any running phase (abort). Game Over -> Lobby resets.
- Illegal transitions (e.g. Day->Mafia, Lobby->Morning) are rejected. Mafia and Detective are separate sequential phases, so they can never overlap.
- The phase has no gameplay effect yet: roles, votes, deaths, the town clock and night restrictions come in M5+.

## Roles, houses, hideout, clock (M5)
- Player count 6-10 (`MatchSettings.min_players/max_players`). Auto distribution: Mafia = round(n/3.3) (6-8 players: 2, 9-10: 3), 1 Detective, rest Citizens; `mafia_count` / `detective_count` override it. Start is refused if Mafia would match or outnumber the Town. Refusal reason shows in the HUD.
- Roles are assigned on the server when Lobby->Day happens. Each client receives only its own role; Mafia also get their partners' ids.
- Every player gets a house (sorted by peer id -> sorted house name; 10 houses). Everyone starts the match **indoors**: a house is not walkable; "indoors" means hidden (faded for the owner), collision off, movement frozen. Press **E** to go outside; press E at your own door to go back in.
- Curfew (server enforced): Citizens are forced home for the whole night; during the Mafia phase only Mafia may be outside, during the Detective phase only the Detective; everyone is home during Death Resolution. Day/Voting/Execution/Morning are free.
- Hideout: building at bottom-left. Only Mafia see its door prompt; the server lets a Mafia in only during the Mafia phase and only within 90px of the door. Inside, a private Mafia chat panel opens (server relays only Mafia -> Mafia, only from inside the hideout during the Mafia phase, max 120 chars). Leaving the Mafia phase throws everyone out to their home.
- Town clock: Morning 6:00-8:00 AM, Day 8:00 AM-5:00 PM, Voting 5-7 PM, Execution 7 PM-midnight, Mafia 12:00-1:30 AM, Detective 1:30-3:00 AM, Death Resolution 3:00 AM.
- Win conditions: see "Full match" below.

## Mafia night (M6)
- Life states: Alive -> Dying -> Dead (Ghost arrives in M9). Dying lasts `dying_duration` (15s default); anything still Dying when Death Resolution starts is finalised as Dead. Dying/Dead players cannot leave home or enter the hideout. Only the affected player is told their own state; others learn at the morning announcement (M9).
- Targeting: in the hideout during the Mafia phase any living Mafia can set the **single shared team target** (last choice wins until the attack happens). Mafia cannot target Mafia or dead players. The target's door shows "Attack <name>" to the Mafia.
- Attack: one per night for the whole team. Server checks: attacker is a living Mafia, outside, within 90px of the target's door, target is Alive and at home. The victim becomes Dying; the attacker is frozen for `attack_duration` (3s) with a black silhouette (name hidden) and an attack animation, then released. The silhouette stays on through the sighting window (`sighting_duration`, 6s).
- Witnesses: the owners of the two houses nearest the victim's (if living and at home) get a private message "You hear a struggle from the house to the <direction>", then once a second "You glimpse a dark figure heading <direction>" (8-way heading from the attacker's real movement) for the sighting window, and their client is allowed to see the silhouette moving. No identity is ever sent. Escape routes matter because the heading is real.
- Return deadline: the Mafia phase end is the deadline. Anyone still outside is sent home and recorded in `MafiaOps.late_returners` (no extra penalty defined by the spec yet).
- Night visibility: at night, outdoor players are invisible to everyone except fellow Mafia (Mafia phase) and granted witnesses.

## Detective night (M7)
- Window: only the Detective phase (1:30-3:00 AM). The Mafia phase is a separate, earlier phase, so Mafia and Detective actions can never overlap; the server rejects Mafia actions in the Detective phase and Detective actions in the Mafia phase.
- Tool choice: while still at home the Detective picks **Briefcase** or **Pistol** (panel with two buttons). The server refuses to let them leave home until they have chosen, and the choice is locked for the night. The pistol cannot be chosen again once fired.
- One action per night: visit another player's house (door prompt "Inspect ID of X" / "Shoot X"), stand within 90px of the door, press E.
- **Briefcase:** the server sends the target's TRUE role (Mafia / Detective / Citizen) to the Detective only. No randomness, no score. The target and everyone else receive nothing. The Detective keeps a private notes log of all results so far.
- **Pistol:** one shot per match, consumed when fired at a valid target regardless of outcome. Alive -> Dying through the same life tracker as the Mafia attack; a target who is already Dying is unaffected (the shot is still spent, and the Detective is told only "you fired"). The pistol makes no noise and has no witnesses in M7 - the spec only defines witness rules for the Mafia murder.
- Dead targets: nobody answers the door (no shot or check is consumed). This does tell the Detective the player is dead, which morning would reveal anyway.
- A Dying or Dead Detective cannot choose a tool, leave home or act; Mafia and Detective can kill each other independently and both deaths resolve at Death Resolution.
- Detectives are sent home at Death Resolution like everyone else; tools reset every night.

## Day: visits, discussion, voting, gallows (M8)
- **Daytime movement:** during Day / Voting / Execution / Morning everyone may be outside (press E to leave home, E at your own door to go back in).
- **Visits:** press E at another player's door in Day, Voting or Morning (within 90px, you must be outside and alive). You receive that player's **public ID card**: display name + house, and whether they answer the door (are at home). It never contains a role. In the **Morning** phase IDs are **locked** ("ID cards are locked until the day begins") - nothing is shown. The owner is not notified of a visit.
- **Discussion:** one town-wide text chat ("Town talk") during Day, Voting and Morning. Only living players can speak (120 chars, one message per 0.5s). No daytime chat at night; Mafia keep their private hideout chat.
- **Voting (Voting phase):** the server opens a ballot listing every living player. Each living player has one vote, may change or clear it until the phase ends, and cannot vote for themselves. Dying/Dead players cannot vote. Individual votes stay secret; when the phase ends the **tally (counts per player)** is published to everyone.
- **Result:** the single highest count is executed. A tie for the highest count, or no votes at all, means nobody is executed.
- **Execution phase / gallows:** the condemned is moved to the gallows next to the fountain and frozen; after `execution_reveal_delay` (4s, half-way the trapdoor drops) they die immediately (no Dying state), their **role is revealed to everyone**, and they are sent home. Only the executed player's role is ever revealed.
- Win checks after an execution are the M10 hook (`win_check`).
- Assumptions to confirm: votes are anonymous; no self-votes; chat is global rather than proximity-based; knocking tells the owner nothing.

## Dying, last words, death resolution, ghosts (M9)
- **Life states:** Alive -> Dying -> Dead -> Ghost. An attack (Mafia or pistol) makes a living player Dying for `dying_duration` (15s). Execution skips Dying (Alive -> Dead -> Ghost at once).
- **Last words:** while Dying a player has exactly **one** sentence (<=140 chars, trimmed, must not be empty). The server accepts the first valid one and seals it; any later attempt is refused, and nothing is accepted once the player is Dead. A panel with a countdown shows to the Dying player and confirms the sealed text. Executed players get no last words.
- **Death resolution:** at Death Resolution (3:00 AM) every victim still Dying becomes Dead together (simultaneous victims are fine; the Mafia and Detective can kill each other the same night).
- **Morning announcement:** at the start of the Morning, everyone receives the list of who was killed in the night with their last words (or "They said nothing"). It names victims only - **no roles** - and notes that last words are statements, not proof. If nobody was attacked: "Nobody died last night." Nothing is announced earlier.
- **Ghosts:** the night's dead become ghosts when the Morning starts; the executed become ghosts right after their role reveal. A ghost steps out beside their house and may walk anywhere (no collision, same speed limit, 55% opacity) and watch everyone who is outdoors, day or night. Ghosts are seen only by other ghosts. They cannot: vote or appear on the ballot, speak in town chat (no ghost chat exists), enter houses or the hideout, visit or inspect, use Mafia or Detective powers, be attacked, or be seen/heard by the living.
- Ghost spectating also shows night movements; this cannot leak because ghosts have no channel to the living. Indoor players stay hidden even from ghosts.

## Full match, victory, disconnects (M10)
- **Victory:** the server checks when Execution and Death Resolution end (so after the gallows and after the night's deaths are final), and immediately when a player disconnects. *Town wins* when no Mafia is left alive. *Mafia wins* when the living Mafia are at least as many as the living Town (Detective counts as Town). If everyone is dead the Town is credited (no Mafia remains). Only living, connected participants count; spectators never do.
- **Game over:** the phase machine enters Game Over, a summary shows the winner and **everyone's real role** (the first time roles are revealed besides the executed player). Night victims who were still pending get their morning announcement then. In Game Over every vote/chat/target/tool/visit/attack request is refused, and the match cannot continue. The host can press **Play again** (reloads the Town for everyone; players stay connected).
- **A player leaves mid-match:** their node disappears for everyone; their vote and all votes against them are discarded; if they were the Mafia's target the target is cleared; victory is re-checked at once (e.g. the last Mafia leaving gives the Town the win). Fewer than two participants left ends the match as "ended early".
- **Joining mid-match:** you become a **spectator**: a ghost with no role who only watches (cannot vote, speak, enter houses, or be seen by the living). There is no seamless reconnect: a returning player gets a new connection identity and therefore joins as a spectator until the next match. True rejoin needs the EOS identity <-> peer mapping (not built).
- **Host leaves:** the game ends for everyone; clients return to the main menu with "The host closed the game." Player-hosted games are not cheat-proof against the host and end when the host leaves (no host migration).
