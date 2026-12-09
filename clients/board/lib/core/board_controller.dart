import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signalr_netcore/signalr_client.dart';

import 'announcer.dart';
import 'api.dart';
import 'models.dart';
import 'token_store.dart';

enum BoardPhase { starting, pairing, board }

/// The life of the TV: register → show the pairing code → once paired, show the board.
///
/// Real time comes from the device hub (`TicketCalled`, `QueueChanged`, `DeviceChanged`); a refresh
/// every [refreshEvery] covers a hub that is down. Calls are announced once per ticket and recall
/// (key `ticket:recall`), whichever of the two paths sees them first, and only if recent: after a
/// restart the TV does not read out the morning again.
class BoardController extends ChangeNotifier {
  BoardController({BoardApi? api, TokenStore? store})
      : _api = api ?? BoardApi(),
        _store = store ?? TokenStore() {
    announcer = Announcer(onShow: _show);
  }

  static const refreshEvery = Duration(seconds: 30);
  static const pairingPollEvery = Duration(seconds: 5);
  static const highlightFor = Duration(seconds: 20);
  static const announceIfNewerThan = Duration(minutes: 2);
  /// A pairing code is valid 24 h on the server: ask for a new one a bit before.
  static const registrationTtl = Duration(hours: 23);

  final BoardApi _api;
  final TokenStore _store;
  late final Announcer announcer;

  BoardPhase phase = BoardPhase.starting;
  String? pairingCode;
  BoardState? state;
  BoardCall? highlight;
  bool serverReachable = true;
  bool hubConnected = false;

  /// Server time minus TV time: the clock on screen is the server's, in the site's zone.
  Duration _clockSkew = Duration.zero;
  String? _token;
  HubConnection? _hub;
  Timer? _pairingTimer;
  Timer? _refreshTimer;
  Timer? _debounce;
  Timer? _highlightTimer;
  Timer? _hubRetry;
  int _hubAttempts = 0;
  bool _firstState = true;
  bool _disposed = false;
  final Set<String> _announced = {};

  /// Site local time now.
  DateTime get siteNow {
    final utc = DateTime.now().toUtc().add(_clockSkew);
    return utc.add(Duration(minutes: state?.utcOffsetMinutes ?? 0));
  }

  DateTime toSiteTime(DateTime utc) => utc.add(Duration(minutes: state?.utcOffsetMinutes ?? 0));

  Future<void> start() async {
    _token = await _store.readToken();
    final registeredAt = await _store.readRegisteredAt();
    if (_token == null) {
      await _register();
      return;
    }
    try {
      final status = await _api.status(_token!);
      serverReachable = true;
      if (status.paired) {
        await _enterBoard();
      } else if (registeredAt != null && DateTime.now().toUtc().difference(registeredAt) > registrationTtl) {
        await _register();
      } else {
        _enterPairing(status.pairingCode);
      }
    } on DeviceUnauthorized {
      await _register();
    } catch (e) {
      _unreachable(e);
      _retry(start);
    }
  }

  // ─── Pairing ──────────────────────────────────────────────────────────

  Future<void> _register() async {
    try {
      final reg = await _api.register();
      _token = reg.token;
      await _store.save(reg.token);
      serverReachable = true;
      _enterPairing(reg.pairingCode);
    } catch (e) {
      _unreachable(e);
      _retry(_register);
    }
  }

  void _enterPairing(String? code) {
    _leaveBoard();
    phase = BoardPhase.pairing;
    pairingCode = code;
    _notify();
    _pairingTimer?.cancel();
    _pairingTimer = Timer.periodic(pairingPollEvery, (_) => _pollPairing());
  }

  Future<void> _pollPairing() async {
    final token = _token;
    if (token == null) return;
    try {
      final status = await _api.status(token);
      if (!serverReachable) {
        serverReachable = true;
        _notify();
      }
      if (status.paired) await _enterBoard();
    } on DeviceUnauthorized {
      _pairingTimer?.cancel();
      await _register();
    } catch (e) {
      _unreachable(e);
    }
  }

  // ─── Board ────────────────────────────────────────────────────────────

  Future<void> _enterBoard() async {
    _pairingTimer?.cancel();
    _firstState = true;
    await refresh();
    if (phase != BoardPhase.board) return;
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(refreshEvery, (_) => refresh());
    await _connectHub();
  }

  void _leaveBoard() {
    _refreshTimer?.cancel();
    _hubRetry?.cancel();
    final hub = _hub;
    _hub = null;
    hubConnected = false;
    if (hub != null) unawaited(hub.stop().catchError((_) {}));
    state = null;
    highlight = null;
  }

  /// Reloads the board; announces calls this TV has not announced yet.
  Future<void> refresh() async {
    final token = _token;
    if (token == null) return;
    try {
      final next = await _api.board(token);
      serverReachable = true;
      _clockSkew = next.serverTimeUtc.difference(DateTime.now().toUtc());
      await announcer.configure(next.settings);
      state = next;
      phase = BoardPhase.board;
      _catchUp(next);
      _notify();
    } on DeviceUnauthorized {
      await _store.clear();
      _token = null;
      await _register();
    } on DeviceNotPaired {
      _enterPairing(pairingCode);
    } catch (e) {
      _unreachable(e);
      if (phase == BoardPhase.starting) _retry(refresh);
    }
  }

