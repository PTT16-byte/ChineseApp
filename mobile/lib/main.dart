import 'package:flutter/material.dart';
import 'config/app_settings.dart';
import 'screens/auth_welcome_screen.dart';
import 'screens/course_map_screen.dart';
import 'screens/immerse_screen.dart';
import 'screens/practice_hub_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/stories_screen.dart';
import 'services/api_client.dart';
import 'services/notification_service.dart';
import 'widgets/hc_widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.instance.load();
  await NotificationService.init();
  if (AppSettings.instance.reminderEnabled) {
    await NotificationService.scheduleDailyReminder(
      hour: AppSettings.instance.reminderHour,
      minute: AppSettings.instance.reminderMinute,
    );
  }
  runApp(const ChineseLearningApp());
}

class ChineseLearningApp extends StatelessWidget {
  const ChineseLearningApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'Học Tiếng Trung',
          debugShowCheckedModeBanner: false,
          themeMode: AppSettings.instance.darkMode ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            colorSchemeSeed: HCColors.primary,
            scaffoldBackgroundColor: Colors.white,
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            colorSchemeSeed: HCColors.primary,
            scaffoldBackgroundColor: const Color(0xFF161618),
            cardColor: const Color(0xFF252525),
            useMaterial3: true,
          ),
          home: const _AuthGate(),
        );
      },
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  bool? _loggedIn;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final ok = await ApiClient.isLoggedIn();
    if (!mounted) return;
    setState(() => _loggedIn = ok);
  }

  @override
  Widget build(BuildContext context) {
    if (_loggedIn == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_loggedIn == false) {
      return AuthWelcomeScreen(
        onAuthenticated: () => setState(() => _loggedIn = true),
      );
    }
    return _HomeShell(
      onLoggedOut: () => setState(() => _loggedIn = false),
    );
  }
}

/// 1:1 Floating 5-Tab Navigation Shell matching activity_home_1.xml:
/// Học - Luyện tập - Truyện - Hội thoại - Tôi
class _HomeShell extends StatefulWidget {
  final VoidCallback onLoggedOut;
  const _HomeShell({required this.onLoggedOut});

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  int _tab = 0;

  static const _tabs = [
    (icon: Icons.school_outlined, activeIcon: Icons.school, label: 'Học'),
    (icon: Icons.fitness_center_outlined, activeIcon: Icons.fitness_center, label: 'Luyện tập'),
    (icon: Icons.menu_book_outlined, activeIcon: Icons.menu_book, label: 'Truyện'),
    (icon: Icons.forum_outlined, activeIcon: Icons.forum, label: 'Hội thoại'),
    (icon: Icons.person_outline, activeIcon: Icons.person, label: 'Tôi'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      const CourseMapScreen(),
      const PracticeHubScreen(),
      const StoriesScreen(),
      const ImmerseScreen(),
      ProfileScreen(onLoggedOut: widget.onLoggedOut),
    ];

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(index: _tab, children: pages),
          // Bottom fade gradient (80dp) matching activity_home_1.xml GradientLayout
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 84,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      HCColors.bg(context).withValues(alpha: 0.0),
                      HCColors.bg(context).withValues(alpha: 0.94),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Floating rounded CardView TabBar (marginHorizontal: 10, marginBottom: 10, height: 64)
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: SafeArea(
              top: false,
              child: Material(
                elevation: 8,
                shadowColor: Colors.black38,
                color: HCColors.tabBar(context),
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: 64,
                  child: Row(
                    children: List.generate(_tabs.length, (i) {
                      final t = _tabs[i];
                      final selected = i == _tab;
                      return Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => setState(() => _tab = i),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                selected ? t.activeIcon : t.icon,
                                size: 24,
                                color: selected ? HCColors.primary : HCColors.textSecondary,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                t.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                                  color: selected ? HCColors.primary : HCColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
