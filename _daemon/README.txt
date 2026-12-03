WALegacy Background Service (solo iPhone/iPad con jailbreak)

Costruire:   cd _daemon && make package        (crea packages/com.andylegacylabs.walegacyd_1.0.0_iphoneos-arm.deb)
Installare:  copia il .deb sul dispositivo e installalo (Filza / SSH: dpkg -i file.deb). Parte da solo.
Cosa fa:     ogni minuto controlla se WALegacy e' in esecuzione; se non lo e' (chiusa dal multitasking, dopo un riavvio)
             la avvia in background, senza aprire lo schermo, cosi' le notifiche continuano ad arrivare.
Pausa:       touch /var/mobile/walegacy.off        Riprendi: rm /var/mobile/walegacy.off
Log:         /var/mobile/walegacyd.log
Rimuovere:   dpkg -r com.andylegacylabs.walegacyd
