import 'dart:async';
import 'dart:convert';

import 'package:eventhub_app/features/offline/network_failure.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class CacheBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<Map<String, String>> readAll();
}

class SecureCacheBackend implements CacheBackend {
  const SecureCacheBackend(this.storage);
  final FlutterSecureStorage storage;
  @override
  Future<String?> read(String key) => storage.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => storage.delete(key: key);
  @override
  Future<Map<String, String>> readAll() => storage.readAll();
}

class OfflineState {
  const OfflineState({this.usingCache = false, this.cachedAt});
  final bool usingCache;
  final DateTime? cachedAt;
}

final offlineCacheProvider = Provider<UserCache?>((ref) => null);

/// Authenticated, account-scoped, encrypted snapshots; never fallback on RLS errors.
class UserCache {
  UserCache(this.userId, this.backend, {DateTime Function()? now})
    : _now = now ?? DateTime.now;
  final String userId;
  final CacheBackend backend;
  final DateTime Function() _now;
  final status = ValueNotifier(const OfflineState());
  final _generations = <String, int>{};
  static const maxAge = Duration(days: 7);
  String get _prefix => 'eventhub.cloud.v1.$userId.';
  String _key(String name) => '$_prefix$name';

  Future<void> write(String name, Object? value) async {
    final payload = jsonEncode({
      'saved_at': _now().toUtc().toIso8601String(),
      'value': value,
    });
    await backend.write(_key(name), payload);
  }

  Future<({dynamic value, DateTime savedAt})?> read(
    String name, {
    bool allowExpired = false,
  }) async {
    final raw = await backend.read(_key(name));
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final date = DateTime.parse(json['saved_at'] as String).toLocal();
      final age = _now().difference(date);
      if (!allowExpired && (age.isNegative || age > maxAge)) return null;
      return (value: json['value'], savedAt: date);
    } catch (_) {
      return null;
    }
  }

  Future<T> readThrough<T>({
    required String name,
    required Future<T> Function() fetch,
    required Object? Function(T value) encode,
    required T Function(dynamic value) decode,
  }) async {
    final generation = (_generations[name] ?? 0) + 1;
    _generations[name] = generation;
    try {
      final value = await fetch().timeout(const Duration(seconds: 12));
      if (_generations[name] == generation) {
        try {
          await write(name, encode(value));
        } catch (_) {
          /* Online reads remain usable. */
        }
      }
      status.value = const OfflineState();
      return value;
    } catch (error) {
      if (!isNetworkFailure(error)) rethrow;
      final snapshot = await read(name);
      if (snapshot == null) rethrow;
      try {
        final value = decode(snapshot.value);
        status.value = OfflineState(
          usingCache: true,
          cachedAt: snapshot.savedAt,
        );
        return value;
      } catch (_) {
        rethrow;
      }
    }
  }

  Future<void> clear() async {
    final all = await backend.readAll();
    for (final key in all.keys.where((key) => key.startsWith(_prefix))) {
      // Keep unsent edits encrypted for the same account; discard other snapshots.
      if (key == _key('pending.edits')) continue;
      await backend.delete(key);
    }
    status.value = const OfflineState();
  }
}
