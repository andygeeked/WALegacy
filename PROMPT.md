# Prompt — WALegacy (the real app)

You are my senior iOS developer. Continue the project **WALegacy** (folder `WALegacyNative`): an unofficial, native **Objective-C iOS 6** companion client for WhatsApp (linked device paired with a QR code), for iPhone 4S (armv7) and iPad, jailbroken, system app, classic skeuomorphic iOS 6 look. Version **1.0.8** in progress (1.0.7 is published) (build marker `LiveLog(@"build #145");` in `WAPairing.m`, and `kWAAppBuild = 141` in `AppDelegate.m`, and `docs/version.json`; 1.0.6 is already published). Site SEO (title "WALegacy iOS 6", sitemap.xml, robots.txt) is done; the Search Console verification meta tag is still to be added when the user sends it. Author credit AndyOldTech, copyright andygeeked, source-available, All Rights Reserved (no GPL), repo `andygeeked/WALegacy`.

## How I work
- I build on WSL Ubuntu with **Theos**; you can NOT compile. I paste the compiler errors back to you. Be careful with every line you write.
- Language of the UI source strings is **Italian** (`WAT(@"...")`, `\u` escapes). Translations live in `Resources/lang_xx.plist` (en, es, fr, de, pt, ru, tr; key = the Italian string). `lang_it.plist` only has entries for English-source keys.
- Every iteration: bump the marker `build #NN`, update the welcome / "Novità e funzioni" list only if a feature is added (`ChangelogData()` in `SettingsViewControllers.m`), add translations for new keys, and run a bracket balance check on the touched files.
- Every change also goes in: "Versione 1.0.x" of `ChangelogData()`, the 7 plists, the "Version 1.0.x" fixbox in `docs/index.html`, and a republish of the artifact site. Per delivery: bump the build in the 3 places, run `/tmp/bal.py` and `tools/precheck.sh`, rebuild the zips (WALegacyNative, WALegacyTechnicalPreview with marker `build #NN TECH`, WALegacySite). Never send WALegacyPreview. Exclude README.md from the Native/TP zips. With every build also give ALL the commands: build Public Beta IPA, build TechnicalPreview IPA (extract each zip into its own folder), and the GitHub publish (`make_cydia_repo.sh`, git commit/pull --rebase/push, `gh release create v1.0.x-bNN`).
- Never write a Python replace with an anchor that can match twice or an index that can fail: assert the count first (a bad replace once corrupted WAPairing.m).
- Deliver the complete project as `WALegacyNative.zip` and give me the one-line build command whose last printed number is the count of the new `build #NN` marker in the IPA (must be 1 or 2).

## Hard constraints (iOS 6 / armv7 / ARC)
No `@try`, no `__weak`, no iOS 7+ APIs, no flat UI. Avoid 64-bit↔double conversions on armv7. Use `CFSTR` UTIs. Tab-bar icons are alpha masks. `UIAlertView` plain text only. Keep memory low (iPhone 4S, 512 MB).

## Architecture (files)
`WAPairing.m` (protocol, stanzas, send/receive), `WASignal.m` (Signal sessions, prekeys, store with backup file), `WAModels.m/.h` (WAStore, WAChat, WAMessage, statuses, call log, banner + quick reply), `ChatViewController.m` (chat, long-press menu, search, edit, star), `ListViewControllers.m`, `SettingsViewControllers.m` (settings, welcome screen, starred messages), `MediaViewControllers.m` (call screen), `WAUI.m / WAIcons.m / WAViews.m` (drawing and bubbles), `SyncViewController.m`.

## What works
Status likes (reaction via `status@broadcast`), read receipts switch, document pause/cancel, single-photo crop, contact rename, Chat media grid, keychain+file login backup (the file copy wins), auto update check, stable connection with idle pings. Chats/groups, replies, reactions, polls, media, voice notes, stickers, documents, statuses, forward with profile photos, search in chat, starred messages, edit sent messages, quick reply from the in-app banner, background notifications, 8 languages, iPad two-column layout.

## Open items (in order)
1. Poll votes and reactions **sent by us** are not seen by the recipient (server acks, code matches whatsmeow). Ask me for two logs (vote on someone's poll / react to someone's message: lines "voto:", "reazione", "stanza a").
2. Lottie (animated) stickers show only a placeholder.
3. Calls: signalling, decrypted offer and relays are reachable, but there is **no audio**; the relays answer every STUN variant identically. The real call audio path (accept stanza, SRTP from the call key + hbh key, Opus, relay handshake) is not implemented and I cannot guarantee it: it needs the full `chiamata nodo:` log lines of one incoming call answered on the phone (build 160 logs up to 6000 characters per node) and, for the relay handshake, a capture of the official client. Meanwhile (build 160) the phone and video buttons in the chat header and in the contact info offer a normal phone call (`tel:`) or FaceTime video to the contact's number (`WAOfferSystemCall` in ExtraViewControllers.m); groups, chats without a number and devices without Phone/FaceTime keep the old notice.
4. App icon source is only ~100 px; ask me for a 512 px+ original.
5. Optional: PIN lock, chat export.

Known: history media is no longer downloaded (only live photos are kept); chat updates are deferred while scrolling; incoming edits from friends are unverified (need a log with `rx plain` lines); a user on iPhone 4S/iOS 6.1.3 reported a freeze at launch on build 106 (GitHub issue #2).

Start by asking me what I want to do next, and keep answers short and in Italian.


Latest findings (build 167; Cydia Version is 1.0.12; iMessage bubble style added; iPad right pane shows a card (WAPaneViewController in AppDelegate.m) for Status/Calls/Archived/Starred/Settings/Profile and keeps the open chat in heldChat until the user is back on Chats): the server closes the connection after bursts of read receipts (now spaced 0.6 s, history older than 3 days skipped); notification posting now logs `notifica: mostrata` / `notifica: chat silenziata` to diagnose missing notifications; last crash SIGNAL 11 in a main-thread UI event is still unexplained; the login is lost when switching between .deb (system app) and IPA (user app) installs; no custom notification sound (cancelled).

Build 125: unblock fixed to use the exact LID jid from the block list; the server answers 400 to the plain phone-number form; notifications confirmed working on build 124 (`notifica: mostrata`). Open: E-NOSESSION decrypt errors from some @lid senders.
