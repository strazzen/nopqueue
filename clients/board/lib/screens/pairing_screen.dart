import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../core/board_controller.dart';
import '../core/config.dart';
import '../core/strings.dart';
import '../core/theme.dart';

/// First start (or after unpairing): a big code the staff types in the dashboard.
class PairingScreen extends StatelessWidget {
  const PairingScreen({super.key, required this.controller});

  final BoardController controller;

  @override
  Widget build(BuildContext context) {
    final s = BoardStrings.of(PlatformDispatcher.instance.locale.languageCode);
    final code = controller.pairingCode;
    return LayoutBuilder(builder: (context, box) {
      final u = box.maxHeight / 100;
      return Container(
        color: BoardColors.background,
        padding: EdgeInsets.all(u * 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: u * 10,
                height: u * 10,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: BoardColors.accent, borderRadius: BorderRadius.circular(u * 2)),
                child: Text('N', style: TextStyle(color: Colors.white, fontSize: u * 6.5, fontWeight: FontWeight.w800)),
              ),
              SizedBox(width: u * 3),
              Text('NopQueue', style: TextStyle(color: BoardColors.text, fontSize: u * 7, fontWeight: FontWeight.w700)),
            ]),
            SizedBox(height: u * 6),
            Text(s.pairTitle, style: TextStyle(color: BoardColors.text, fontSize: u * 5.5, fontWeight: FontWeight.w600)),
            SizedBox(height: u * 4),
            Container(
              padding: EdgeInsets.symmetric(horizontal: u * 6, vertical: u * 2.5),
              decoration: BoxDecoration(
                color: BoardColors.panel,
                borderRadius: BorderRadius.circular(u * 3),
                border: Border.all(color: BoardColors.accent, width: u * 0.4),
              ),
              child: Text(
                code == null ? '······' : _spaced(code),
                style: TextStyle(
                  color: BoardColors.call,
                  fontSize: u * 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: u * 1.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            SizedBox(height: u * 5),
            _step(u, '1', s.pairStep1),
            SizedBox(height: u * 1.5),
            _step(u, '2', s.pairStep2),
            SizedBox(height: u * 5),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(
                width: u * 3,
                height: u * 3,
                child: CircularProgressIndicator(strokeWidth: u * 0.4, color: controller.serverReachable ? BoardColors.accent : BoardColors.danger),
              ),
              SizedBox(width: u * 2),
              Text(controller.serverReachable ? s.pairWaiting : s.serverUnreachable,
                  style: TextStyle(color: controller.serverReachable ? BoardColors.muted : BoardColors.danger, fontSize: u * 3)),
            ]),
            SizedBox(height: u * 2),
            Text(apiBaseUrl, style: TextStyle(color: BoardColors.muted.withValues(alpha: 0.6), fontSize: u * 2)),
          ],
        ),
      );
    });
  }

  static String _spaced(String code) => code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

  Widget _step(double u, String n, String text) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        CircleAvatar(
          radius: u * 2,
          backgroundColor: BoardColors.panelLine,
          child: Text(n, style: TextStyle(color: BoardColors.text, fontSize: u * 2.4, fontWeight: FontWeight.w700)),
        ),
        SizedBox(width: u * 2),
        Text(text, style: TextStyle(color: BoardColors.text, fontSize: u * 3.4)),
      ]);
}