  void _catchUp(BoardState s) {
    final calls = [...s.recent.reversed, ...s.current];
    if (_firstState) {
      // Opening the board: what is already on screen is not read out again.
      _announced.addAll(calls.map((c) => c.key));
      _firstState = false;
      highlight ??= s.current.isEmpty ? null : (List.of(s.current)..sort((a, b) => b.calledAtUtc.compareTo(a.calledAtUtc))).first;
      return;
    }
    for (final call in calls) {
      _announceIfNew(call, s.serverTimeUtc);
    }
  }

  void _announceIfNew(BoardCall call, DateTime serverNowUtc) {
    if (_announced.contains(call.key)) return;
    _announced.add(call.key);
    if (serverNowUtc.difference(call.calledAtUtc) > announceIfNewerThan) return;
    announcer.enqueue(call);
  }

  void _show(BoardCall call) {
    highlight = call;
    _highlightTimer?.cancel();
    _highlightTimer = Timer(highlightFor, () {
      // After a while the hero shows the latest call still at a counter (or nothing).
      final current = state?.current ?? const [];
      highlight = current.isEmpty ? null : (List.of(current)..sort((a, b) => b.calledAtUtc.compareTo(a.calledAtUtc))).first;
      _notify();
    });
    _notify();
  }

  // ─── Hub ──────────────────────────────────────────────────────────────

  Future<void> _connectHub() async {
    final token = _token;
    if (token == null || phase != BoardPhase.board) return;
    final hub = HubConnectionBuilder()
        .withUrl(BoardApi.hubUrl(token), options: HttpConnectionOptions(requestTimeout: 15000))
        .build();
    hub.on('TicketCalled', (args) {
      final data = args != null && args.isNotEmpty ? args.first : null;
      if (data is Map) {
        final call = BoardCall.fromJson(Map<String, dynamic>.from(data));
        _announceIfNew(call, DateTime.now().toUtc().add(_clockSkew));
      }
      _scheduleRefresh();
    });
    hub.on('QueueChanged', (_) => _scheduleRefresh());
    hub.on('DeviceChanged', (_) => _scheduleRefresh(immediate: true));
    hub.onclose(({error}) {
      hubConnected = false;
      _notify();
      if (identical(_hub, hub)) _scheduleHubRetry();
    });
    _hub = hub;
    try {
      await hub.start();
      hubConnected = true;
      _hubAttempts = 0;
      _notify();
      // Something may have happened while we were connecting.
      _scheduleRefresh();
    } catch (e) {
      hubConnected = false;
      debugPrint('Hub connection failed: $e');
      _scheduleHubRetry();
    }
  }

  void _scheduleHubRetry() {
    if (_disposed || phase != BoardPhase.board) return;
    _hubRetry?.cancel();
    const delays = [2, 5, 10, 30, 60];
    final seconds = delays[_hubAttempts.clamp(0, delays.length - 1)];
    _hubAttempts++;
    _hubRetry = Timer(Duration(seconds: seconds), () async {
      final old = _hub;
      _hub = null;
      if (old != null) await old.stop().catchError((_) {});
      await _connectHub();
    });
  }

  void _scheduleRefresh({bool immediate = false}) {
    _debounce?.cancel();
    _debounce = Timer(immediate ? Duration.zero : const Duration(milliseconds: 400), refresh);
  }

  // ─── Menu actions ─────────────────────────────────────────────────────

  Future<void> reconnect() async {
    _hubAttempts = 0;
    final old = _hub;
    _hub = null;
    if (old != null) await old.stop().catchError((_) {});
    await refresh();
    await _connectHub();
  }

  /// Forgets the token: the screen shows a new code (the company should also revoke it).
  Future<void> unpair() async {
    _leaveBoard();
    await _store.clear();
    _token = null;
    _announced.clear();
    await _register();
  }

  void testAnnouncement() {
    final s = state;
    final counter = s != null && s.current.isNotEmpty ? s.current.first.counterName : 'Sportello 1';
    announcer.enqueue(BoardCall(
      ticketId: 'test-${DateTime.now().millisecondsSinceEpoch}',
      number: 'A001',
      counterId: '',
      counterName: counter,
      isRoom: false,
      calledAtUtc: DateTime.now().toUtc(),
      recallCount: 0,
    ));
  }

  // ─── Helpers ──────────────────────────────────────────────────────────

  void _unreachable(Object e) {
    debugPrint('Server unreachable: $e');
    if (serverReachable) {
      serverReachable = false;
      _notify();
    }
  }

  void _retry(Future<void> Function() action) {
    Timer(const Duration(seconds: 10), () {
      if (!_disposed) unawaited(action());
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pairingTimer?.cancel();
    _refreshTimer?.cancel();
    _debounce?.cancel();
    _highlightTimer?.cancel();
    _hubRetry?.cancel();
    unawaited(_hub?.stop());
    unawaited(announcer.dispose());
    super.dispose();
  }
}
