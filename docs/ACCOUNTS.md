# Accounts, friends and achievements

## Sign-in (first screen)
| Choice | What it is | Gives you |
|---|---|---|
| **Epic Games** | Browser sign-in through Epic Account Services | name from Epic, friends & requests, join friends, presence, achievements synced to your Epic account, voice, online lobbies |
| **Guest** | EOS device-id login (anonymous) | voice, online lobbies, local achievements |
| **Offline** | nothing online | practice mode, local achievements |

Guest sign-in is chosen on the auth screen at each launch. The device identity remains available, but the game does not start a network login before showing the first screen; this keeps Offline accessible if EOS setup is slow.

"Remember my choice" stores the method in `user://auth.cfg`; Offline enters automatically on the next launch, Guest waits for a click, and Epic accounts use EOS persistent auth so the next start needs no browser. Sign out from the profile card (main menu) or Settings.
Implementation: `AuthService` autoload (`scripts/networking/auth_service.gd`), screen `scenes/menu/AuthScreen.tscn`.

### What was verified
- Guest sign-in / sign-out against the real EOS: **works** (live).
- Epic sign-in: the request reaches Epic and the browser flow starts, **but the first attempt returned `AuthScopeNotFound`**: the product has not (fully) enabled the Epic Account Services permissions. The code then retries with fewer scopes (Basic Profile + Presence, then Basic Profile only). A complete browser sign-in has **not** been completed by me (it needs a human), so Epic login, friends and presence are **untested end to end**.

### Epic Developer Portal checklist (you do this once)
1. Product Settings -> **Epic Account Services** -> your application -> **Permissions**: enable *Basic Profile*, *Online Presence* and *Friends*.
2. Same page: fill in the application name/icon and a **Linked client** policy with those permissions.
3. In *Clients* make sure the client you put in `eos_credentials.cfg` uses a Client Policy that allows **Epic Account Services** (not only Connect).
4. Optional sync: create the achievements and stats listed in `docs/ACHIEVEMENTS.md`.
If a permission is missing the game says so on the sign-in screen / in the Friends window instead of failing silently.

## Friends
`FriendsService` (`scripts/networking/friends_service.gd`), window `FriendsPanel` (main menu and lobby).
- **Friends** tab: your Epic friends, online dot, what they are doing, **JOIN** when they are in an open lobby.
- **Requests**: accept / decline incoming requests, see sent ones.
- **Recent players**: people you shared a room with (needs their Epic id, i.e. they signed in with Epic) with an **ADD** button; the lobby roster and the game-over screen show a **+** button too.
- Presence: while you are in a lobby or match, friends see "MafiaX - Hosting a game" and the lobby id (presence record `mxlobby`); JOIN uses it.
Guests/offline players see a friendly explanation instead of the list.

## Achievements
See `docs/ACHIEVEMENTS.md`.

## Where each feature is used
- **Account card** (main menu): who you are, switch account.
- **Friends**: main menu button (badge = requests or friends online), lobby top bar, roster "+", game-over "+".
- **Trophies**: main menu button (badge = unlocked count), toast whenever one unlocks.
- **Voice**: see `docs/VOICE.md`.
