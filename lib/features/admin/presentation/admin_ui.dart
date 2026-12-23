import 'package:eventhub_app/core/theme/app_colors.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/presentation/utils/discovery_filters.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const ink = Color(0xff191e35);
const muted = Color(0xff667086);
const line = Color(0xffe6e9f1);
const brand = AppColors.primary;
const aqua = Color(0xff12b5a3);
const amber = Color(0xffffa44d);
const soft = Color(0xfff7f8fc);

TextStyle label(
  BuildContext context,
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w500,
}) => TextStyle(
  fontSize: size,
  height: 1.35,
  color: color == null || color == ink
      ? Theme.of(context).colorScheme.onSurface
      : color == muted
      ? Theme.of(context).colorScheme.onSurfaceVariant
      : color,
  fontWeight: weight,
  letterSpacing: size >= 18 ? -.55 : 0,
);

String amount(int n) => n == 0 ? '0 ₫' : formatVnd(n);
String digits(int n) => n.toString().padLeft(2, '0');
String day(DateTime value) {
  final date = value.toLocal();
  return '${digits(date.day)}/${digits(date.month)}';
}

String stamp(DateTime value) {
  final date = value.toLocal();
  return '${day(date)}/${date.year} · ${digits(date.hour)}:${digits(date.minute)}';
}

bool matches(String input, String words) {
  final target = normalizeEventSearchText(words);
  return normalizeEventSearchText(input).split(' ').every(target.contains);
}

class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Theme.of(context).colorScheme.outline),
      boxShadow: const [
        BoxShadow(
          color: Color(0x03122454),
          blurRadius: 5,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: child,
  );
}

class EventImage extends StatelessWidget {
  const EventImage(this.event, {super.key});
  final Event event;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: SizedBox(
      width: 62,
      height: 44,
      child: event.bannerAssetPath == null
          ? const ColoredBox(
              color: AppColors.softIndigo,
              child: Icon(Icons.image_outlined, color: brand),
            )
          : Image.asset(
              event.bannerAssetPath!,
              fit: BoxFit.cover,
              cacheWidth: 180,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.image_outlined, color: brand),
            ),
    ),
  );
}

class AdminSearch extends StatelessWidget {
  const AdminSearch({
    required this.hint,
    required this.onChanged,
    required this.controller,
    super.key,
  });
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    style: label(context, 14),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: label(context, 14, color: muted, weight: FontWeight.w400),
      prefixIcon: const Icon(Icons.search_rounded, size: 21, color: muted),
      isDense: true,
      fillColor: Theme.of(context).colorScheme.surface,
      contentPadding: const EdgeInsets.symmetric(vertical: 13),
      suffixIcon: controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Xóa tìm kiếm',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () {
                controller.clear();
                onChanged('');
              },
            ),
    ),
  );
}

class NoResults extends StatelessWidget {
  const NoResults(this.title, {this.action, this.onTap, super.key});
  final String title;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 38),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inbox_outlined, size: 34, color: muted),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: label(context, 15, color: muted),
          ),
          if (action != null)
            TextButton(onPressed: onTap, child: Text(action!)),
        ],
      ),
    ),
  );
}

class OrderEmpty extends StatelessWidget {
  const OrderEmpty({super.key});
  @override
  Widget build(BuildContext context) => NoResults(
    'Chưa có đơn đặt vé.',
    action: 'Mở ứng dụng để đặt vé',
    onTap: () => context.go('/discovery'),
  );
}
