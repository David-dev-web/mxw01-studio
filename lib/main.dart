import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/app_preferences_provider.dart';
import 'providers/ble_provider.dart';
import 'ui/screens/dashboard/dashboard_screen.dart';
import 'ui/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MXW01StudioApp()));
}

class MXW01StudioApp extends ConsumerStatefulWidget {
  const MXW01StudioApp({super.key});

  @override
  ConsumerState<MXW01StudioApp> createState() => _MXW01StudioAppState();
}

class _MXW01StudioAppState extends ConsumerState<MXW01StudioApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      ref.read(bleProvider.notifier).stopScan();
    }
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(appPreferencesProvider);
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) => MaterialApp(
        title: 'MXW01 Studio',
        debugShowCheckedModeBanner: false,
        themeMode: preferences.themeMode,
        theme: AppTheme.light(
          dynamicScheme: preferences.useDynamicColors ? lightDynamic : null,
          glassOpacity: preferences.glassOpacity,
        ),
        darkTheme: AppTheme.dark(
          dynamicScheme: preferences.useDynamicColors ? darkDynamic : null,
          glassOpacity: preferences.glassOpacity,
        ),
        home: const DashboardScreen(),
      ),
    );
  }
}
