import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../providers/app_navigation_provider.dart';
import '../../../providers/app_preferences_provider.dart';
import '../../../providers/printer_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/floating_glass_navigation.dart';
import '../../widgets/glass_surface.dart';
import '../studio/studio_editor.dart';
import 'widgets/device_scan_panel.dart';
import 'widgets/printer_status_card.dart';
import 'widgets/quick_actions_bar.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(appNavigationProvider);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    return Scaffold(
      body: Stack(
        children: [
          const _AmbientBackground(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _TopBar(wide: wide),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: _TabContent(
                      key: ValueKey(selected),
                      tab: selected,
                      navigationClearance: safeBottom + 108,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: safeBottom + 4,
            child: FloatingGlassNavigation(
              selected: selected,
              onSelected: ref.read(appNavigationProvider.notifier).select,
            ),
          ),
        ],
      ),
    );
  }
}

class _AmbientBackground extends StatelessWidget {
  const _AmbientBackground();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.88, -0.9),
                  radius: 1.25,
                  colors: [
                    scheme.primary.withValues(alpha: 0.11),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -155,
          left: MediaQuery.sizeOf(context).width * 0.25,
          child: IgnorePointer(
            child: Container(
              width: 340,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    scheme.tertiary.withValues(alpha: 0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final state = ref.watch(printerProvider);
    final compact = MediaQuery.sizeOf(context).width < 400;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        wide ? 32 : (compact ? 14 : 20),
        compact ? 6 : 12,
        wide ? 32 : (compact ? 14 : 20),
        compact ? 6 : 10,
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 36 : 42,
            height: compact ? 36 : 42,
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.68),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.25)),
            ),
            child: Icon(Icons.print_rounded, color: scheme.onPrimaryContainer),
          ),
          SizedBox(width: compact ? 8 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MXW01 Studio',
                  style:
                      (compact
                              ? Theme.of(context).textTheme.titleMedium
                              : Theme.of(context).textTheme.titleLarge)
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                ),
                Text(
                  state.connectedDevice?.name ?? 'Thermodrucker-Steuerung',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(
            state.status.isConnected
                ? Icons.bluetooth_connected
                : Icons.bluetooth_disabled,
            color: state.status.isConnected
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
          SizedBox(width: compact ? 4 : 8),
          Text(
            state.status.label,
            style:
                (compact
                        ? Theme.of(context).textTheme.labelSmall
                        : Theme.of(context).textTheme.labelMedium)
                    ?.copyWith(
                      color: state.status.isConnected
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
          ),
        ],
      ),
    );
  }
}

class _TabContent extends StatelessWidget {
  const _TabContent({
    super.key,
    required this.tab,
    required this.navigationClearance,
  });
  final AppTab tab;
  final double navigationClearance;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final compact = width < 400;
    final child = switch (tab) {
      AppTab.overview => _OverviewView(wide: wide),
      AppTab.studio => const StudioEditor(),
      AppTab.devices => const _DevicesView(),
      AppTab.settings => const _SettingsView(),
    };
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: SingleChildScrollView(
          key: PageStorageKey(tab),
          padding: EdgeInsets.fromLTRB(
            wide ? 32 : (compact ? 14 : 20),
            compact ? 2 : 6,
            wide ? 32 : (compact ? 14 : 20),
            navigationClearance,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _OverviewView extends StatelessWidget {
  const _OverviewView({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PageHeading(
          title: 'Übersicht',
          subtitle: 'Druckerstatus und Schnellzugriff.',
        ),
        SizedBox(height: wide ? 20 : 14),
        if (wide)
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    PrinterStatusCard(),
                    SizedBox(height: 16),
                    QuickActionsBar(),
                  ],
                ),
              ),
              SizedBox(width: 18),
              Expanded(flex: 6, child: DeviceScanPanel()),
            ],
          )
        else ...[
          const PrinterStatusCard(),
          const SizedBox(height: 12),
          const QuickActionsBar(),
        ],
      ],
    );
  }
}

class _DevicesView extends StatelessWidget {
  const _DevicesView();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _PageHeading(
        title: 'Geräte',
        subtitle: 'MXW-Drucker in der Nähe suchen und verbinden.',
      ),
      SizedBox(height: MediaQuery.sizeOf(context).width < 400 ? 14 : 20),
      const DeviceScanPanel(),
      const SizedBox(height: 16),
      const PrinterStatusCard(),
    ],
  );
}

class _SettingsView extends ConsumerWidget {
  const _SettingsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appThemeModeProvider);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PageHeading(
          title: 'Einstellungen',
          subtitle: 'Erscheinungsbild und Bedienkomfort anpassen.',
        ),
        SizedBox(height: MediaQuery.sizeOf(context).width < 400 ? 14 : 20),
        _GlassPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Erscheinungsbild',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Dynamische Systemfarben werden verwendet, wenn Windows oder Android sie bereitstellt.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('System'),
                    ),
                    ButtonSegment(value: ThemeMode.light, label: Text('Hell')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dunkel')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (values) => ref
                      .read(appThemeModeProvider.notifier)
                      .setThemeMode(values.first),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _GlassPanel(
          child: Row(
            children: [
              Icon(Icons.motion_photos_on_outlined, color: scheme.tertiary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Animationen richten sich nach der Einstellung „Animationen reduzieren“ des Betriebssystems.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PageHeading extends StatelessWidget {
  const _PageHeading({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 400;
    return Container(
      decoration: AppTheme.headerGradient(scheme),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style:
                (compact
                        ? Theme.of(context).textTheme.headlineSmall
                        : Theme.of(context).textTheme.headlineMedium)
                    ?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
          ),
          SizedBox(height: compact ? 2 : 4),
          Text(
            subtitle,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      borderRadius: 26,
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 400 ? 14 : 20),
      child: child,
    );
  }
}
