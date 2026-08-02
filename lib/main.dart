import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'theme/app_theme.dart';
import 'services/gemma_service.dart';
import 'services/macros_service.dart';
import 'services/db_service.dart';
import 'services/profile_service.dart';
import 'services/context_builder.dart';
import 'services/mock_data.dart';
import 'services/chat_service.dart';
import 'services/recognition_queue.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'screens/root_shell.dart';

class AppServices {
  final gemma = GemmaService();
  final macros = MacrosService();
  final db = DbService();
  final profile = ProfileService();
  late final ContextBuilder ctx = ContextBuilder(db);
  late final MockDataSeeder mock = MockDataSeeder(db: db, macros: macros);
  late final ChatService chat = ChatService(
    db: db,
    profileSvc: profile,
    ctx: ctx,
    gemma: gemma,
  );
  late final RecognitionQueue queue = RecognitionQueue(
    gemma: gemma,
    db: db,
    macros: macros,
    ctx: ctx,
    profile: profile,
  );
  /// Active bottom-nav tab — anything in the app can change this to switch
  /// tabs (e.g. the Home chip "Ask Dr. Snapeto" jumps to tab 4).
  final ValueNotifier<int> navTab = ValueNotifier<int>(0);

  /// Bumped every time the meals dataset changes (insert / update / delete).
  /// IndexedStack keeps every tab mounted, so screens listen to this and
  /// reload their queries instead of relying on initState alone.
  final ValueNotifier<int> mealsRev = ValueNotifier<int>(0);
}

final services = AppServices();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  ));
  await FlutterGemma.initialize();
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
      themeMode: ThemeMode.light,
      home: const BootScreen(),
    );
  }
}

class BootScreen extends StatefulWidget {
  const BootScreen({super.key});
  @override
  State<BootScreen> createState() => _BootState();
}

class _BootState extends State<BootScreen> {
  Widget? _next;

  @override
  void initState() {
    super.initState();
    _decide();
  }

  Future<void> _decide() async {
    try {
      final installed = await services.gemma.isInstalled();
      final profile = await services.profile.load();
      if (!mounted) return;
      setState(() {
        if (!installed) {
          _next = const OnboardingScreen();
        } else if (profile == null) {
          _next = const ProfileSetupScreen();
        } else {
          _next = const RootShell();
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _next = const OnboardingScreen());
    }
    // The model is warmed lazily when the user actually opens Chat or
    // snaps a meal — eager warm-up freezes the UI during early frames.
  }

  @override
  Widget build(BuildContext context) {
    return _next ??
        const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
  }
}
