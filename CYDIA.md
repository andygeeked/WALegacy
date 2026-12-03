> La guida completa, passo per passo e in italiano, è in **PUBBLICAZIONE.md**.

# Publishing on GitHub and Cydia

Contact for the project: WALEGACY@proton.me

## 1. GitHub (about 10 minutes)
1. On github.com create a **public** repository named `WALegacy` (no README, no licence: they already exist here).
2. In WSL, inside this folder:
   `git init && git add . && git commit -m "WALegacy 1.0" && git branch -M main && git remote add origin https://github.com/<your-user>/WALegacy.git && git push -u origin main`
3. Repository -> Releases -> Draft a new release, tag `v1.0`. Attach `WALegacy.ipa` and the `.deb` from `packages/`. Paste `RELEASE_NOTES.md` as the description.
4. Settings -> General: add the description "Unofficial native WhatsApp companion client for iOS 6" and topics `ios6`, `jailbreak`, `objective-c`, `theos`.

## 2. Website (GitHub Pages)
The site is in `docs/`. Repository -> Settings -> Pages -> Source: *Deploy from a branch*, branch `main`, folder `/docs`.
It goes live at `https://<your-user>.github.io/WALegacy/`.
If your GitHub user is not `AndyLegacySteak`, search-and-replace `AndyLegacySteak` in `docs/index.html` (links to GitHub and to the Cydia source).

## 3. Cydia / Sileo source (free, static)
1. Run `tools/make_cydia_repo.sh` in WSL. It builds the `.deb` and creates `docs/repo/` (`Packages`, `Packages.bz2`, `Packages.gz`, `Release`, `debs/`).
2. Commit and push: `git add docs/repo && git commit -m "Repo update" && git push`.
3. The source URL is `https://<your-user>.github.io/WALegacy/repo/`. In Cydia: Sources -> Edit -> Add.
4. Every new version: bump the number in `control`, rerun the script, push.

BigBoss and the App Store only accept software they approve; a personal source is the safe route for an unofficial client.

## 4. Before the first push, check
- No secrets in the folder (no `.env`, no session files, no logs). `.gitignore` already excludes build output.
- `LICENSE`, `DISCLAIMER.md`, `THIRD_PARTY_LICENSES.md` are present.
- The name "WhatsApp" is only used to say what the app works with, never as the app name or logo.
- Use the Proton address only as a contact; it is already in `control`, `SECURITY.md`, the website and the privacy page.
