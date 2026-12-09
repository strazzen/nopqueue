# NopQueue – tabellone per Android TV

Mostra in sala d'attesa chi è chiamato e a quale sportello o ambulatorio, e lo annuncia a voce
(se il TV ha la sintesi vocale per la lingua scelta) dopo un gong.

## Avvio in sviluppo

```
flutter pub get
flutter run --dart-define=API_BASE_URL=https://localhost:7030   # con adb reverse tcp:7030 tcp:7030
```

In debug è accettato il certificato di sviluppo ASP.NET per `localhost` e `10.0.2.2`, e l'http in chiaro
(per un'API di sviluppo in rete locale). Le build di rilascio richiedono https.

## Rilascio

```
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com
```

Serve l'SDK Android (platform 36, build-tools, NDK come per l'app giocatori di Klubo) e una chiave di firma.

## Uso

1. Installare e aprire l'app sul TV: mostra un codice di 6 caratteri.
2. Nella dashboard: Tabelloni e totem → Abbina dispositivo, inserire il codice, scegliere la sede
   (ed eventualmente gli sportelli da mostrare, voce, lingua, gong, ripetizioni).
3. Il TV passa da solo al tabellone. Tasto OK del telecomando: prova voce e gong, riconnetti, disabbina.

Se la voce non c'è: Impostazioni del TV → Sintesi vocale, installare il motore (es. Google Speech
Services) e la lingua.
