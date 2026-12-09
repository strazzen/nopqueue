/// Wire models of `/api/v1/queues/devices/*` (enums travel as strings).
library;

DateTime _utc(Object? v) => DateTime.parse(v as String).toUtc();

class DeviceRegistration {
  DeviceRegistration({required this.deviceId, required this.pairingCode, required this.token});

  factory DeviceRegistration.fromJson(Map<String, dynamic> j) => DeviceRegistration(
        deviceId: j['deviceId'] as String,
        pairingCode: j['pairingCode'] as String,
        token: j['token'] as String,
      );

  final String deviceId;
  final String pairingCode;
  final String token;
}

class DeviceStatus {
  DeviceStatus({required this.paired, this.pairingCode, this.name});

  factory DeviceStatus.fromJson(Map<String, dynamic> j) => DeviceStatus(
        paired: j['paired'] as bool,
        pairingCode: j['pairingCode'] as String?,
        name: j['name'] as String?,
      );

  final bool paired;
  final String? pairingCode;
  final String? name;
}

class BoardCall {
  BoardCall({
    required this.ticketId,
    required this.number,
    required this.counterId,
    required this.counterName,
    required this.isRoom,
    required this.calledAtUtc,
    required this.recallCount,
  });

  factory BoardCall.fromJson(Map<String, dynamic> j) => BoardCall(
        ticketId: j['ticketId'] as String,
        number: j['number'] as String,
        counterId: j['counterId'] as String,
        counterName: j['counterName'] as String,
        isRoom: j['counterKind'] == 'Room' || j['counterKind'] == 1,
        calledAtUtc: _utc(j['calledAtUtc']),
        recallCount: (j['recallCount'] as num).toInt(),
      );

  final String ticketId;
  final String number;
  final String counterId;
  final String counterName;
  final bool isRoom;
  final DateTime calledAtUtc;
  final int recallCount;

  /// A recall is a new announcement of the same ticket.
  String get key => '$ticketId:$recallCount';
}

class BoardService {
  BoardService({required this.code, required this.name, required this.waiting});

  factory BoardService.fromJson(Map<String, dynamic> j) => BoardService(
        code: j['code'] as String,
        name: j['name'] as String,
        waiting: (j['waiting'] as num).toInt(),
      );

  final String code;
  final String name;
  final int waiting;
}

class DeviceSettings {
  const DeviceSettings({
    required this.voiceEnabled,
    required this.voiceLanguage,
    required this.chimeEnabled,
    required this.voiceRepeat,
  });

  factory DeviceSettings.fromJson(Map<String, dynamic> j) => DeviceSettings(
        voiceEnabled: j['voiceEnabled'] as bool,
        voiceLanguage: j['voiceLanguage'] as String,
        chimeEnabled: j['chimeEnabled'] as bool,
        voiceRepeat: (j['voiceRepeat'] as num).toInt(),
      );

  static const fallback = DeviceSettings(voiceEnabled: true, voiceLanguage: 'it-IT', chimeEnabled: true, voiceRepeat: 1);

  final bool voiceEnabled;
  final String voiceLanguage;
  final bool chimeEnabled;
  final int voiceRepeat;
}

class BoardState {
  BoardState({
    required this.siteName,
    required this.boardName,
    required this.current,
    required this.recent,
    required this.services,
    required this.settings,
    required this.serverTimeUtc,
    required this.utcOffsetMinutes,
  });

  factory BoardState.fromJson(Map<String, dynamic> j) => BoardState(
        siteName: j['siteName'] as String,
        boardName: j['boardName'] as String,
        current: [for (final c in j['current'] as List) BoardCall.fromJson(c as Map<String, dynamic>)],
        recent: [for (final c in j['recent'] as List) BoardCall.fromJson(c as Map<String, dynamic>)],
        services: [for (final s in j['services'] as List) BoardService.fromJson(s as Map<String, dynamic>)],
        settings: DeviceSettings.fromJson(j['settings'] as Map<String, dynamic>),
        serverTimeUtc: _utc(j['serverTimeUtc']),
        utcOffsetMinutes: (j['utcOffsetMinutes'] as num?)?.toInt() ?? 0,
      );

  final String siteName;
  final String boardName;
  final List<BoardCall> current;
  final List<BoardCall> recent;
  final List<BoardService> services;
  final DeviceSettings settings;
  final DateTime serverTimeUtc;
  final int utcOffsetMinutes;
}
