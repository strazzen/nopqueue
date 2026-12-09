import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/board_controller.dart';
import 'core/dev_http.dart';
import 'core/strings.dart';
import 'core/theme.dart';
import 'screens/board_screen.dart';
import 'screens/pairing_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kDebugMode) HttpOverrides.global = DevHttpOverrides();
  // A waiting-room screen: landscape and full screen (MainActivity keeps it awake).
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const BoardApp());
}

class BoardApp extends StatefulWidget {
  const BoardApp({super.key});

  @override
  State<BoardApp> createState() => _BoardAppState();
}

class _BoardAppState extends State<BoardApp> {
  final BoardController _controller = BoardController();

  @override
  void initState() {
    super.initState();
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NopQueue',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: BoardColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: BoardColors.accent, brightness: Brightness.dark),
      ),
      // TV remotes: OK/Enter opens the menu (D-pad navigation inside it).
      shortcuts: {
        ...WidgetsApp.defaultShortcuts,
        const SingleActivator(LogicalKeyboardKey.select): const ActivateIntent(),
      },
      home: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => Scaffold(body: _Shell(controller: _controller)),
      ),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.controller});

  final BoardController controller;

  @override
  Widget build(BuildContext context) {
    final Widget page = switch (controller.phase) {
      BoardPhase.starting => const Center(child: CircularProgressIndicator(color: BoardColors.accent)),
      BoardPhase.pairing => PairingScreen(controller: controller),
      BoardPhase.board => BoardScreen(controller: controller),
    };
    if (controller.phase != BoardPhase.board) return page;
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.select ||
                event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.contextMenu)) {
          _openMenu(context);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(onTap: () => _openMenu(context), child: page),
    );
  }

  Future<void> _openMenu(BuildContext context) async {
    final s = BoardStrings.of(controller.state?.settings.voiceLanguage ?? PlatformDispatcher.instance.locale.languageCode);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BoardColors.panel,
        title: Text(s.menuTitle),
        content: Text(s.voiceState(controller.announcer.voiceAvailable)),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () {
              Navigator.pop(ctx);
              controller.testAnnouncement();
            },
            child: Text(s.testVoice),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              controller.reconnect();
            },
            child: Text(s.reconnect),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              controller.unpair();
            },
            child: Text(s.unpair, style: const TextStyle(color: BoardColors.danger)),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.close)),
        ],
      ),
    );
  }
}
