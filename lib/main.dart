import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/game_session.dart';
import 'pages/menu_page.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BattleShipApp());
}

class BattleShipApp extends StatelessWidget {
  const BattleShipApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<GameSession>(
      create: (_) => GameSession(),
      child: MaterialApp(
        title: '海战棋',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const MenuPage(),
      ),
    );
  }
}
