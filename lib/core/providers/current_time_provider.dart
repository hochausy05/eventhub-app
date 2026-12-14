import 'package:flutter_riverpod/flutter_riverpod.dart';

final currentTimeProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);
