# Rambutan 0.1.12 per amd64

Il Click amd64 usa gli stessi sorgenti applicativi della 0.1.12 ARM64, con runtime
.NET `linux-x64` e strumenti nativi x86-64. AXAML, UTDotNet, Media Hub, metadati,
browser Qt 5 e Content Hub restano gli stessi. La verifica del 29 novembre 2026
è stata eseguita nel container ufficiale Ubuntu Touch 24.04; non era disponibile
un dispositivo Ubuntu Touch amd64 fisico.

## Compilazione

```bash
scripts/build-click.sh amd64
```

Lo script usa `clickable/amd64-ut24.04-2.x-amd64:latest`, produce
`artifacts/click/rambutan.milattanzio_0.1.12_amd64.click` e separa strumenti,
browser, staging e risultati della review da quelli ARM64. Il manifest condiviso
mantiene ARM64 come valore predefinito; quello nel Click viene impostato in base
all'argomento. Non cambia il pacchetto ARM64 già pubblicato.

- Dimensione amd64: **215476250 byte**.
- SHA-256: `7754231ebfc452d960b8388096c8f5f3e88f939a6dc1573545c88d09c8c79026`.
- Runtime: .NET 10 self-contained, senza trimming, AOT o single-file.
- Qt base: `5.15.13+dfsg-1ubuntu1`.
- Qt WebEngine: `5.15.19+dfsg-1ubports1+0~20250719071549.8+ubports~dev~1.gbp32a4d7`.
- FFmpeg 9.0.2, yt-dlp 2026.10.26 e Deno 2.9.8; URL e hash distinti per
  architettura in `packaging/native-tools.json`.

L'immagine di build e il suo digest sono in `artifacts/click/amd64/build-image.txt`.
Il vecchio `click-review` locale restituisce 2 perché non conosce la policy
`ubuntu/2404.2`; il log completo è `artifacts/click/amd64/review.txt`.

## Verifiche

- Build Release e build dei test: zero errori e zero avvisi.
- 82 test mirati per dialoghi, playlist, importazione, accesso e integrazione UT:
  tutti passati.
- Test C++ di cookie, geometria della tastiera e tentativi d'importazione passati;
  `qmllint` passato per browser e selettore file.
- Tutti i **32 file ELF** nello staging sono x86-64; manifest e sette eseguibili
  richiesti verificati con `scripts/verify-click-architecture.py`.
- Nel container ufficiale, `ldd` risolve tutte le dipendenze dei sette eseguibili.
  FFmpeg e FFprobe si avviano; FFmpeg elabora un segnale sintetico; yt-dlp e Deno
  riportano le versioni attese; Deno esegue codice JavaScript.
- Il launcher del pacchetto avvia l'app in modalità demo isolata, senza rete o
  credenziali. Xvfb permette di verificare il rendering della Home AXAML; la
  cattura generata dalla sonda dell'app è `artifacts/verification/amd64/app-render.png`.
- Il browser di prova, compilato con lo stesso sorgente e Qt 5, carica la pagina
  sintetica QML e termina correttamente tramite il protocollo su stdin. Nel solo
  container isolato è stato necessario disabilitare il sandbox Chromium; questa
  impostazione non è presente nel launcher o nel Click. Il browser di prova non
  è incluso nel pacchetto distribuito.
- Il Click ARM64 conserva lo SHA-256
  `9914f042c64e4794d2a2e19d758adf1044b6490952df7c573f7f93acf1ac9a9c`.

Log locali: `artifacts/verification/amd64/`. La prova nel container non verifica
Lomiri, Maliit, Content Hub con il Gestore file, riproduzione Media Hub in
background o accesso Google su hardware amd64. Questi flussi erano già stati
provati sul Fairphone 5 ARM64, come descritto negli altri documenti della release.
