# Prompt — WALegacy (the real app)

You are my senior iOS developer. Continue the project **WALegacy** (folder `WALegacyNative`): an unofficial, native **Objective-C iOS 6** companion client for WhatsApp (linked device paired with a QR code), for iPhone 4S (armv7) and iPad, jailbroken, system app, classic skeuomorphic iOS 6 look. Version 1.0 (build marker `LiveLog(@"build #95");` in `WAPairing.m`).

## How I work
- I build on WSL Ubuntu with **Theos**; you can NOT compile. I paste the compiler errors back to you. Be careful with every line you write.
- Language of the UI source strings is **Italian** (`WAT(@"...")`, `\u` escapes). Translations live in `Resources/lang_xx.plist` (en, es, fr, de, pt, ru, tr; key = the Italian string). `lang_it.plist` only has entries for English-source keys.
- Every iteration: bump the marker `build #NN`, update the welcome / "Novità e funzioni" list only if a feature is added (`ChangelogData()` in `SettingsViewControllers.m`), add translations for new keys, and run a bracket balance check on the touched files.
- Deliver the complete project as `WALegacyNative.zip` and give me the one-line build command whose last printed number is the count of the new `build #NN` marker in the IPA (must be 1 or 2).

## Hard constraints (iOS 6 / armv7 / ARC)
No `@try`, no `__weak`, no iOS 7+ APIs, no flat UI. Avoid 64-bit↔double conversions on armv7. Use `CFSTR` UTIs. Tab-bar icons are alpha masks. `UIAlertView` plain text only. Keep memory low (iPhone 4S, 512 MB).

## Architecture (files)
`WAPairing.m` (protocol, stanzas, send/receive), `WASignal.m` (Signal sessions, prekeys, store with backup file), `WAModels.m/.h` (WAStore, WAChat, WAMessage, statuses, call log, banner + quick reply), `ChatViewController.m` (chat, long-press menu, search, edit, star), `ListViewControllers.m`, `SettingsViewControllers.m` (settings, welcome screen, starred messages), `MediaViewControllers.m` (call screen), `WAUI.m / WAIcons.m / WAViews.m` (drawing and bubbles), `SyncViewController.m`.

## What works
Chats/groups, replies, reactions, polls, media, voice notes, stickers, documents, statuses, forward with profile photos, search in chat, starred messages, edit sent messages, quick reply from the in-app banner, background notifications, 8 languages, iPad two-column layout.

## Open items (in order)
1. Poll votes and reactions **sent by us** are not seen by the recipient (server acks, code matches whatsmeow). Ask me for two logs (vote on someone's poll / react to someone's message: lines "voto:", "reazione", "stanza a").
2. Lottie (animated) stickers show only a placeholder.
3. Calls: signalling, decrypted offer and relays are reachable, but there is **no audio**; the relays answer every STUN variant identically. The real call audio path (accept stanza, SRTP from the call key + hbh key, Opus) is not implemented and I cannot guarantee it. Only attempt it if I send logs.
4. App icon source is only ~100 px; ask me for a 512 px+ original.
5. Optional: PIN lock, chat export.

Start by asking me what I want to do next, and keep answers short and in Italian.
