import 'dart:async';

import 'package:eventhub_app/app/theme/theme_mode.dart';

import 'package:eventhub_app/core/widgets/eventhub_brand.dart';

import 'package:eventhub_app/features/sync/account.dart';
import 'package:eventhub_app/features/sync/refresh.dart';

import 'package:eventhub_app/features/admin/presentation/admin_actions.dart';
import 'package:eventhub_app/features/admin/presentation/admin_charts.dart';
import 'package:eventhub_app/features/admin/presentation/admin_events.dart';
import 'package:eventhub_app/features/admin/presentation/admin_directory.dart';
import 'package:eventhub_app/features/admin/presentation/admin_providers.dart';
import 'package:eventhub_app/features/admin/presentation/admin_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

enum AdminSection {
  overview('/admin', 'Tổng quan', Icons.grid_view_rounded),
  events('/admin/events', 'Sự kiện', Icons.calendar_month_outlined),
  orders('/admin/orders', 'Đơn đặt vé', Icons.confirmation_number_outlined),
  organizers('/admin/organizers', 'Ban tổ chức', Icons.groups_outlined);

  const AdminSection(this.path, this.title, this.icon);
  final String path;
  final String title;
  final IconData icon;
}

final adminRoutes = [
  for (final section in AdminSection.values)
    GoRoute(
      path: section.path,
      builder: (context, state) => AdminPage(
        section: section,
        organizer: state.uri.queryParameters['organizer'],
      ),
    ),
];

class AdminPage extends ConsumerStatefulWidget {
  const AdminPage({required this.section, this.organizer, super.key});
  final AdminSection section;
  final String? organizer;
  @override
  ConsumerState<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends ConsumerState<AdminPage> {
  late final Timer _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => ref.invalidate(adminReportProvider),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(adminReportProvider);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 1000;
    final padding = size.width < 600
        ? 14.0
        : size.width >= 1320
        ? 36.0
        : 24.0;
    final sidebar = _Sidebar(section: widget.section, drawer: !wide);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      drawer: wide ? null : Drawer(width: 242, child: SafeArea(child: sidebar)),
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              SizedBox(width: size.width < 1180 ? 200 : 228, child: sidebar),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1540),
                  child: SingleChildScrollView(
                    key: PageStorageKey(widget.section),
                    padding: EdgeInsets.fromLTRB(
                      padding,
                      wide ? 30 : 18,
                      padding,
                      36,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Header(widget.section, wide: wide),
                        SizedBox(height: wide ? 26 : 18),
                        report.when(
                          skipLoadingOnReload: true,
                          loading: () => const LinearProgressIndicator(),
                          error: (_, _) => Panel(
                            child: NoResults(
                              'Không thể tải dữ liệu quản trị.',
                              action: 'Thử lại',
                              onTap: () => refreshData(ref),
                            ),
                          ),
                          data: (data) => switch (widget.section) {
                            AdminSection.overview => Column(
                              children: [
                                AdminCharts(data),
                                const SizedBox(height: 20),
                                EventTable(
                                  data.upcoming.take(5).toList(),
                                  overview: true,
                                ),
                              ],
                            ),
                            AdminSection.events => AdminEvents(
                              data,
                              organizer: widget.organizer,
                            ),
                            AdminSection.orders => AdminDirectory(
                              data,
                              orders: true,
                            ),
                            AdminSection.organizers => AdminDirectory(
                              data,
                              orders: false,
                            ),
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header(this.section, {required this.wide});
  final AdminSection section;
  final bool wide;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final small = MediaQuery.sizeOf(context).width < 580;
    final title = Row(
      children: [
        if (!wide) const DrawerButton(),
        Flexible(
          child: Text(
            section.title,
            style: label(context, small ? 23 : 29, weight: FontWeight.w700),
          ),
        ),
      ],
    );
    final subtitle = Row(
      children: [
        const Icon(Icons.info_outline_rounded, size: 15, color: muted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            ref.watch(accountProvider) == null
                ? 'Dữ liệu mô phỏng trên trình duyệt này'
                : 'Supabase · Dữ liệu đơn và vé',
            style: label(context, 13, color: muted, weight: FontWeight.w400),
          ),
        ),
      ],
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ThemeModeButton(),
        IconButton.outlined(
          tooltip: 'Làm mới dữ liệu',
          icon: const Icon(Icons.refresh_rounded, size: 21),
          onPressed: () => refreshData(ref),
          style: IconButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.surface,
            side: BorderSide(color: Theme.of(context).colorScheme.outline),
            foregroundColor: Theme.of(context).colorScheme.onSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            minimumSize: const Size(42, 42),
          ),
        ),
        const SizedBox(width: 10),
        if (small)
          IconButton.filled(
            tooltip: 'Tạo sự kiện',
            onPressed: () => editEvent(context, ref),
            icon: const Icon(Icons.add),
          )
        else
          FilledButton.icon(
            onPressed: () => editEvent(context, ref),
            icon: const Icon(Icons.add_rounded, size: 21),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 17),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            label: const Text('Tạo sự kiện'),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  if (!small) ...[const SizedBox(height: 4), subtitle],
                ],
              ),
            ),
            actions,
          ],
        ),
        if (small) ...[const SizedBox(height: 6), subtitle],
      ],
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.section, required this.drawer});
  final AdminSection section;
  final bool drawer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider);
    void go(String path) {
      if (drawer) Scaffold.of(context).closeDrawer();
      context.go(path);
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          right: BorderSide(color: Theme.of(context).colorScheme.outline),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(9, 30, 0, 40),
                    child: const EventHubBrand(),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 14, bottom: 12),
                    child: Text(
                      'QUẢN LÝ',
                      style: label(
                        context,
                        11,
                        color: muted,
                        weight: FontWeight.w600,
                      ).copyWith(letterSpacing: 1.1),
                    ),
                  ),
                  for (final item in AdminSection.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Material(
                        color: item == section
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => go(item.path),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 13,
                              horizontal: 14,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  item.icon,
                                  size: 21,
                                  color: item == section
                                      ? Theme.of(context)
                                            .colorScheme
                                            .onPrimaryContainer
                                      : Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: label(
                                      context,
                                      15,
                                      color: item == section
                                          ? Theme.of(context)
                                                .colorScheme
                                                .onPrimaryContainer
                                          : Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                      weight: item == section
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
                    ),
                  if (account != null)
                    TextButton.icon(
                      onPressed: () {
                        if (drawer) Scaffold.of(context).closeDrawer();
                        context.push('/profile');
                      },
                      icon: const Icon(Icons.person_outline),
                      label: const Text('Hồ sơ cá nhân'),
                    ),
                  if (account?.isAdmin == true)
                    TextButton.icon(
                      onPressed: () => go('/check-in'),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Check-in'),
                    ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: line),
                  ),
                  TextButton(
                    onPressed: () => go('/discovery'),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant,
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 12,
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.phone_iphone_outlined, size: 20),
                        SizedBox(width: 12),
                        Expanded(child: Text('Mở ứng dụng')),
                        Icon(Icons.arrow_outward_rounded, size: 17),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 7),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: const Color(0xffe6e5ff),
                    child: Text(
                      'QT',
                      style: label(
                        context,
                        14,
                        color: brand,
                        weight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quản trị viên',
                          style: label(context, 14, weight: FontWeight.w600),
                        ),
                        Text(
                          account == null ? 'Chế độ demo' : 'Đã đăng nhập',
                          style: label(context, 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                  if (account != null)
                    IconButton(
                      tooltip: 'Đăng xuất',
                      icon: const Icon(Icons.logout_rounded),
                      onPressed: account.signOut,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
