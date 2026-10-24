import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/app_preferences_provider.dart';
import 'ui/screens/dashboard/dashboard_screen.dart';
import 'ui/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MXW01StudioApp()));
}

class MXW01StudioApp extends ConsumerWidget {
  const MXW01StudioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appThemeModeProvider);
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) => MaterialApp(
        title: 'MXW01 Studio',
        debugShowCheckedModeBanner: false,
        themeMode: themeMode,
        theme: AppTheme.light(dynamicScheme: lightDynamic),
        darkTheme: AppTheme.dark(dynamicScheme: darkDynamic),
        home: const DashboardScreen(),
      ),
    );
  }
}
