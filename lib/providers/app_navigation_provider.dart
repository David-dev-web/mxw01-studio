import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppTab { overview, studio, devices, settings }

class AppNavigationNotifier extends Notifier<AppTab> {
  @override
  AppTab build() => AppTab.overview;

  void select(AppTab tab) => state = tab;
}

final appNavigationProvider = NotifierProvider<AppNavigationNotifier, AppTab>(
  AppNavigationNotifier.new,
);
