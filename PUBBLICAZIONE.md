# Come pubblicare WALegacy (gratis): GitHub + sito + repo Cydia

Tutto quello che segue costa **0 euro**: GitHub è gratuito per i repository pubblici e GitHub Pages ospita sito e repo Cydia senza dominio a pagamento (l'indirizzo sarà `https://TUONOME.github.io/WALegacy/`).

## 0. Prima volta, in WSL
```
sudo apt update && sudo apt install -y git dpkg-dev bzip2 gzip
git config --global user.name "AndyOldTech"
git config --global user.email "TUOID+TUONOME@users.noreply.github.com"
```
L'indirizzo `noreply` (lo trovi in GitHub -> Settings -> Emails) evita di mostrare la tua email vera nei commit. La Proton resta solo come contatto pubblico.

## 1. Account e nome
1. Crea l'account su github.com (gratis). Il nome utente finisce negli indirizzi: scegline uno che ti piace.
2. Dalla cartella del progetto: `tools/set_github_user.sh TUONOME` aggiorna tutti i link (sito, Cydia, README).

## 2. Controllo di sicurezza
`tools/precheck.sh` cerca chiavi, sessioni, log e backup. Deve dire `OK`. Non pubblicare mai file di sessione o log: danno accesso al tuo account WhatsApp.

## 3. Repository su GitHub
1. github.com -> **New repository**, nome `WALegacy`, **Public**, senza README/licenza/gitignore (ci sono già).
2. In WSL, nella cartella del progetto:
```
git init
git add .
git commit -m "WALegacy 1.0"
git branch -M main
git remote add origin https://github.com/TUONOME/WALegacy.git
git push -u origin main
```
Alla password GitHub vuole un **token**: Settings -> Developer settings -> Personal access tokens -> Tokens (classic) -> scope `repo`. Incollalo al posto della password. (Oppure installa `gh` e usa `gh auth login`.)
3. Nella pagina del repo: ingranaggio accanto a About -> descrizione "Unofficial native companion client for iOS 6", topics `ios6`, `jailbreak`, `objective-c`, `theos`.

## 4. Sito gratuito (GitHub Pages)
Repo -> **Settings -> Pages** -> Source: *Deploy from a branch* -> Branch `main`, cartella `/docs` -> Save. Dopo 1-2 minuti il sito è su `https://TUONOME.github.io/WALegacy/`.

## 5. Repo Cydia
```
tools/make_cydia_repo.sh
git add docs/repo
git commit -m "Cydia repo 1.0"
git push
```
Lo script compila (`make package`), copia i `.deb` in `docs/repo/debs` e crea `Packages`, `Packages.bz2`, `Packages.gz` e `Release`. Il `.gitignore` ha già l'eccezione per i `.deb` di quella cartella.
Indirizzo della sorgente da aggiungere in Cydia (Sorgenti -> Modifica -> Aggiungi): `https://TUONOME.github.io/WALegacy/repo/`

**Attenzione iOS 6:** GitHub usa HTTPS moderno. Se Cydia su iOS 6 non riesce a leggere la sorgente (errore di certificato), non è colpa del pacchetto: scarica il `.deb` dalla pagina Releases dal PC e installalo con SSH/Filza (`dpkg -i`). Non posso verificarlo da qui, va provato sul telefono.

## 6. Release con file scaricabili
Repo -> **Releases -> Draft a new release**: tag `v1.0`, titolo "WALegacy 1.0", descrizione = contenuto di `RELEASE_NOTES.md`. Allega `WALegacy.ipa` e il `.deb` di `packages/`.

## 7. Nuova versione
1. Alza il numero in `control`, `Resources/Info.plist` e nell'etichetta di `SettingsViewControllers.m`.
2. `tools/make_cydia_repo.sh`, poi `git add -A && git commit -m "1.0.1" && git push`.
3. Crea la nuova Release e allega i file.

## 8. Limiti gratuiti e cose da sapere
- Repo pubblico gratis; Pages: circa 1 GB di sito e 100 GB di traffico al mese: più che sufficienti.
- Tieni solo l'ultima versione in `docs/repo/debs` (lo script lo fa) per non gonfiare il repo.
- Il progetto non è affiliato a WhatsApp/Meta/Apple e GitHub può rimuovere un repo su richiesta del titolare di un marchio. Usa "WhatsApp" solo per dire con cosa funziona, mai nel nome o nell'icona. Tieni `DISCLAIMER.md` e l'avviso nel sito.
- Non esiste un servizio di assistenza: indica nel README che è un progetto hobby.

## Avviso di aggiornamento nell'app

L'app legge `docs/version.json` dal sito (una volta ogni 6 ore e quando WhatsApp risponde 405).

- **Nuova versione dell'app**: sali il numero `"build"` in `docs/version.json` (deve essere maggiore del numero `kWAAppBuild` in `AppDelegate.m`, che coincide con il marker "build #NN") e carica il nuovo .deb nel repo Cydia. Chi ha una build più vecchia vede "Aggiornamento disponibile".
- **WhatsApp cambia versione (errore 405)**: modifica `"waRev"` con il nuovo numero (il campo `client_revision` che si trova in https://web.whatsapp.com/sw.js). Le app lo applicano da sole, senza reinstallare.
