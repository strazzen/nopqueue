# NopQueue – stato del progetto e decisioni

Gestione delle code di attesa per strutture (sanitarie e non): totem, sportelli, tabelloni TV e app per
gli utenti. Questo documento raccoglie decisioni, regole di dominio e insidie, per riprendere il lavoro da
qualsiasi PC o sessione. Convenzioni generali del kit in [`AGENTS.md`](../AGENTS.md).

Ultimo aggiornamento: 2026-12-15 · Repository GitHub: [`strazzen/nopqueue`](https://github.com/strazzen/nopqueue), branch `main`.

## Base tecnica

- Nato da **Klubo** (stessa base FullStackHero, stesse scelte): monolite modulare .NET **10** (passaggio a .NET 11
  rimandato, deciso il 2026-12-07), PostgreSQL, Flutter per le app (Android, iOS; TV Android).
- **Un tenant per azienda**; il tenant **condiviso degli utenti** `visitors` (modulo Visitors) contiene gli account di
  chi frequenta strutture di aziende diverse. Il tenant `root` è la piattaforma.
- Tolti da Klubo: Courts, Bookings, Messaging, Documents, Members, loghi e migrazioni. Restano i moduli del kit e Push
  (da riadattare). Le migrazioni sono state rigenerate da zero (`Initial<Modulo>`, una per modulo).

## Preferenze di lavoro

- Si comunica in **italiano**.
- **Commit e push solo su richiesta**; autore dei commit `Vincenzo Strazzullo <vincenzo.strazzullo@4utime.it>`.
- Prima di un nuovo modulo si chiariscono le regole di dominio con domande mirate.
- `src/BuildingBlocks` non si tocca senza approvazione esplicita.

## Modulo Visitors (`src/Modules/Visitors`, route `api/v1/visitors`, ordine 660)

- Tenant condiviso `visitors` ("NopQueue Utenti"), creato dal DbMigrator in ogni ambiente. Chi si registra lì riceve il
  ruolo **`Visitor`** senza permessi (mai `Basic`); `PlayerRoleSync` lo riallinea.
- **Profilo** (`VisitorProfile`, id = id dell'account): nome, cognome, telefono (obbligatori), email (dall'account),
  data di nascita. `GET/PUT /visitors/me`. Senza profilo l'app non può prendere numeri: 409
  `visitors.profile.required`.
- **Cosa vede l'azienda** (deciso il 2026-12-07): dal **primo ticket o appuntamento** con quell'azienda nasce un
  `CompanyLink` (primo e ultimo contatto); da quel momento lo staff vede nome, cognome, telefono, email e data di
  nascita: `GET /visitors?search=` (paginato), `GET /visitors/{userId}`, permesso `Visitors.Visitors.View`, e nome e
  telefono sui ticket del pannello sportello (`StaffTicketDto.VisitorName/VisitorPhone`). Un'altra azienda non vede
  nulla. L'utente vede chi lo vede: `GET /visitors/me/companies`.
- **Eliminazione account**: dall'app con la password (`POST /visitors/me/delete-account`) o dalla pagina web con il link
  via email (`/visitors/account-deletion/request|confirm`, `AccountDeletion:PageUrl` in configurazione). Ogni modulo
  cancella i suoi dati con `IVisitorDataEraser` (Push: dispositivi e preferenze; Queues: toglie l'utente dai ticket, che
  restano per le statistiche come ticket da totem), poi profilo, collegamenti e account.

## Modulo Queues (`src/Modules/Queues`, route `api/v1/queues`, ordine 710)

Dati di piattaforma come in Klubo: tutte le entità sono `IGlobalEntity` con `TenantId` esplicito, `QueuesDbContext`
usa sempre il DB condiviso, `QueuesAccess` decide chi chiama (staff → tenant dell'azienda; utente → tenant condiviso;
`root` e utenti esclusi dalle API dello staff).

- **Sede** (`Site`): un'azienda ha più sedi. Indirizzo, coordinate, **fuso orario** (default `Europe/Rome`), **raggio**
  entro cui si può prendere il numero dall'app (richiede le coordinate).
- **Servizio** (`QueueService`) = una coda: **lettera** (1–2, unica nella sede, stampata sul numero: `A012`), nome,
  minuti medi, "numero dall'app" sì/no, **fasce orarie settimanali** in ora locale (no fasce oltre mezzanotte, no
  sovrapposizioni). Fuori fascia totem e app non danno numeri; lo sportello sì.
- **Sportello/ambulatorio** (`Counter`, tipo `Desk`/`Room`): serve uno o più servizi della sua sede; si **apre** e si
  **chiude**; un solo ticket attivo alla volta (indice unico parziale `UX_Tickets_ActivePerCounter`).
- **Coda unica** per totem, app e sportello. Numeri per servizio e **giorno locale** della sede (indice unico
  servizio+giorno+progressivo; due totem insieme: chi perde prende il numero dopo).
- **Ordine di chiamata** (`QueueOrdering`, funzioni pure testate): urgenti prima di tutti; prioritari come se fossero
  arrivati **N minuti prima** (default 20: passano chi è appena arrivato, non chi aspetta da molto); appuntamento in
  orario tiene il suo posto, in anticipo non scavalca, in ritardo oltre la tolleranza (default 10') diventa un arrivo
  normale. Stima = ⌈(davanti+1) × minuti medi / sportelli aperti⌉.
- **Ticket**: `Waiting → Called → Serving → Done`, oppure `NoShow`, `Cancelled`; richiamo (conta i richiami), rimessa in
  coda (anche dopo un "non presentato"), **trasferimento** a un altro servizio della sede mantenendo numero e anzianità,
  cambio priorità. Due sportelli che chiamano insieme: concorrenza ottimistica su `xmin`, il secondo passa al successivo.
- **Priorità dal totem e dall'app**: normale o prioritario; **urgente solo dallo sportello**.
- **App** (provvisorio): numero solo se il servizio lo consente, è in fascia e il telefono (posizione approssimativa
  inviata dall'app) è entro il raggio della sede; un ticket aperto per utente e servizio; annullabile finché in attesa.
  Il ticket porta solo l'id dell'utente, mai il nome; in sala si vede solo il numero.
- **Regole dell'azienda** (`/queues/settings`): anticipo dei prioritari, tolleranza appuntamenti, soglia "quasi il tuo
  turno", **conservazione** di ticket e appuntamenti (default 365 giorni), e per gli appuntamenti: giorni prenotabili
  dall'app (60), ore minime per annullare dall'app (2), anticipo del check-in (60'), raggio del check-in dall'app (300 m).
- **Chiusura del giorno**: job `queues-day-close` ogni ora: i ticket rimasti aperti da un giorno locale passato si
  chiudono come annullati e gli sportelli della sede si chiudono; gli appuntamenti finiti senza check-in diventano
  "non presentato"; ticket e appuntamenti oltre la conservazione si cancellano.
- **Statistiche** per sede e periodo (max 92 giorni): emessi, serviti, non presentati, annullati, in attesa ora, attesa
  media e massima (dal riferimento alla chiamata), durata media del servizio, carico per ora locale.
- **Permessi**: `Queues.Setup.View` (basic) / `.Manage`, `Queues.Desk.View` (basic) / `.Operate`,
  `Queues.Devices.View` (basic) / `.Manage`, `Queues.Appointments.View` (basic) / `.Manage`, `Queues.Stats.View`.
- Codici di errore 409 per le app: `queues.service.closed`, `queues.remote.disabled`, `queues.remote.distance`,
  `queues.ticket.duplicate`, `queues.counter.busy`, `queues.counter.closed`; appuntamenti:
  `queues.appointment.slot_taken`, `.too_far_ahead`, `.limit`, `.not_booked`, `.cancel_too_late`,
  `queues.checkin.too_early`, `.too_late`, `.unavailable`; QR: `queues.qr.disabled`, `queues.qr.distance`.
- Gli enum viaggiano come **testo** sia in REST sia su SignalR (`JsonStringEnumConverter` sugli enum dei Contracts:
  senza, SignalR li mandava come numeri).

### Dispositivi: tabelloni TV e totem

- Il dispositivo non è un utente: `POST /devices/register` (anonimo, rate limit `auth`) restituisce un **codice di
  abbinamento** di 6 caratteri senza caratteri ambigui (niente 0/O, 1/I/L) e un **token** segreto; nel DB c'è solo
  l'hash SHA-256. Il codice vale 24 ore.
- Lo staff abbina dalla dashboard (`POST /devices/pair` con codice, sede, nome, impostazioni); può rinominare,
  scegliere sportelli e servizi da mostrare (vuoto = tutti), voce, lingua, gong, ripetizioni (1–3) e **revocare**.
- Il dispositivo chiama con l'header `X-Device-Token`: `GET /devices/status`, `GET /devices/board` (tabellone),
  `GET /devices/kiosk/services` e `POST /devices/kiosk/tickets` (totem).
- **Tempo reale**: hub dei dispositivi `/api/v1/queues/devices/hub?device=<token>` (`BoardHub`, anonimo: il token si
  verifica alla connessione, un token errato viene disconnesso), gruppi `site:{id}` e `device:{id}`. Eventi
  `TicketCalled` (la chiamata, così il TV la mostra e la annuncia subito), `QueueChanged` { siteId }, `DeviceChanged`
  (impostazioni cambiate o revoca). Staff e utenti ricevono `QueuesChanged` { siteId } sull'hub del kit (`tenant:{id}`,
  `user:{id}`). Nessun dato personale negli eventi.
- `BoardStateDto.UtcOffsetMinutes`: il TV mostra l'ora **della sede**, mai quella del proprio orologio o fuso.

## App tabellone per Android TV (`clients/board`, Flutter)

Package `app.nopqueue.board`, Flutter 3.50 / Dart 3.14. Vedi [`clients/board/README.md`](../clients/board/README.md).

![Tabellone](img/tabellone-tv.png)

- **Abbinamento**: al primo avvio si registra e mostra il codice grande; ogni 5 s controlla se è stato abbinato.
  Token in `flutter_secure_storage`; codice rinnovato dopo 23 ore; token revocato → nuovo codice.
- **Tabellone**: chiamata in corso in grande (pulsa all'arrivo), chi è a ogni sportello/ambulatorio, ultime chiamate
  con orario, persone in attesa per servizio, ora e data della sede, avviso se la connessione cade.
- **Annuncio**: gong (`assets/sounds/chime.wav`, generato) e poi voce con la sintesi vocale del TV (`flutter_tts`,
  lingua dalle impostazioni, es. "Numero A 12, Sportello 3", il numero letto come numero), ripetuto quanto configurato.
  Se il TV non ha la voce per quella lingua: solo gong e schermo. Le chiamate si mettono in fila, ognuna resta in
  evidenza almeno 6 s.
- **Affidabilità**: hub con riconnessione infinita (2, 5, 10, 30, 60 s) più ricarica ogni 30 s; una chiamata vista da
  una delle due vie si annuncia una volta sola (chiave ticket+richiamo) e solo se recente (meno di 2'), così dopo un
  riavvio il TV non rilegge la mattinata.
- **TV**: launcher Leanback con banner, nessun touchscreen richiesto, orizzontale, schermo intero, **schermo sempre
  acceso** (`FLAG_KEEP_SCREEN_ON` in `MainActivity`; il plugin wakelock è stato tolto perché restava bloccato),
  **avvio all'accensione** (`BootReceiver`; alcuni TV Android 10+ lo bloccano se l'app non è il launcher predefinito).
- Tasto **OK** del telecomando: menu con stato della voce, **Prova voce e gong**, Riconnetti, Disabbina.

### Appuntamenti (fatto il 2026-12-09, deciso il 2026-12-07)

![Chiamata in ambulatorio](img/tabellone-ambulatori.png)

- **Tipologie** (`AppointmentType`) per servizio: nome, descrizione, **durata 5–240'**, prenotabile dall'app sì/no
  (no = solo lo staff), attiva. Una nuova durata vale per le prenotazioni nuove.
- **Agenda per ambulatorio** (`AgendaWindow`): fasce settimanali in ora locale con le tipologie che l'ambulatorio fa (solo
  tipologie dei servizi che serve; niente sovrapposizioni; `PUT /counters/{id}/agenda` sostituisce tutto, gli
  appuntamenti già presi restano). **Blocchi** (`AgendaBlock`, ora locale → UTC): ferie, riunioni.
- **Slot** (`AppointmentSlots.Free`, funzione pura testata): partono dall'inizio della fascia e avanzano della durata della
  tipologia; liberi se nel futuro e senza sovrapposizioni con appuntamenti (prenotati o arrivati) e blocchi; gli orari
  che non esistono per il cambio dell'ora sono saltati.
- **Prenotazione** (`AppointmentBook`): lo slot deve essere uno di quelli liberi, ricontrollato sotto un **lock per
  ambulatorio** (`pg_advisory_xact_lock`): 10 prenotazioni simultanee dello stesso slot → 1 sola riesce. L'utente: solo
  tipologie prenotabili, entro i giorni dell'azienda, al massimo **3 appuntamenti attivi per azienda**, mai due
  sovrapposti; serve il profilo e da lì l'azienda lo vede. Lo staff: qualsiasi tipologia e giorno, per un utente che
  l'azienda già vede o per un **ospite** (nome e telefono), con note.
- **Codice** di 6 caratteri (stesso alfabeto dei dispositivi) unico tra gli appuntamenti prenotati dell'azienda.
- **Annullamento**: l'utente fino a N ore prima (default 2), lo staff fino all'inizio.
- **Arrivo (check-in)**: da `CheckInEarlyMinutes` prima dell'inizio fino alla fine dello slot. Dall'**app** solo se la
  sede ha le coordinate e il telefono è entro il raggio del check-in; al **totem** con il codice (spazi, trattini e
  minuscole ammessi). Il check-in crea il ticket `Appointment` del servizio con l'orario dell'appuntamento come
  riferimento (in orario tiene il posto) e **assegnato all'ambulatorio** (`Ticket.AssignedCounterId`): solo
  quell'ambulatorio lo vede nella coda e lo chiama; un trasferimento lo libera. Il ticket nel pannello porta
  appuntamento, orario e nome.
- **API**: staff `GET /sites/{id}/appointments?day=`, `GET /appointment-types/{id}/availability?day=&counterId=`,
  `POST /appointments`, `POST /appointments/{id}/cancel`; configurazione `…/services/{id}/appointment-types`,
  `PUT /appointment-types/{id}`, `GET|PUT /counters/{id}/agenda`, `POST /counters/{id}/agenda/blocks`,
  `DELETE /agenda/blocks/{id}`; app `GET /me/sites/{id}/appointment-types`,
  `GET /me/appointment-types/{id}/availability?day=`, `POST|GET /me/appointments`, `POST /me/appointments/{id}/cancel`,
  `POST /me/appointments/{id}/check-in`; totem `POST /devices/kiosk/check-in`.
- **Eliminazione account**: gli appuntamenti futuri si annullano (lo slot si libera), i passati restano anonimi.
- Il tabellone intitola il riquadro "Agli sportelli", "Negli ambulatori" o "Sportelli e ambulatori" secondo cosa chiama.

### QR code della sede (fatto il 2026-12-14)

Per chi non può o non vuole installare l'app: un **QR code fisso per sede**, stampato e affisso, apre una pagina web dove
si prende il numero dal browser e lo si segue fino alla chiamata. Niente account e niente dati personali.

![Pagina del QR sul telefono](img/qr-telefono.png)

- **Sede**: `Site.QrCode` (16 caratteri, stesso alfabeto senza caratteri ambigui, indice unico) e `QrEnabled`. Il QR
  **non scade**. Si può **spegnere e riaccendere** mantenendo lo stesso codice, oppure generare un **nuovo codice**: il
  vecchio smette subito di funzionare e i cartelli vanno ristampati. Per accenderlo servono le **coordinate** della sede,
  che finché il QR è acceso non si possono togliere.
- **Servizio**: interruttore `AllowQr` ("numero dal QR"), separato da "numero dall'app"; valgono le fasce orarie.
- **Posizione**: il browser chiede la posizione; il numero si dà solo entro il **raggio di presenza** dell'azienda
  (`CheckInRadiusMeters`, lo stesso del check-in dall'app, default 300 m), allargato dell'accuratezza dichiarata dal
  telefono fino a **150 m** al massimo (al chiuso la posizione è imprecisa). Senza permesso la pagina spiega di usare il
  totem o lo sportello.
- **Priorità**: normale o prioritario, come al totem; urgente solo dallo sportello.
- **Ticket** `Source = Qr`, anonimo come quello del totem. Il telefono riceve una **chiave segreta** (32 byte) che tiene
  nel browser (`localStorage`): inquadrando di nuovo il QR rivede lo stesso numero invece di prenderne un altro. Nel DB
  c'è solo l'hash SHA-256 (`Ticket.WebKeyHash`).
- **Pagina** (`/q/{codice}` nella dashboard, pubblica): numero grande, servizio e stato (in attesa, **"Tocca a te! Vai a
  Sportello 3"**, in servizio, concluso, non presentato, annullato). Alla chiamata e a ogni **richiamo**: suono (Web Audio,
  sbloccato dal tocco su "Prendi il numero"; dopo una ricarica c'è un pulsante "attiva suono") e vibrazione, una volta
  sola per chiamata. Schermo tenuto acceso (Wake Lock) dove il browser lo consente. A telefono bloccato il browser non
  può avvisare: la pagina chiede di tenerla aperta.
- **Tempo reale**: la pagina si collega all'hub dei tabelloni con la chiave (`?ticket=<chiave>`), entra solo nel gruppo
  `site:{id}` e a ogni evento ricarica il suo numero (gli eventi non portano dati personali); in più ricarica ogni 30 s.
  Così molti telefoni sul Wi-Fi della struttura (stesso IP) restano sotto il limite di richieste per IP (300/min).
- **API**: staff `PUT /sites/{id}/qr` { enabled }, `POST /sites/{id}/qr/new-code` (`Queues.Setup.Manage`), `SiteDto`
  porta `QrEnabled`/`QrCode`, `QueueServiceDto` e i comandi del servizio `AllowQr`; anonime `GET /web/sites/{codice}`,
  `POST /web/sites/{codice}/tickets`, `GET /web/ticket` (header `X-Ticket-Key`).
- **Dashboard**: pagina **Code → QR code** (`/queues/qr`): per ogni sede interruttore del QR, anteprima, link, servizi
  abilitati, nuovo codice; **cartello A4** da stampare (`/queues/qr/{sede}/print`). Il link del QR usa l'indirizzo della
  dashboard da cui si stampa: in produzione va stampato dal dominio pubblico.
- La chiusura del giorno annulla anche i numeri del QR rimasti aperti; la conservazione li cancella come gli altri.

### Chiamata del medico (fatto il 2026-12-15, deciso il 2026-12-07 e il 2026-12-15)

Chi chiama è il responsabile dell'ambulatorio in quel momento (il medico), con un **solo gesto** per tutta la giornata.

![Pagina Ambulatorio](img/ambulatorio.png)

- **Chiudi e chiama** (`QueueEngine.CallNextAtCounterAsync`): se l'ambulatorio è chiuso **si apre da solo**; il paziente
  in corso (chiamato o in visita) si chiude come **servito**; poi si chiama il successivo con le regole della coda. Coda
  vuota: nessuna chiamata, l'ambulatorio resta aperto. Un ambulatorio disattivato rifiuta (`queues.counter.closed`).
- **Richiama**: ripete la chiamata del paziente chiamato (tabellone e voce); se nessuno è chiamato non fa nulla.
- **Pulsante Wi-Fi commerciale** (es. Shelly Button1, Shelly BLU con gateway), niente firmware: dalla dashboard si crea un
  pulsante per l'ambulatorio e si ottengono due link segreti da incollare nelle azioni del pulsante:
  pressione singola `…/api/v1/queues/buttons/{segreto}/next`, doppia `…/buttons/{segreto}/recall` (GET o POST, anonimi:
  il segreto è la credenziale). Segreto di 24 byte casuali (32 caratteri URL-safe), nel DB solo l'hash SHA-256
  (`CounterButton.TokenHash`); i link si vedono **una volta sola**, poi si può generare un **nuovo link** (il vecchio
  smette subito di funzionare) o eliminare il pulsante. Si registra l'ultima pressione.
- **Antirimbalzo**: pressioni a meno di **3 s** dalla precedente (stesso pulsante) sono ignorate; controllo e
  aggiornamento sono una sola istruzione SQL, quindi 5 richieste insieme danno 1 chiamata. Risposta JSON
  `{ result: Called|Empty|Recalled|Nothing|Ignored, number, counterName }`; segreto sconosciuto o gesto errato: 404.
  Nessun limite `auth` sui link (vale il limite globale per IP).
- **Pagina Ambulatorio** della dashboard (`/queues/room`): sede e ambulatorio scelti una volta (restano sul computer),
  paziente in corso in grande con nome, telefono e orario dell'appuntamento se l'azienda li vede, pulsanti "Chiudi e
  chiama il successivo" e "Richiama", coda in attesa, chiusura dell'ambulatorio. **Tastiera, telecomandi da
  presentazione USB e clicker Bluetooth**: → PagGiù ↓ Spazio Invio = chiudi e chiama; ← PagSu ↑ = richiama (ignorati
  mentre si scrive in un campo o con un dialogo aperto, e i tasti tenuti premuti). Si aggiorna in tempo reale con
  l'evento `QueuesChanged` dell'hub del kit (una pressione del pulsante Wi-Fi arriva sulla pagina in ~0,1 s) e ogni 20 s.
- **Pagina Pulsanti di chiamata** (`/queues/buttons`): elenco con sede, ambulatorio e ultima pressione; aggiunta, nuovo
  link, eliminazione; istruzioni per configurare il pulsante. Il link usa `apiBase` della dashboard (o l'indirizzo della
  pagina): in produzione l'API deve essere raggiungibile dal Wi-Fi della struttura con quell'indirizzo.
- **API**: staff `POST /counters/{id}/next` → `CounterCallDto { completed, called }` e `POST /counters/{id}/recall`
  (`Queues.Desk.Operate`); pulsanti `GET /buttons` (`Queues.Devices.View`), `POST /buttons` { counterId, name },
  `POST /buttons/{id}/new-link`, `DELETE /buttons/{id}` (`Queues.Devices.Manage`); anonimo `GET|POST /buttons/{segreto}/{next|recall}`.
- Migrazione `AddCounterButtons` (tabella `queues.CounterButtons`, cancellata con l'ambulatorio).
- Resta da fare: la stessa funzione nell'**app Android/iOS per lo staff** (le API ci sono).

## Prossimi passi

1. **Push** per "quasi il tuo turno" e "sei chiamato" (oggi Push usa ancora le categorie di Klubo e il campo `PlayerId`,
   che ora contiene l'id dell'account visitatore).
2. **Dashboard React**: configurazione (sedi, servizi, orari, sportelli, tipologie, agende), pannello sportello,
   appuntamenti del giorno, abbinamento TV/totem, statistiche. Oggi contiene ancora le pagine di Klubo (bookings, club,
   courts, members, messages) che chiamano API tolte: da togliere.
3. **App totem** (Flutter, stessa base dell'app TV: le API ci sono, check-in col codice compreso) e **app utenti**
   Android/iOS. `clients/players` è l'app giocatori di Klubo rinominata: chiama API tolte (members, clubs, bookings,
   documents); va rifatta come app utenti (si possono riusare login, profilo, eliminazione account).

## Convenzioni e insidie note

- Valgono tutte quelle di Klubo (`docs/KLUBO.md` nel repo di Klubo): 4 punti per registrare un modulo, validator per
  ogni command, nomi degli endpoint con verbi ammessi (aggiunti: Open, Call, Apply, Transfer, Pair, Book, CheckIn), 0 avvisi.
- Migrazioni: dalla radice `dotnet ef migrations add <Nome> --project src/Host/NopQueue.Migrations.PostgreSQL
  --startup-project src/Host/NopQueue.Api --context <X>DbContext --output-dir <X>` (strumento locale: `dotnet tool restore`).
- Un commento XML su un parametro di un record posizionale (`/// <summary>` prima del parametro) è errore CS1587: con
  `TreatWarningsAsErrors` la build fallisce e i test con `--no-build` girano sui binari vecchi. Controllare sempre
  "0 Error(s)".
- Flutter 3.50: il Material sta nel pacchetto `material_ui` (`import 'package:material_ui/material_ui.dart'`).
- DbMigrator in locale: serve `DOTNET_ENVIRONMENT=Development` (non basta `ASPNETCORE_ENVIRONMENT`), altrimenti non
  legge `Seed:DefaultAdminPassword` e il seed fallisce. Gli account del tenant `visitors` devono confermare l'email
  prima del login (in prova: `EmailConfirmed` a mano nel DB).
- Flutter web per provare il tabellone in un browser: `flutter build web --no-web-resources-cdn` (senza, CanvasKit si
  scarica da un CDN e la pagina resta bianca dove non è raggiungibile).

## Stato dei test (2026-12-15, in locale)

- .NET: build 0 errori/0 avvisi; unit test tutti verdi (Queues 53, Visitors 10, Identity 312, Architecture 51 e gli altri
  moduli del kit). **Integration.Tests** (Testcontainers) qui non partono: Docker funziona (`dockerd` va avviato a mano
  nel container), Postgres e Valkey si scaricano, ma l'immagine `minio/minio` non è scaricabile da Docker Hub e quay.io
  non è raggiungibile. Sul PC con Docker Desktop dovrebbero girare; altrimenti va cambiata l'immagine in
  `src/Tests/Integration.Tests/Infrastructure/FshWebApplicationFactory.cs`.
- Prove end-to-end sull'API locale: Visitors (profilo, collegamento, eliminazione), appuntamenti (50 controlli più la
  prova di concorrenza), QR code (31 controlli sull'API più la prova nel browser con posizione simulata: pagina dello
  staff, cartello, numero dal telefono, chiamata arrivata in meno di 1 s via hub, richiamo, telefono lontano, posizione
  negata), chiamata del medico (27 controlli: apertura automatica, chiudi e chiama, richiamo, pulsante Wi-Fi, antirimbalzo,
  5 pressioni insieme, nuovo link, eliminazione, permessi) più la prova nel browser (pagina Ambulatorio con tasti, pulsante
  creato dalla dashboard e premuto via GET, pagina aggiornata dall'hub in ~0,1 s), script in scratchpad non versionati.
- React: admin lint 0 errori, build ok, Playwright 109/109; dashboard lint 0 errori, build ok, Playwright 162/163 (5 in
  `tests/queues/qr.spec.ts`, 6 in `tests/queues/room.spec.ts`; il test "View roadmap" del kit fallisce anche senza modifiche: qui il proxy blocca
  `github.githubassets.com`).
- Flutter: board analyze pulito, 3 test; prova dal vivo nel browser (build web) con abbinamento, check-in al totem e
  chiamata dell'ambulatorio. players: 43 test verdi ma è l'app di Klubo (vedi sopra).
- Playwright dei progetti React è fissato a 1.60: in questo ambiente si usa il Chromium in `/opt/pw-browsers` con una
  config temporanea che importa quella del progetto (`launchOptions.executablePath`).

## Comandi utili

```
dotnet build src/NopQueue.slnx
dotnet test src/Tests/Queues.Tests
dotnet test src/Tests/Visitors.Tests
dotnet test src/Tests/Architecture.Tests
dotnet run --project src/Host/NopQueue.DbMigrator -- apply --seed
dotnet run --project src/Host/NopQueue.DbMigrator -- seed-demo
cd clients/board && flutter analyze && flutter test
```
