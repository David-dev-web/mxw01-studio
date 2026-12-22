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
    this.autoReconnect = false,
    this.lastPrinterId,
    this.lastPrinterName,
    this.onboardingCompleted = false,
    this.isLoaded = false,
  });

  final ThemeMode themeMode;
  final bool useDynamicColors;
  final bool reduceMotion;
  final bool compactLayout;
  final double glassOpacity;
  final bool defaultDither;
  final int defaultThreshold;
  final int defaultContrast;
  final bool autoReconnect;
  final String? lastPrinterId;
  final String? lastPrinterName;
  final bool onboardingCompleted;
  final bool isLoaded;

  AppPreferences copyWith({
    ThemeMode? themeMode,
    bool? useDynamicColors,
    bool? reduceMotion,
    bool? compactLayout,
    double? glassOpacity,
    bool? defaultDither,
    int? defaultThreshold,
    int? defaultContrast,
    bool? autoReconnect,
    String? lastPrinterId,
    String? lastPrinterName,
    bool clearLastPrinter = false,
    bool? onboardingCompleted,
    bool? isLoaded,
  }) => AppPreferences(
    themeMode: themeMode ?? this.themeMode,
    useDynamicColors: useDynamicColors ?? this.useDynamicColors,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    compactLayout: compactLayout ?? this.compactLayout,
    glassOpacity: glassOpacity ?? this.glassOpacity,
    defaultDither: defaultDither ?? this.defaultDither,
    defaultThreshold: defaultThreshold ?? this.defaultThreshold,
    defaultContrast: defaultContrast ?? this.defaultContrast,
    autoReconnect: autoReconnect ?? this.autoReconnect,
    lastPrinterId: clearLastPrinter
        ? null
        : (lastPrinterId ?? this.lastPrinterId),
    lastPrinterName: clearLastPrinter
        ? null
        : (lastPrinterName ?? this.lastPrinterName),
    onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    isLoaded: isLoaded ?? this.isLoaded,
  );
}

class AppPreferencesNotifier extends Notifier<AppPreferences> {
  var _userChangedPreferences = false;

  @override
  AppPreferences build() {
    unawaited(Future<void>.microtask(_restore));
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
  void setAutoReconnect(bool enabled) =>
      _update(state.copyWith(autoReconnect: enabled));
  void saveLastPrinter({required String id, required String name}) =>
      _update(state.copyWith(lastPrinterId: id, lastPrinterName: name));
  void clearLastPrinter() => _update(state.copyWith(clearLastPrinter: true));
  void completeOnboarding() =>
      _update(state.copyWith(onboardingCompleted: true));
  void _update(AppPreferences next) {
    _userChangedPreferences = true;
    final loaded = next.copyWith(isLoaded: true);
    state = loaded;
    unawaited(_persist(loaded));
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
        autoReconnect: await preferences.getBool('autoReconnect') ?? false,
        lastPrinterId: await preferences.getString('lastPrinterId'),
        lastPrinterName: await preferences.getString('lastPrinterName'),
        onboardingCompleted:
            await preferences.getBool('onboardingCompleted') ?? false,
        isLoaded: true,
      );
      if (ref.mounted && !_userChangedPreferences) state = values;
    } on Object {
      // Keep in-memory defaults if local preference storage is unavailable.
      if (ref.mounted && !_userChangedPreferences) {
        state = state.copyWith(isLoaded: true);
      }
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
      await preferences.setBool('autoReconnect', values.autoReconnect);
      if (values.lastPrinterId == null) {
        await preferences.remove('lastPrinterId');
        await preferences.remove('lastPrinterName');
      } else {
        await preferences.setString('lastPrinterId', values.lastPrinterId!);
        await preferences.setString(
          'lastPrinterName',
          values.lastPrinterName ?? 'MXW01',
        );
      }
      await preferences.setBool(
        'onboardingCompleted',
        values.onboardingCompleted,
      );
    } on Object {
      // Preference writes are convenience settings, never part of printing.
    }
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesNotifier, AppPreferences>(
      AppPreferencesNotifier.new,
    );
