
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://hhcubbydsjhtnuhymnsi.supabase.co',
    publishableKey: 'sb_publishable_dEiltBGLm2SRMP_7Ec02xw_wgbra1AS',
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final session = Supabase.instance.client.auth.currentSession;

    return MaterialApp(
      title: 'SkillProof',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7B3FE4),
        ),
        useMaterial3: true,
      ),
      home: session != null
          ? const DashboardScreen()
          : const LoginScreen(),
    );
  }
}
