# Voice chat

Technology: **EOS RTC** (voice rooms through Epic's servers, no extra service to run). One RTC room per game, owned by the host's EOS lobby.

## How a room comes to life
1. Anyone signed in as Guest or Epic who presses **HOST GAME** also opens a public EOS lobby with a voice room (`EosService.create_lobby_async`, `enable_rtc_room`).
2. The host shares the lobby id with everyone who connects to the game (`Net.publish_voice_room`), however they found it (IP, EOS list, friends). `VoiceService` joins that lobby by id and the room connects.
3. Each client sends its EOS product-user id to the host with its nickname (`Net.identities`), so every voice can be matched with a game player. Players without an EOS id (offline) simply have no voice.

## Rules (server decides, `VoiceRules` + `VoicePolicy`)
| Phase | Who can talk | Who hears them |
|---|---|---|
| Lobby, Game over | everyone | everyone |
| Day, Voting, Gallows, Morning | living players | living players (ghosts overhear) |
| Night (Mafia phase) | Mafia **inside the hideout** | Mafia inside the hideout (ghosts overhear) |
| Night (Detective phase, before dawn) | nobody alive | - |
| Dying / dead | nobody | nobody |
| Ghosts | ghosts | other ghosts; ghosts hear every living voice |

By day voices are **proximity based** (full volume within ~260px, fading to 18% at ~1000px; Settings can turn it off). The server sends each player privately the list of peers they may hear and whether their mic may transmit; the player's client applies it with per-participant mute and volume (`update_receiving`, `update_participant_volume`, `update_sending`). The list only ever contains what that player may know.

## Controls
- Mic button in the HUD or **M**: mute. **Hold V** in push-to-talk mode (Settings -> Voice chat). Input/output device selection, mic volume and voice volume are in Settings. The HUD chip shows "Mic ON / Mic OFF / Hold V to talk / Voice: quiet now / Voice off". A speaker icon appears above whoever is talking and in the lobby roster; talking time counts toward the *Loud and Clear* achievement.

## Limits you should know
- Enforcement is **client-side**: a modified client could listen to voices it should not hear (the host is trusted anyway). Only what the server sends (the allow-list) is private. Hard-muting at Epic's side is possible for the host but not used.
- Requires EOS RTC to be enabled for the deployment (it is, verified) and an internet connection; behind strict NATs Epic relays the audio.
- Verified automatically: rules, per-player policy over the network, joining the real EOS voice room from two processes, mapping players to voices, applying mute/volume. **Not verified by me: actual sound** (no microphone/speakers in my environment). Please test with two people.
