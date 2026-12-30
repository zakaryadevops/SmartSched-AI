import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../features/analytics/presentation/analytics_page.dart';
import '../features/classrooms/presentation/classrooms_page.dart';
import '../features/config/presentation/scheduling_config_page.dart';
import '../features/courses/presentation/courses_page.dart';
import '../features/dashboard/presentation/dashboard_page.dart';
import '../features/generator/presentation/timetable_generator_page.dart';
import '../features/scheduling/presentation/providers/app_providers.dart';
import '../features/sections/presentation/sections_page.dart';
import '../features/teachers/presentation/teachers_page.dart';
import 'theme.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  static IconData iconFor(AppDestination dest, {bool selected = false}) {
    switch (dest) {
      case AppDestination.dashboard:
        return selected ? Icons.dashboard : Icons.dashboard_outlined;
      case AppDestination.teachers:
        return selected ? Icons.person : Icons.person_outline;
      case AppDestination.courses:
        return selected ? Icons.menu_book : Icons.menu_book_outlined;
      case AppDestination.classrooms:
        return selected ? Icons.meeting_room : Icons.meeting_room_outlined;
      case AppDestination.sections:
        return selected ? Icons.groups : Icons.groups_outlined;
      case AppDestination.config:
        return selected ? Icons.tune : Icons.tune_outlined;
      case AppDestination.generator:
        return selected ? Icons.auto_awesome : Icons.auto_awesome_outlined;
      case AppDestination.analytics:
        return selected ? Icons.analytics : Icons.analytics_outlined;
    }
  }

  Widget _pageFor(AppDestination dest) {
    switch (dest) {
      case AppDestination.dashboard:
        return const DashboardPage();
      case AppDestination.teachers:
        return const TeachersPage();
      case AppDestination.courses:
        return const CoursesPage();
      case AppDestination.classrooms:
        return const ClassroomsPage();
      case AppDestination.sections:
        return const SectionsPage();
      case AppDestination.config:
        return const SchedulingConfigPage();
      case AppDestination.generator:
        return const TimetableGeneratorPage();
      case AppDestination.analytics:
        return const AnalyticsPage();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final destination = ref.watch(selectedDestinationProvider);
    final dataState = ref.watch(appControllerProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1040;
    final isTablet = width >= 700 && width < 1040;

    final bodyContent = dataState.isLoading
        ? const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text(
                  'Loading university database...',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ],
            ),
          )
        : dataState.errorMessage != null && dataState.teachers.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: AppTheme.danger,
                    size: 40,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    dataState.errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () =>
                        ref.read(appControllerProvider.notifier).loadAll(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          )
        : _pageFor(destination);

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            _DesktopSidebar(
              selected: destination,
              isGenerating: dataState.isGenerating,
              onSelect: (d) =>
                  ref.read(selectedDestinationProvider.notifier).goTo(d),
            ),
            Expanded(
              child: Column(
                children: [
                  if (dataState.isGenerating)
                    _TopProgressBanner(
                      progress: dataState.generationProgress,
                      status: dataState.generationStatus,
                    ),
                  Expanded(child: bodyContent),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (isTablet) {
      return Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              _BrandMark(size: 28),
              const SizedBox(width: 10),
              Text(AppConstants.appName),
            ],
          ),
          bottom: dataState.isGenerating
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(3),
                  child: LinearProgressIndicator(
                    value: dataState.generationProgress > 0
                        ? dataState.generationProgress
                        : null,
                  ),
                )
              : null,
        ),
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: destination.index,
              backgroundColor: AppTheme.cardSurface,
              indicatorColor: AppTheme.skyTint,
              labelType: NavigationRailLabelType.all,
              onDestinationSelected: (idx) => ref
                  .read(selectedDestinationProvider.notifier)
                  .goTo(AppDestination.values[idx]),
              destinations: [
                for (final dest in AppDestination.values)
                  NavigationRailDestination(
                    icon: Icon(iconFor(dest)),
                    selectedIcon: Icon(
                      iconFor(dest, selected: true),
                      color: AppTheme.royalBlue,
                    ),
                    label: Text(
                      dest.label,
                      style: const TextStyle(fontSize: 10.5),
                    ),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: bodyContent),
          ],
        ),
      );
    }

    // Mobile layout with drawer + concise bottom bar for top workflows.
    final mobilePrimary = [
      AppDestination.dashboard,
      AppDestination.generator,
      AppDestination.analytics,
      AppDestination.teachers,
    ];
    final bottomIndex = mobilePrimary.indexOf(destination);

    return Scaffold(
      appBar: AppBar(
        title: Text(destination.label),
        bottom: dataState.isGenerating
            ? PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: LinearProgressIndicator(
                  value: dataState.generationProgress > 0
                      ? dataState.generationProgress
                      : null,
                ),
              )
            : null,
      ),
      drawer: Drawer(
        backgroundColor: AppTheme.navy,
        child: SafeArea(
          child: _SidebarMenuList(
            selected: destination,
            onSelect: (dest) {
              Navigator.of(context).pop();
              ref.read(selectedDestinationProvider.notifier).goTo(dest);
            },
          ),
        ),
      ),
      body: bodyContent,
      bottomNavigationBar: NavigationBar(
        selectedIndex: bottomIndex == -1 ? 0 : bottomIndex,
        onDestinationSelected: (idx) {
          ref
              .read(selectedDestinationProvider.notifier)
              .goTo(mobilePrimary[idx]);
        },
        destinations: [
          for (final dest in mobilePrimary)
            NavigationDestination(
              icon: Icon(iconFor(dest)),
              selectedIcon: Icon(iconFor(dest, selected: true)),
              label: dest.label,
            ),
        ],
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  final AppDestination selected;
  final bool isGenerating;
  final ValueChanged<AppDestination> onSelect;

  const _DesktopSidebar({
    required this.selected,
    required this.isGenerating,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 248,
      color: AppTheme.navy,
      child: SafeArea(
        child: _SidebarMenuList(
          selected: selected,
          onSelect: onSelect,
          footer: Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.navySoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isGenerating ? Icons.sync : Icons.verified_user_outlined,
                      size: 15,
                      color: const Color(0xFF93C5FD),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Offline CSP Engine',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'MRV • Backtracking • Forward Checking • Adaptive Heuristics',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 10.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarMenuList extends StatelessWidget {
  final AppDestination selected;
  final ValueChanged<AppDestination> onSelect;
  final Widget? footer;

  const _SidebarMenuList({
    required this.selected,
    required this.onSelect,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
          child: Row(
            children: [
              const _BrandMark(size: 36),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppConstants.appName,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Text(
                      'CCP Timetable Studio',
                      style: TextStyle(color: Colors.white60, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12, height: 1),
        const SizedBox(height: 10),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              _navGroupLabel('OVERVIEW'),
              _navTile(AppDestination.dashboard),
              const SizedBox(height: 10),
              _navGroupLabel('ACADEMIC DATA'),
              _navTile(AppDestination.teachers),
              _navTile(AppDestination.courses),
              _navTile(AppDestination.classrooms),
              _navTile(AppDestination.sections),
              const SizedBox(height: 10),
              _navGroupLabel('SCHEDULING & AI'),
              _navTile(AppDestination.config),
              _navTile(AppDestination.generator),
              _navTile(AppDestination.analytics),
            ],
          ),
        ),
        ?footer,
      ],
    );
  }

  Widget _navGroupLabel(String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white38,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _navTile(AppDestination dest) {
    final isSelected = selected == dest;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: isSelected
            ? AppTheme.accentBlue.withValues(alpha: 0.9)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onSelect(dest),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  AppShell.iconFor(dest, selected: isSelected),
                  size: 19,
                  color: isSelected ? Colors.white : Colors.white70,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    dest.label,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontSize: 13.5,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  final double size;
  const _BrandMark({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF0EA5E9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(
        Icons.calendar_month_rounded,
        color: Colors.white,
        size: size * 0.58,
      ),
    );
  }
}

class _TopProgressBanner extends StatelessWidget {
  final double progress;
  final String status;

  const _TopProgressBanner({required this.progress, required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.skyTint,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              status.isEmpty ? 'Generating timetable...' : status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.navy,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            '${(progress * 100).round()}%',
            style: const TextStyle(
              color: AppTheme.royalBlue,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
