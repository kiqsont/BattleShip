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
    // GameSession 是 App 生命周期内的唯一实例：布阵、对战、返回主菜单
    // 都共用它，因此进度在本次运行期间始终保留；退出 App 自然清零，
    // 不需要任何磁盘存档。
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
