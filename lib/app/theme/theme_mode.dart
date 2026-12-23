import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _themeKey = 'eventhub_theme_mode';
final themeModeProvider = AsyncNotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

class ThemeModeController extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() async {
    try {
      final value = await SharedPreferencesAsync().getString(_themeKey);
      return ThemeMode.values.where((mode) => mode.name == value).firstOrNull ??
          ThemeMode.system;
    } catch (_) {
      return ThemeMode.system;
    }
  }

  Future<void> select(ThemeMode mode) async {
    await future;
    state = AsyncData(mode);
    try {
      await SharedPreferencesAsync().setString(_themeKey, mode.name);
    } catch (_) {
      // The selected mode remains active for this session if storage is unavailable.
    }
  }
}

class ThemeModeButton extends ConsumerWidget {
  const ThemeModeButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    return PopupMenuButton<ThemeMode>(
      tooltip: 'Giao diện sáng tối',
      icon: Icon(
        Theme.of(context).brightness == Brightness.dark
            ? Icons.dark_mode_outlined
            : Icons.light_mode_outlined,
      ),
      onSelected: (value) => ref.read(themeModeProvider.notifier).select(value),
      itemBuilder: (context) => [
        for (final option in [
          (ThemeMode.system, Icons.brightness_auto_outlined, 'Theo thiết bị'),
          (ThemeMode.light, Icons.light_mode_outlined, 'Sáng'),
          (ThemeMode.dark, Icons.dark_mode_outlined, 'Tối'),
        ])
          PopupMenuItem(
            value: option.$1,
            child: Row(
              children: [
                Icon(option.$2),
                const SizedBox(width: 12),
                Expanded(child: Text(option.$3)),
                if (mode == option.$1) const Icon(Icons.check, size: 18),
              ],
            ),
          ),
      ],
    );
  }
}
