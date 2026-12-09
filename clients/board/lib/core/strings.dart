/// Board texts: Italian and English, chosen by the board's voice language (set by the company).
class BoardStrings {
  const BoardStrings._(this.it);

  factory BoardStrings.of(String language) => BoardStrings._(!language.toLowerCase().startsWith('en'));

  final bool it;

  String get nowCalling => it ? 'Ora chiamato' : 'Now calling';
  String get atCounters => it ? 'Agli sportelli' : 'At the counters';
  String get atRooms => it ? 'Negli ambulatori' : 'In the rooms';
  String get atCountersAndRooms => it ? 'Sportelli e ambulatori' : 'Counters and rooms';

  /// Panel title from what is being called: desks, rooms or both.
  String calledAt(Iterable<bool> isRoom) {
    final kinds = isRoom.toSet();
    if (kinds.length > 1) return atCountersAndRooms;
    return kinds.contains(true) ? atRooms : atCounters;
  }
  String get lastCalls => it ? 'Ultime chiamate' : 'Last calls';
  String get waiting => it ? 'In attesa' : 'Waiting';
  String get nobodyCalled => it ? 'Nessuna chiamata in corso' : 'No calls yet';
  String get offline => it ? 'Connessione al server persa: riprovo…' : 'Connection lost: retrying…';
  String get appHint => it ? 'Prendi il numero anche dall\'app NopQueue' : 'Get your ticket with the NopQueue app too';
  String get recall => it ? 'Richiamo' : 'Recall';

  // Pairing
  String get pairTitle => it ? 'Abbina questo schermo' : 'Pair this screen';
  String get pairStep1 => it ? 'Apri la dashboard NopQueue → Tabelloni e totem' : 'Open the NopQueue dashboard → Boards and kiosks';
  String get pairStep2 => it ? 'Scegli "Abbina dispositivo" e inserisci questo codice' : 'Choose "Pair device" and type this code';
  String get pairWaiting => it ? 'In attesa di abbinamento…' : 'Waiting to be paired…';
  String get serverUnreachable => it ? 'Server non raggiungibile: riprovo…' : 'Server unreachable: retrying…';

  // Menu (OK on the remote)
  String get menuTitle => it ? 'Tabellone' : 'Board';
  String get testVoice => it ? 'Prova voce e gong' : 'Test voice and chime';
  String get reconnect => it ? 'Riconnetti' : 'Reconnect';
  String get unpair => it ? 'Disabbina questo schermo' : 'Unpair this screen';
  String get close => it ? 'Chiudi' : 'Close';
  String voiceState(bool available) => it
      ? (available ? 'Voce: disponibile' : 'Voce: non disponibile su questo TV (solo gong e schermo)')
      : (available ? 'Voice: available' : 'Voice: not available on this TV (chime and screen only)');

  /// What the TV says: "Numero A 12, Sportello 3". The number is read as a number, not digit by digit.
  String announcement(String number, String counterName) {
    final match = RegExp(r'^([A-Za-z]*)0*(\d+)$').firstMatch(number);
    final spoken = match == null ? number : '${match.group(1)} ${match.group(2)}'.trim();
    return it ? 'Numero $spoken, $counterName' : 'Number $spoken, please go to $counterName';
  }
}
