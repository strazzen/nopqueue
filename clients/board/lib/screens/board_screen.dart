import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/board_controller.dart';
import '../core/models.dart';
import '../core/strings.dart';
import '../core/theme.dart';

/// The waiting-room board. Left: the call being announced (big) and who is at each counter now.
/// Right: the last calls and how many wait per service. Sizes follow the screen height (u = 1%).
class BoardScreen extends StatefulWidget {
  const BoardScreen({super.key, required this.controller});

  final BoardController controller;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final state = c.state;
    if (state == null) return const ColoredBox(color: BoardColors.background);
    final s = BoardStrings.of(state.settings.voiceLanguage);
    final offline = !c.serverReachable || !c.hubConnected;

    return LayoutBuilder(builder: (context, box) {
      final u = box.maxHeight / 100;
      return Container(
        color: BoardColors.background,
        padding: EdgeInsets.fromLTRB(u * 3, u * 2.5, u * 3, u * 2),
        child: Column(children: [
          _header(u, state, c.siteNow),
          SizedBox(height: u * 2),
          if (offline) _offlineBanner(u, s),
          Expanded(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                flex: 62,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(flex: 55, child: _Hero(u: u, call: c.highlight, strings: s)),
                  SizedBox(height: u * 2),
                  Expanded(flex: 45, child: _counters(u, state, s, c.highlight)),
                ]),
              ),
              SizedBox(width: u * 2.5),
              Expanded(
                flex: 38,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(flex: 62, child: _recent(u, state, s, c)),
                  SizedBox(height: u * 2),
                  Expanded(flex: 38, child: _waiting(u, state, s)),
                ]),
              ),
            ]),
          ),
          SizedBox(height: u * 1.2),
          Row(children: [
            Icon(Icons.smartphone, color: BoardColors.muted, size: u * 2.6),
            SizedBox(width: u),
            Text(s.appHint, style: TextStyle(color: BoardColors.muted, fontSize: u * 2.2)),
            const Spacer(),
            Container(
              width: u * 1.2,
              height: u * 1.2,
              decoration: BoxDecoration(shape: BoxShape.circle, color: offline ? BoardColors.danger : BoardColors.accent),
            ),
          ]),
        ]),
      );
    });
  }

  Widget _header(double u, BoardState state, DateTime now) {
    String two(int v) => v.toString().padLeft(2, '0');
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Container(
        width: u * 7,
        height: u * 7,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: BoardColors.accent, borderRadius: BorderRadius.circular(u * 1.4)),
        child: Text('N', style: TextStyle(color: Colors.white, fontSize: u * 4.6, fontWeight: FontWeight.w800)),
      ),
      SizedBox(width: u * 2),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(state.siteName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: BoardColors.text, fontSize: u * 4.6, fontWeight: FontWeight.w700)),
          if (state.boardName.isNotEmpty)
            Text(state.boardName, style: TextStyle(color: BoardColors.muted, fontSize: u * 2.4)),
        ]),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('${two(now.hour)}:${two(now.minute)}',
            style: TextStyle(
                color: BoardColors.text,
                fontSize: u * 6,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()])),
        Text('${two(now.day)}/${two(now.month)}/${now.year}', style: TextStyle(color: BoardColors.muted, fontSize: u * 2.4)),
      ]),
    ]);
  }

  Widget _offlineBanner(double u, BoardStrings s) => Container(
        margin: EdgeInsets.only(bottom: u * 1.5),
        padding: EdgeInsets.symmetric(horizontal: u * 2, vertical: u),
        decoration: BoxDecoration(color: BoardColors.danger.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(u)),
        child: Row(children: [
          Icon(Icons.wifi_off, color: BoardColors.danger, size: u * 3),
          SizedBox(width: u * 1.5),
          Text(s.offline, style: TextStyle(color: BoardColors.text, fontSize: u * 2.6)),
        ]),
      );

  Widget _panel(double u, String title, Widget child) => Container(
        padding: EdgeInsets.all(u * 2),
        decoration: BoxDecoration(
          color: BoardColors.panel,
          borderRadius: BorderRadius.circular(u * 2),
          border: Border.all(color: BoardColors.panelLine),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title.toUpperCase(),
              style: TextStyle(color: BoardColors.muted, fontSize: u * 2.3, fontWeight: FontWeight.w600, letterSpacing: u * 0.2)),
          SizedBox(height: u * 1.2),
          Expanded(child: child),
        ]),
      );

  Widget _counters(double u, BoardState state, BoardStrings s, BoardCall? highlight) {
    final calls = state.current;
    return _panel(
      u,
      s.calledAt(calls.map((c) => c.isRoom)),
      calls.isEmpty
          ? Center(child: Text(s.nobodyCalled, style: TextStyle(color: BoardColors.muted, fontSize: u * 3)))
          : LayoutBuilder(builder: (context, box) {
              const columns = 2;
              final rows = (calls.length / columns).ceil().clamp(1, 4);
              final tileHeight = (box.maxHeight - (rows - 1) * u) / rows;
              return Wrap(
                spacing: u * 1.5,
                runSpacing: u,
                children: [
                  for (final call in calls.take(columns * 4))
                    SizedBox(
                      width: (box.maxWidth - u * 1.5) / columns,
                      height: tileHeight,
                      child: _counterTile(u, call, highlight?.key == call.key, tileHeight),
                    ),
                ],
              );
            }),
    );
  }

  Widget _counterTile(double u, BoardCall call, bool active, double height) {
    final font = (height * 0.36).clamp(u * 2.2, u * 6.0);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      padding: EdgeInsets.symmetric(horizontal: u * 1.8),
      decoration: BoxDecoration(
        color: active ? BoardColors.call.withValues(alpha: 0.16) : BoardColors.background.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(u * 1.2),
        border: Border.all(color: active ? BoardColors.call : BoardColors.panelLine, width: active ? u * 0.3 : 1),
      ),
      // Number above, room below: long names ("Ambulatorio cardiologico 2") stay whole, shrinking if needed.
      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(call.number,
              style: TextStyle(
                  color: active ? BoardColors.call : BoardColors.text,
                  fontSize: font,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()])),
        ),
        SizedBox(height: u * 0.4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.arrow_forward, color: BoardColors.muted, size: font * 0.42),
            SizedBox(width: u * 0.8),
            Text(call.counterName,
                maxLines: 1,
                style: TextStyle(color: BoardColors.text, fontSize: font * 0.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }

  Widget _recent(double u, BoardState state, BoardStrings s, BoardController c) {
    String two(int v) => v.toString().padLeft(2, '0');
    final items = state.recent.where((r) => r.key != c.highlight?.key).take(8).toList();
    return _panel(
      u,
      s.lastCalls,
      items.isEmpty
          ? const SizedBox.shrink()
          : Column(children: [
              for (final call in items)
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: BoardColors.panelLine))),
                    child: Row(children: [
                      SizedBox(
                        width: u * 13,
                        child: Text(call.number,
                            style: TextStyle(
                                color: BoardColors.text,
                                fontSize: u * 3.6,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()])),
                      ),
                      Expanded(
                        child: Text(call.counterName,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: BoardColors.text, fontSize: u * 2.8)),
                      ),
                      Builder(builder: (_) {
                        final t = c.toSiteTime(call.calledAtUtc);
                        return Text('${two(t.hour)}:${two(t.minute)}', style: TextStyle(color: BoardColors.muted, fontSize: u * 2.4));
                      }),
                    ]),
                  ),
                ),
            ]),
    );
  }

  Widget _waiting(double u, BoardState state, BoardStrings s) => _panel(
        u,
        s.waiting,
        ListView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final svc in state.services)
              Padding(
                padding: EdgeInsets.symmetric(vertical: u * 0.6),
                child: Row(children: [
                  Container(
                    width: u * 4.6,
                    height: u * 4.6,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: BoardColors.panelLine, borderRadius: BorderRadius.circular(u)),
                    child: Text(svc.code, style: TextStyle(color: BoardColors.text, fontSize: u * 2.6, fontWeight: FontWeight.w800)),
                  ),
                  SizedBox(width: u * 1.5),
                  Expanded(
                    child: Text(svc.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: BoardColors.text, fontSize: u * 2.8)),
                  ),
                  Text('${svc.waiting}',
                      style: TextStyle(color: BoardColors.accent, fontSize: u * 3.6, fontWeight: FontWeight.w800)),
                ]),
              ),
          ],
        ),
      );
}

