// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get appTitle => 'NopQueue';

  @override
  String get tagline => 'Club like a social';

  @override
  String get loading => 'Caricamento…';

  @override
  String get retry => 'Riprova';

  @override
  String get save => 'Salva';

  @override
  String get saved => 'Salvato';

  @override
  String get cancel => 'Annulla';

  @override
  String get close => 'Chiudi';

  @override
  String get required => 'Obbligatorio';

  @override
  String get genericError => 'Qualcosa è andato storto. Riprova.';

  @override
  String get networkError =>
      'Impossibile raggiungere NopQueue. Controlla la connessione.';

  @override
  String get signInTitle => 'Bentornato';

  @override
  String get signIn => 'Accedi';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get invalidEmail => 'Inserisci un\'email valida';

  @override
  String get forgotPassword => 'Password dimenticata?';

  @override
  String get noAccount => 'Nuovo su NopQueue?';

  @override
  String get createAccount => 'Crea un account';

  @override
  String get registerTitle => 'Crea il tuo account';

  @override
  String get firstName => 'Nome';

  @override
  String get lastName => 'Cognome';

  @override
  String get phone => 'Telefono';

  @override
  String get confirmPassword => 'Conferma password';

  @override
  String get passwordRules =>
      'Almeno 10 caratteri, con una maiuscola, una minuscola e una cifra.';

  @override
  String get passwordTooWeak => 'La password non rispetta le regole';

  @override
  String get passwordsDontMatch => 'Le password non coincidono';

  @override
  String get registerDoneTitle => 'Controlla la posta';

  @override
  String registerDoneBody(String email) {
    return 'Abbiamo inviato un\'email a $email. Conferma l\'indirizzo, poi accedi.';
  }

  @override
  String get backToSignIn => 'Torna all\'accesso';

  @override
  String get haveAccount => 'Hai già un account?';

  @override
  String get forgotTitle => 'Reimposta la password';

  @override
  String get forgotBody =>
      'Inserisci l\'email del tuo account: ti invieremo un link per scegliere una nuova password.';

  @override
  String get sendResetLink => 'Invia link';

  @override
  String get resetSent =>
      'Se esiste un account con questa email, il link è in arrivo.';

  @override
  String get haveResetLink => 'Ho il link';

  @override
  String get resetTitle => 'Scegli una nuova password';

  @override
  String get resetBody =>
      'Incolla il link ricevuto per email, poi scegli la nuova password.';

  @override
  String get resetLink => 'Link dell\'email';

  @override
  String get resetLinkInvalid =>
      'Non sembra un link di reimpostazione di NopQueue';

  @override
  String get newPassword => 'Nuova password';

  @override
  String get setPassword => 'Imposta password';

  @override
  String get passwordChanged => 'Password cambiata. Accedi con la nuova.';

  @override
  String get signOut => 'Esci';

  @override
  String get signOutConfirm => 'Vuoi uscire da NopQueue?';

  @override
  String get tabClubs => 'Club';

  @override
  String get tabFind => 'Cerca';

  @override
  String get tabProfile => 'Profilo';

  @override
  String get profileTitle => 'Il mio profilo';

  @override
  String get completeProfileTitle => 'Completa il profilo';

  @override
  String get completeProfileBody =>
      'I club vedono nome, nickname e telefono. Il livello ti aiuta a trovare le partite giuste.';

  @override
  String get nickname => 'Nickname';

  @override
  String get contactEmail => 'Altra email per i club (facoltativa)';

  @override
  String get contactEmailHint =>
      'Solo se vuoi che i club ti scrivano a un indirizzo diverso da quello con cui accedi. Condivisa solo con i club che autorizzi.';

  @override
  String get declaredLevel => 'Il mio livello';

  @override
  String get levelNotSet => 'Non indicato';

  @override
  String get levelBeginner => 'Principiante';

  @override
  String get levelIntermediate => 'Intermedio';

  @override
  String get levelAdvanced => 'Avanzato';

  @override
  String get levelCompetitive => 'Agonista';

  @override
  String get levelPro => 'Pro';

  @override
  String get editProfile => 'Modifica profilo';

  @override
  String peerLevel(String level, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pareri',
      one: '1 parere',
    );
    return 'Parere degli altri giocatori: $level ($_temp0)';
  }

  @override
  String get noPeerOpinions => 'Ancora nessun parere dagli altri giocatori';

  @override
  String get federationCards => 'Tessere federali';

  @override
  String get federationCardsHint =>
      'Facoltative. Condivise solo con i club che autorizzi.';

  @override
  String get noCards => 'Nessuna tessera';

  @override
  String get addCard => 'Aggiungi tessera';

  @override
  String get federation => 'Federazione';

  @override
  String get cardNumber => 'Numero';

  @override
  String get validUntil => 'Valida fino al';

  @override
  String get removeCard => 'Rimuovi tessera';

  @override
  String get language => 'Lingua';

  @override
  String get languageItalian => 'Italiano';

  @override
  String get languageEnglish => 'English';

  @override
  String get account => 'Account';

  @override
  String get myClubsTitle => 'I miei club';

  @override
  String get noClubsTitle => 'Ancora nessun club';

  @override
  String get noClubsBody =>
      'Trova il tuo club e collegati: scegli tu cosa può vedere.';

  @override
  String get findClubs => 'Trova un club';

  @override
  String get searchClubs => 'Cerca club';

  @override
  String get noClubsFound => 'Nessun club trovato';

  @override
  String get linked => 'Collegato';

  @override
  String get join => 'Collegati';

  @override
  String joinTitle(String club) {
    return 'Collegati a $club';
  }

  @override
  String get alwaysShared => 'Il club vede sempre nome, nickname e telefono.';

  @override
  String get shareEmail => 'Condividi la mia email';

  @override
  String get shareCards => 'Condividi le mie tessere federali';

  @override
  String joined(String club) {
    return 'Sei collegato a $club';
  }

  @override
  String get leave => 'Scollegati dal club';

  @override
  String leaveTitle(String club) {
    return 'Scollegarti da $club?';
  }

  @override
  String get leaveBody =>
      'Il club non ti vedrà più. Potrai ricollegarti in seguito.';

  @override
  String left(String club) {
    return 'Non sei più collegato a $club';
  }

  @override
  String get rejoin => 'Ricollegati';

  @override
  String get revoked => 'Scollegato';

  @override
  String get clubLevel => 'Livello del club';

  @override
  String get membership => 'Tesseramento';

  @override
  String get member => 'Socio';

  @override
  String get notMember => 'Non socio';

  @override
  String memberUntil(String type, String date) {
    return '$type fino al $date';
  }

  @override
  String membershipExpired(String date) {
    return 'Scaduto il $date';
  }

  @override
  String linkedSince(String date) {
    return 'Collegato dal $date';
  }

  @override
  String get whatClubSees => 'Cosa vede il club';

  @override
  String get consentsSaved => 'Preferenze salvate';

  @override
  String get invitationsTitle => 'Inviti';

  @override
  String invitationFrom(String club) {
    return '$club ti invita a collegarti';
  }

  @override
  String get accept => 'Accetta';

  @override
  String get decline => 'Rifiuta';

  @override
  String get declined => 'Invito rifiutato';

  @override
  String get tabPlay => 'Gioca';

  @override
  String get playTitle => 'Gioca';

  @override
  String get bookCourt => 'Prenota un campo';

  @override
  String get myMatches => 'Le mie partite';

  @override
  String get noUpcoming => 'Nessuna partita in programma.';

  @override
  String get openMatches => 'Partite aperte nei tuoi club';

  @override
  String get noOpenMatches => 'Nessuna partita aperta al momento.';

  @override
  String get privateBooking => 'Privata';

  @override
  String get openMatch => 'Partita aperta';

  @override
  String get organizer => 'Organizzatore';

  @override
  String levelRange(String min, String max) {
    return 'Livello $min–$max';
  }

  @override
  String get levelFits => 'Adatta a te';

  @override
  String get levelDoesntFit => 'Non adatta a te';

  @override
  String get chooseClub => 'Club';

  @override
  String get noLinkedClubs => 'Collegati a un club per prenotare';

  @override
  String get closed => 'Chiuso';

  @override
  String get free => 'Libero';

  @override
  String get taken => 'Occupato';

  @override
  String get yours => 'La tua';

  @override
  String openShort(int occupied) {
    return 'Aperta $occupied/4';
  }

  @override
  String get noCourtsDay => 'Nessun campo prenotabile in questo giorno';

  @override
  String bookSlotTitle(String court) {
    return 'Prenota $court';
  }

  @override
  String get privateHint =>
      'Il campo è tuo: aggiungi i compagni anche dopo, oppure lascia posti liberi (a tuo carico).';

  @override
  String get openMatchHint =>
      'Gli altri giocatori del club possono unirsi ai posti liberi. Se non si completa in tempo, il club la annulla.';

  @override
  String get levelRangeOptional => 'Fascia di livello (facoltativa)';

  @override
  String get minLevel => 'Minimo';

  @override
  String get maxLevel => 'Massimo';

  @override
  String get anyLevel => 'Qualsiasi';

  @override
  String get levelRangeInvalid =>
      'Indica entrambi gli estremi, con il minimo non superiore al massimo.';

  @override
  String get book => 'Prenota';

  @override
  String get booked => 'Prenotazione confermata';

  @override
  String get priceAfterBooking => 'La tua quota compare nella prenotazione.';

  @override
  String get bookingTitle => 'Partita';

  @override
  String get bookingGone => 'Questa prenotazione non è più disponibile';

  @override
  String get seatEmpty => 'Posto libero';

  @override
  String get guest => 'Ospite';

  @override
  String get you => 'tu';

  @override
  String get myShare => 'La tua quota';

  @override
  String get courtTotal => 'Totale campo';

  @override
  String get emptyCharged =>
      'I posti liberi sono a carico dell\'organizzatore.';

  @override
  String get addPlayer => 'Aggiungi';

  @override
  String get addPlayerTitle => 'Aggiungi un giocatore';

  @override
  String get clubMate => 'Compagno del club';

  @override
  String get guestNoAccount => 'Ospite';

  @override
  String get guestName => 'Nome (facoltativo)';

  @override
  String get noMates => 'Nessun altro giocatore collegato a questo club.';

  @override
  String get seatAdded => 'Giocatore aggiunto';

  @override
  String get joinMatch => 'Unisciti';

  @override
  String get joinedMatch => 'Ti sei unito alla partita';

  @override
  String levelRequired(String min, String max) {
    return 'Per unirti il tuo livello deve essere tra $min e $max.';
  }

  @override
  String get leaveMatch => 'Lascia la partita';

  @override
  String get leaveMatchConfirm =>
      'Il tuo posto torna disponibile per gli altri giocatori.';

  @override
  String get leftMatch => 'Hai lasciato la partita';

  @override
  String get cancelBooking => 'Annulla prenotazione';

  @override
  String get cancelBookingConfirm => 'Il campo torna libero per tutti.';

  @override
  String get bookingCancelled => 'Prenotazione annullata';

  @override
  String get tooLateConflict =>
      'Ormai è tardi per farlo dall\'app: contatta il club.';

  @override
  String get joinConflict =>
      'Non puoi unirti a questa partita: potrebbe essere al completo, o non rispetti livello o categoria.';

  @override
  String get bookConflict =>
      'Questo slot non è prenotabile: potrebbe essere appena stato occupato, o oltre i giorni di anticipo consentiti dal club.';

  @override
  String get seatConflict =>
      'Questo posto non si può cambiare: potrebbe essere occupato, il giocatore è già nella partita o non rispetta la categoria.';

  @override
  String get keepBooking => 'Non annullare';

  @override
  String get stayInMatch => 'Resta';

  @override
  String get clubPlayers => 'Giocatori del club';

  @override
  String get clubPlayersHint => 'Vedi i loro livelli e dai il tuo parere';

  @override
  String clubPlayersTitle(String club) {
    return 'Giocatori · $club';
  }

  @override
  String get noClubPlayers => 'Ancora nessun altro giocatore';

  @override
  String get noClubPlayersBody =>
      'Quando altri giocatori si collegheranno al club li troverai qui.';

  @override
  String get noOpinionsShort => 'Ancora nessun parere';

  @override
  String opinionsShort(String level, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pareri',
      one: '1 parere',
    );
    return 'Pareri: $level ($_temp0)';
  }

  @override
  String get giveOpinion => 'Dai un parere';

  @override
  String myOpinion(String level) {
    return 'Tu: $level';
  }

  @override
  String opinionOf(String name) {
    return 'Il tuo parere su $name';
  }

  @override
  String get opinionSigned => 'Il giocatore vedrà che il parere è tuo.';

  @override
  String get opinionLevel => 'Livello';

  @override
  String get opinionComment => 'Commento (facoltativo)';

  @override
  String get opinionCommentHint => 'Es. forte a rete, costante da fondo campo';

  @override
  String get opinionSaved => 'Parere salvato';

  @override
  String get opinionRemoved => 'Parere ritirato';

  @override
  String get removeOpinion => 'Ritira il mio parere';

  @override
  String get receivedOpinions => 'Pareri ricevuti';

  @override
  String get seeWhoRated => 'Vedi chi li ha dati';

  @override
  String get noReceivedOpinionsBody =>
      'I giocatori dei tuoi club possono dare un parere sul tuo livello.';

  @override
  String get mateDeclaredLevel => 'Livello dichiarato';

  @override
  String get searchPlayersHint => 'Nome, cognome o livello (es. 3.5)';

  @override
  String get clearSearch => 'Cancella ricerca';

  @override
  String get noPlayersMatch => 'Nessun giocatore corrisponde alla ricerca.';

  @override
  String get clubInfo => 'Scheda del club';

  @override
  String get clubInfoHint => 'Foto, dove si trova e i suoi numeri';

  @override
  String get openInMaps => 'Apri in Google Maps';

  @override
  String get callClub => 'Chiama';

  @override
  String get website => 'Sito web';

  @override
  String get gallery => 'Galleria';

  @override
  String get clubNumbers => 'Il club in numeri';

  @override
  String get last30Days => 'ultimi 30 giorni';

  @override
  String get statPlayers => 'Giocatori';

  @override
  String get statMembers => 'Soci';

  @override
  String get statMatches => 'Partite';

  @override
  String get statOccupancy => 'Occupazione campi';

  @override
  String get statAveragePlayers => 'Giocatori per partita';

  @override
  String get statDistinctPlayers => 'Giocatori diversi';

  @override
  String get noClubInfo => 'Il club non ha ancora compilato la sua scheda.';

  @override
  String get watchVideo => 'Guarda il video';

  @override
  String get linkToClub => 'Collegati al club';

  @override
  String get changePhoto => 'Cambia foto';

  @override
  String get photoFromGallery => 'Scegli dalla galleria';

  @override
  String get photoFromCamera => 'Scatta una foto';

  @override
  String get removePhoto => 'Rimuovi foto';

  @override
  String get photoSaved => 'Foto aggiornata';

  @override
  String get photoRemoved => 'Foto rimossa';

  @override
  String get photoHint => 'La vedono i tuoi club e i compagni di club.';

  @override
  String get tabMessages => 'Messaggi';

  @override
  String get conversations => 'Conversazioni';

  @override
  String get announcements => 'Annunci';

  @override
  String get noConversations => 'Ancora nessuna conversazione';

  @override
  String get noConversationsBody =>
      'Scrivi a un compagno dai giocatori del club, al tuo club, oppure nella chat di una partita.';

  @override
  String get noMessagesYet => 'Ancora nessun messaggio';

  @override
  String get noAnnouncements => 'Nessun annuncio';

  @override
  String get noAnnouncementsBody =>
      'Qui compariranno gli annunci dei tuoi club.';

  @override
  String get newBadge => 'Nuovo';

  @override
  String get membersOnly => 'solo soci';

  @override
  String get writeMessage => 'Scrivi un messaggio…';

  @override
  String get send => 'Invia';

  @override
  String get chatClosed =>
      'Qui non puoi più scrivere: lo storico resta leggibile.';

  @override
  String get writeTo => 'Scrivi un messaggio';

  @override
  String get writeToClub => 'Scrivi al club';

  @override
  String get writeToClubHint => 'Ti risponde lo staff del club';

  @override
  String get matchChat => 'Chat della partita';

  @override
  String get slotPast => 'Passato';

  @override
  String get notifications => 'Notifiche';

  @override
  String get notificationsHint => 'Di cosa avvisarti su questo telefono';

  @override
  String get notifyMessages => 'Messaggi';

  @override
  String get notifyAnnouncements => 'Annunci dei club';

  @override
  String get notifyMatches => 'Le mie partite';

  @override
  String get notifyMatchesHint =>
      'Chi entra o esce, partite complete o annullate';

  @override
  String get notifyReminders => 'Promemoria partita';

  @override
  String get notifyRemindersHint => '2 ore prima dell\'inizio';

  @override
  String get resultTitle => 'Risultato';

  @override
  String get resultEnterPrompt =>
      'Com\'è finita? Inserisci il risultato: lo confermano gli avversari.';

  @override
  String get enterResult => 'Inserisci risultato';

  @override
  String get correctResult => 'Correggi risultato';

  @override
  String get confirmResult => 'Confermo';

  @override
  String get disputeResult => 'Contesto';

  @override
  String get resultReviewHint =>
      'È il punteggio giusto? Confermalo, o contestalo se è sbagliato. Senza risposta diventa valido alla scadenza.';

  @override
  String get resultReviewStaffHint =>
      'Il club ha inserito questo punteggio: contestalo se è sbagliato, altrimenti diventa valido alla scadenza.';

  @override
  String get resultPending => 'Da confermare';

  @override
  String get resultDisputed => 'Contestato';

  @override
  String get resultConfirmed => 'Confermato';

  @override
  String resultEnteredBy(String name) {
    return 'Inserito da $name';
  }

  @override
  String get resultEnteredByClub => 'Inserito dal club';

  @override
  String resultDisputedBy(String name) {
    return 'Contestato da $name';
  }

  @override
  String get yourPartner => 'Il tuo compagno';

  @override
  String resultOpponents(String names) {
    return 'Avversari: $names';
  }

  @override
  String get resultUs => 'Noi';

  @override
  String get resultThem => 'Loro';

  @override
  String resultSet(int n) {
    return 'Set $n';
  }

  @override
  String get addSet => 'Aggiungi set';

  @override
  String get removeSet => 'Togli set';

  @override
  String get resultInvalid =>
      'Ogni set vuole due punteggi diversi e la partita un vincitore.';

  @override
  String get saveResult => 'Salva risultato';

  @override
  String get resultSaveHint =>
      'Gli avversari ricevono un avviso per confermarlo.';

  @override
  String get resultSaved => 'Risultato salvato';

  @override
  String get resultConfirmedToast => 'Risultato confermato';

  @override
  String get resultDisputedToast =>
      'Risultato contestato: si può correggere, o decide il club';

  @override
  String get resultConflict =>
      'Il risultato è cambiato nel frattempo: ricontrollalo.';

  @override
  String get disputeTitle => 'Contesta il risultato';

  @override
  String get disputeHint =>
      'Poi tu o un altro giocatore potete inserire il punteggio giusto, oppure decide il club.';

  @override
  String get disputeNote => 'Cosa non va? (facoltativo)';

  @override
  String get resultsToDo => 'Risultati da inserire o confermare';

  @override
  String get resultToEnter => 'Inserisci il risultato';

  @override
  String get resultToReview => 'Risultato da confermare';

  @override
  String get matchWasCancelled => 'Questa partita è stata annullata.';

  @override
  String get playedMatchesTitle => 'Partite giocate';

  @override
  String get noResultsYet => 'Ancora nessuna partita con risultato';

  @override
  String matchStats(int played, int won, int lost) {
    return '$played giocate · $won vinte · $lost perse';
  }

  @override
  String winRate(int percent) {
    return '$percent% vinte';
  }

  @override
  String get noPlayedMatches => 'Ancora nessuna partita giocata.';

  @override
  String matchWon(String score) {
    return 'Vinta $score';
  }

  @override
  String matchLost(String score) {
    return 'Persa $score';
  }

  @override
  String get noResult => 'Senza risultato';

  @override
  String levelStepBase(String band) {
    return '$band base';
  }

  @override
  String levelStepFull(String band) {
    return '$band pieno';
  }

  @override
  String levelStepHigh(String band) {
    return '$band avanzato';
  }

  @override
  String distanceFromYou(String distance) {
    return 'a $distance da te';
  }

  @override
  String get locationDenied =>
      'Consenti la posizione per vedere quanto distano i club.';

  @override
  String get locationOff =>
      'Attiva la localizzazione per vedere quanto distano i club.';

  @override
  String get locationAllow => 'Consenti';

  @override
  String get locationSettings => 'Impostazioni';

  @override
  String get locationUnavailable =>
      'Al momento non riesco a trovare la tua posizione.';

  @override
  String get gender => 'Sesso';

  @override
  String get male => 'Uomo';

  @override
  String get female => 'Donna';

  @override
  String get genderHint => 'Serve per le partite maschili, femminili e miste.';

  @override
  String get genderRequired => 'Indica il sesso';

  @override
  String get genderMissingBody =>
      'Ora le partite possono essere maschili, femminili o miste: indica il tuo sesso per continuare.';

  @override
  String get whoPlays => 'Chi gioca';

  @override
  String get whoPlaysHint =>
      'Maschile, femminile o mista (due uomini e due donne): vale per tutti i posti.';

  @override
  String get categoryAny => 'Libera';

  @override
  String get categoryMen => 'Maschile';

  @override
  String get categoryWomen => 'Femminile';

  @override
  String get categoryMixed => 'Mista';

  @override
  String get categoryRuleMen => 'Partita maschile: possono unirsi solo uomini.';

  @override
  String get categoryRuleWomen =>
      'Partita femminile: possono unirsi solo donne.';

  @override
  String get categoryRuleMixed =>
      'Partita mista: due uomini e due donne, e i posti per te sono già occupati.';

  @override
  String get categoryChanged => 'Categoria aggiornata';

  @override
  String get categoryConflict =>
      'I giocatori già in campo non rispettano questa scelta.';

  @override
  String get guestGenderNeeded => 'indica il sesso dell\'ospite';

  @override
  String get playingSide => 'Lato di gioco';

  @override
  String get sideRight => 'Destra';

  @override
  String get sideLeft => 'Sinistra';

  @override
  String get sideBoth => 'Entrambi';

  @override
  String get sideUnspecified => 'Non specificato';

  @override
  String get wantedSide => 'Si cerca';

  @override
  String get wantedSideHint =>
      'Il lato del campo che manca: si vede nelle partite aperte, ma può unirsi chiunque.';

  @override
  String get anySide => 'Qualsiasi lato';

  @override
  String get wantedSideChanged => 'Aggiornato';

  @override
  String lookingForSide(String side) {
    return 'Si cerca: $side';
  }

  @override
  String sideHint(String side) {
    return 'Si cerca un giocatore di $side: puoi unirti lo stesso.';
  }

  @override
  String get privacyPolicy => 'Informativa privacy';

  @override
  String get registerPrivacyNotice =>
      'Registrandoti confermi di aver letto l\'informativa privacy';

  @override
  String get deleteAccount => 'Elimina account';

  @override
  String get deleteAccountConfirm => 'Eliminare definitivamente l\'account?';

  @override
  String get deleteAccountConfirmBody =>
      'L\'operazione è immediata e non si può annullare.';

  @override
  String get deleteAccountGoneTitle => 'Cosa viene cancellato';

  @override
  String get deleteAccountGone =>
      'Account, profilo, foto, tessere, collegamenti ai club, pareri dati e ricevuti, inviti, dispositivi e preferenze. Esci anche dalle partite future a cui partecipi.';

  @override
  String get deleteAccountStaysTitle => 'Cosa resta, senza il tuo nome';

  @override
  String get deleteAccountStays =>
      'Partite giocate, risultati, incassi dei club e i messaggi che hai scritto: restano per i club e gli altri giocatori, ma al posto del tuo nome compare \"Giocatore eliminato\".';

  @override
  String get deleteAccountBlocked => 'Prima devi risolvere queste partite:';

  @override
  String get deleteAccountBlockOrganizer =>
      'La organizzi tu: annullala o contatta il club.';

  @override
  String get deleteAccountBlockTooLate =>
      'È troppo vicina per uscirne da solo: contatta il club.';

  @override
  String get deleteAccountWrongPassword => 'Password non corretta';

  @override
  String clubCourts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count campi',
      one: '1 campo',
    );
    return '$_temp0';
  }

  @override
  String clubCoveredCourts(int count) {
    return '$count al coperto';
  }

  @override
  String get findClubsWelcomeTitle => 'Ti diamo il benvenuto su NopQueue!';

  @override
  String get findClubsWelcomeBody =>
      'Per prenotare i campi e unirti alle partite collegati al tuo club: cercalo nell\'elenco e tocca Collegati.';

  @override
  String get myDocuments => 'I miei documenti';

  @override
  String get myDocumentsHint => 'Certificato medico, documento d\'identità…';

  @override
  String documentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documenti',
      one: '1 documento',
    );
    return '$_temp0';
  }

  @override
  String documentsMissingFor(String clubs) {
    return 'Mancano per $clubs';
  }

  @override
  String documentsMissingTitle(String club) {
    return '$club: manca un documento';
  }

  @override
  String get documentsMissingBody =>
      'Finché non lo carichi non puoi prenotare né unirti alle partite di questo club. Tocca per rimediare.';

  @override
  String get documentsRequiredError =>
      'Manca un documento richiesto dal club, è stato rifiutato o scade prima della partita. Controlla in Profilo → I miei documenti.';

  @override
  String get documentsRequiredPlayerError =>
      'A questo giocatore manca un documento richiesto dal club per quel giorno.';

  @override
  String get uploadDocument => 'Carica un documento';

  @override
  String get clubRequirements => 'Cosa chiedono i tuoi club';

  @override
  String get yourDocuments => 'I tuoi documenti';

  @override
  String get noDocuments => 'Nessun documento caricato.';

  @override
  String get documentsPrivacyNote =>
      'I tuoi documenti sono privati: un club vede solo i tipi che chiede, e solo finché sei collegato. I certificati medici sono dati sulla salute.';

  @override
  String get clubBlockedByDocuments =>
      'Qui non puoi prenotare: manca un documento obbligatorio';

  @override
  String get clubDocumentsOk => 'Sei in regola';

  @override
  String get docLevelRequired => 'Obbligatorio';

  @override
  String get docLevelOptional => 'Facoltativo';

  @override
  String rejectedBecause(String reason) {
    return 'Motivo: $reason';
  }

  @override
  String get stateApproved => 'Approvato';

  @override
  String get statePending => 'In verifica';

  @override
  String get stateMissing => 'Mancante';

  @override
  String get stateExpired => 'Scaduto';

  @override
  String get stateRejected => 'Rifiutato';

  @override
  String get docMedical => 'Certificato medico non agonistico';

  @override
  String get docCompetitiveMedical => 'Certificato medico agonistico';

  @override
  String get docIdentity => 'Documento d\'identità';

  @override
  String get docOther => 'Altro documento';

  @override
  String get noExpiry => 'Senza scadenza';

  @override
  String expiresOn(String date) {
    return 'Scade il $date';
  }

  @override
  String expiredOn(String date) {
    return 'Scaduto il $date';
  }

  @override
  String get viewDocument => 'Visualizza';

  @override
  String get replaceDocument => 'Carica quello nuovo';

  @override
  String get changeExpiry => 'Cambia la scadenza';

  @override
  String get deleteDocument => 'Elimina documento';

  @override
  String get deleteDocumentConfirm =>
      'Il documento e il suo file vengono eliminati. I club che lo richiedono non ti faranno più prenotare.';

  @override
  String get delete => 'Elimina';

  @override
  String get documentSaved => 'Documento salvato';

  @override
  String get documentType => 'Tipo';

  @override
  String get documentDescription => 'Che documento è';

  @override
  String get chooseExpiry => 'Scegli la data di scadenza';

  @override
  String get chooseExpiryOptional => 'Data di scadenza (facoltativa)';

  @override
  String get documentFile => 'File (PDF o foto, fino a 10 MB)';

  @override
  String get pickPdf => 'PDF';

  @override
  String get fileTooLarge => 'Il file supera i 10 MB.';

  @override
  String get healthDataConsent =>
      'Acconsento al trattamento di questo certificato (dato sulla salute) da parte di NopQueue e alla sua visione da parte dei club che lo richiedono, per verificare che io possa giocare.';

  @override
  String get notifyDocuments => 'Documenti';

  @override
  String get notifyDocumentsHint =>
      'Un documento sta per scadere, un club l\'ha verificato';

  @override
  String get announcement => 'Annuncio';

  @override
  String get announcementEdited => 'modificato';

  @override
  String get announcementGone => 'Annuncio non disponibile';

  @override
  String get announcementGoneBody => 'Il club potrebbe averlo eliminato.';

  @override
  String get readMore => 'Leggi';

  @override
  String get linkOpenFailed => 'Impossibile aprire il link.';
}
