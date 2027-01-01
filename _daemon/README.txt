WALegacy Background Service (solo iPhone/iPad con jailbreak)

E' incluso nel pacchetto principale com.andylabs.walegacy: si installa insieme all'app (il vecchio pacchetto separato
com.andylegacylabs.walegacyd viene sostituito da solo).
Cosa fa:   ogni minuto controlla WALegacy. Se non e' in esecuzione (chiusa dal multitasking, dopo un riavvio) la avvia in
           background, senza aprire lo schermo. Se e' in esecuzione ma iOS l'ha sospesa (l'app non aggiorna piu'
           /var/mobile/walegacy.beat da 150 secondi) la risveglia in background.
Pausa:     l'interruttore "Resta attiva in background" nelle impostazioni, oppure   touch /var/mobile/walegacy.off
Riprendi:  rm /var/mobile/walegacy.off
Log:       /var/mobile/walegacyd.log
