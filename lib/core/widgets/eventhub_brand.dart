import 'package:eventhub_app/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// The shared EventHub mark used by both the app and the admin dashboard.
class EventHubBrand extends StatelessWidget {
  const EventHubBrand({super.key, this.iconSize = 37, this.fontSize = 23});

  final double iconSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: iconSize,
        height: iconSize,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(iconSize * 11 / 37),
          gradient: const LinearGradient(
            colors: [Color(0xff7661fd), AppColors.primary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Transform.rotate(
          angle: -.25,
          child: Icon(
            Icons.local_activity_rounded,
            size: iconSize * 25 / 37,
            color: Colors.white,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          'EventHub',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: fontSize,
            height: 1.35,
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w800,
            letterSpacing: -.55,
          ),
        ),
      ),
    ],
  );
}
