import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class AppPreferences {
  const AppPreferences({
    this.themeMode = ThemeMode.system,
    this.useDynamicColors = true,
    this.reduceMotion = false,
    this.compactLayout = false,
    this.glassOpacity = 0.68,
    this.defaultDither = false,
    this.defaultThreshold = 128,
    this.defaultContrast = 100,
  });

  final ThemeMode themeMode;
  final bool useDynamicColors;
  final bool reduceMotion;
  final bool compactLayout;
  final double glassOpacity;
  final bool defaultDither;
  final int defaultThreshold;
  final int defaultContrast;

  AppPreferences copyWith({
    ThemeMode? themeMode,
    bool? useDynamicColors,
    bool? reduceMotion,
    bool? compactLayout,
    double? glassOpacity,
    bool? defaultDither,
    int? defaultThreshold,
    int? defaultContrast,
  }) => AppPreferences(
    themeMode: themeMode ?? this.themeMode,
    useDynamicColors: useDynamicColors ?? this.useDynamicColors,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    compactLayout: compactLayout ?? this.compactLayout,
    glassOpacity: glassOpacity ?? this.glassOpacity,
    defaultDither: defaultDither ?? this.defaultDither,
    defaultThreshold: defaultThreshold ?? this.defaultThreshold,
    defaultContrast: defaultContrast ?? this.defaultContrast,
  );
}

class AppPreferencesNotifier extends Notifier<AppPreferences> {
  var _userChangedPreferences = false;

  @override
  AppPreferences build() {
    unawaited(_restore());
    return const AppPreferences();
  }

  void setThemeMode(ThemeMode mode) => _update(state.copyWith(themeMode: mode));
  void setDynamicColors(bool enabled) =>
      _update(state.copyWith(useDynamicColors: enabled));
  void setReduceMotion(bool enabled) =>
      _update(state.copyWith(reduceMotion: enabled));
  void setCompactLayout(bool enabled) =>
      _update(state.copyWith(compactLayout: enabled));
  void setGlassOpacity(double opacity) =>
      _update(state.copyWith(glassOpacity: opacity.clamp(0.25, 1).toDouble()));
  void setDefaultDither(bool enabled) =>
      _update(state.copyWith(defaultDither: enabled));
  void setDefaultThreshold(int threshold) =>
      _update(state.copyWith(defaultThreshold: threshold.clamp(0, 255)));
  void setDefaultContrast(int contrast) =>
      _update(state.copyWith(defaultContrast: contrast.clamp(0, 200)));
  void _update(AppPreferences next) {
    _userChangedPreferences = true;
    state = next;
    unawaited(_persist(next));
  }

  Future<void> _restore() async {
    try {
      final preferences = SharedPreferencesAsync();
      final values = AppPreferences(
        themeMode: switch (await preferences.getString('themeMode')) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        useDynamicColors: await preferences.getBool('dynamicColors') ?? true,
        reduceMotion: await preferences.getBool('reduceMotion') ?? false,
        compactLayout: await preferences.getBool('compactLayout') ?? false,
        glassOpacity: await preferences.getDouble('glassOpacity') ?? 0.68,
        defaultDither: await preferences.getBool('defaultDither') ?? false,
        defaultThreshold: await preferences.getInt('defaultThreshold') ?? 128,
        defaultContrast: await preferences.getInt('defaultContrast') ?? 100,
      );
      if (ref.mounted && !_userChangedPreferences) state = values;
    } on Object {
      // Keep in-memory defaults if local preference storage is unavailable.
    }
  }

  Future<void> _persist(AppPreferences values) async {
    try {
      final preferences = SharedPreferencesAsync();
      await preferences.setString('themeMode', switch (values.themeMode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      });
      await preferences.setBool('dynamicColors', values.useDynamicColors);
      await preferences.setBool('reduceMotion', values.reduceMotion);
      await preferences.setBool('compactLayout', values.compactLayout);
      await preferences.setDouble('glassOpacity', values.glassOpacity);
      await preferences.setBool('defaultDither', values.defaultDither);
      await preferences.setInt('defaultThreshold', values.defaultThreshold);
      await preferences.setInt('defaultContrast', values.defaultContrast);
    } on Object {
      // Preference writes are convenience settings, never part of printing.
    }
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesNotifier, AppPreferences>(
      AppPreferencesNotifier.new,
    );
