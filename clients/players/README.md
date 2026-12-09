# NopQueue — app giocatori

App Flutter (Android) per i giocatori di NopQueue: account, profilo, club (collegamenti, consensi,
inviti). Decisioni, ambiente di sviluppo e insidie sono in [`docs/NOPQUEUE.md`](../../docs/NOPQUEUE.md).

```bash
flutter pub get
flutter analyze
flutter test
adb reverse tcp:7030 tcp:7030      # l'emulatore raggiunge l'API locale su https://localhost:7030
flutter run                        # oppure: flutter build apk --debug
```

L'URL dell'API si cambia con `--dart-define=API_BASE_URL=https://…` (default `https://localhost:7030`).