/// The call being announced: number and counter as large as the panel allows, with a pulse
/// when a new call arrives.
class _Hero extends StatefulWidget {
  const _Hero({required this.u, required this.call, required this.strings});

  final double u;
  final BoardCall? call;
  final BoardStrings strings;

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void didUpdateWidget(covariant _Hero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.call != null && widget.call?.key != oldWidget.call?.key) {
      _pulse.forward(from: 0).then((_) => _pulse.reverse()).then((_) => _pulse.forward()).then((_) => _pulse.reverse());
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final call = widget.call;
    final s = widget.strings;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) => Container(
        decoration: BoxDecoration(
          color: Color.lerp(BoardColors.panel, BoardColors.call.withValues(alpha: 0.35), _pulse.value),
          borderRadius: BorderRadius.circular(u * 2),
          border: Border.all(color: call == null ? BoardColors.panelLine : BoardColors.call, width: u * 0.4),
        ),
        child: child,
      ),
      child: call == null
          ? Center(child: Text(s.nobodyCalled, style: TextStyle(color: BoardColors.muted, fontSize: u * 3.4)))
          : Padding(
              padding: EdgeInsets.symmetric(horizontal: u * 3, vertical: u * 1.5),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Text(s.nowCalling.toUpperCase(),
                      style: TextStyle(color: BoardColors.call, fontSize: u * 2.6, fontWeight: FontWeight.w700, letterSpacing: u * 0.25)),
                  if (call.recallCount > 0) ...[
                    SizedBox(width: u * 1.5),
                    Text('· ${s.recall}', style: TextStyle(color: BoardColors.muted, fontSize: u * 2.6)),
                  ],
                ]),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(call.number,
                          style: TextStyle(
                              color: BoardColors.text,
                              fontSize: u * 22,
                              fontWeight: FontWeight.w900,
                              height: 1.05,
                              fontFeatures: const [FontFeature.tabularFigures()])),
                      SizedBox(width: u * 3),
                      Icon(Icons.arrow_forward_rounded, color: BoardColors.call, size: u * 13),
                      SizedBox(width: u * 3),
                      Text(call.counterName,
                          style: TextStyle(color: BoardColors.call, fontSize: u * 12, fontWeight: FontWeight.w800, height: 1.05)),
                    ]),
                  ),
                ),
              ]),
            ),
    );
  }
}
