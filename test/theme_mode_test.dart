import 'package:eventhub_app/app/app.dart';
import 'package:eventhub_app/app/router/app_router.dart';
import 'package:eventhub_app/app/theme/app_theme.dart';
import 'package:eventhub_app/features/admin/presentation/admin_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    appRouter.go('/discovery');
  });

  testWidgets('theme choice persists and is available in admin', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: EventHubApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Giao diện sáng tối'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tối'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    expect(
      Theme.of(tester.element(find.text('Khám phá sự kiện'))).brightness,
      Brightness.dark,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const ProviderScope(child: EventHubApp()));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.dark,
          home: const AdminPage(section: AdminSection.overview),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Giao diện sáng tối'), findsOneWidget);
    await tester.tap(find.byTooltip('Giao diện sáng tối'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sáng'));
    await tester.pumpAndSettle();
    expect(find.text('Tổng quan'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const ProviderScope(child: EventHubApp()));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
  });
}
