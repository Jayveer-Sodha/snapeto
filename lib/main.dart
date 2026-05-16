import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'services/gemma_service.dart';
import 'services/macros_service.dart';
import 'services/db_service.dart';
import 'services/profile_service.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';

class AppServices {
  final gemma = GemmaService();
  final macros = MacrosService();
  final db = DbService();
  final profile = ProfileService();
}

final services = AppServices();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await services.macros.load();
  runApp(const SnapetoApp());
}

class SnapetoApp extends StatelessWidget {
  const SnapetoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Snapeto',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const _Boot(),
    );
  }
}

class _Boot extends StatefulWidget {
  const _Boot();
  @override
  State<_Boot> createState() => _BootState();
}

class _BootState extends State<_Boot> {
  Widget? _next;

  @override
  void initState() {
    super.initState();
    _decide();
  }

  Future<void> _decide() async {
    final installed = await services.gemma.isInstalled();
    if (!mounted) return;
    setState(() {
      _next = installed ? const HomeScreen() : const OnboardingScreen();
    });
  }

  @override
  Widget build(BuildContext context) {
    return _next ??
        const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
  }
}
