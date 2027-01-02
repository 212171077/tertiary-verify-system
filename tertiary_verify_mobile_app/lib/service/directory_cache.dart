import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

/// Last successful public directory response, not a new accreditation decision.
class DirectorySnapshot<T> {
  final List<T> items;
  final DateTime checkedAt;
  final bool isCached;

  DirectorySnapshot({
    required List<T> items,
    required this.checkedAt,
    required this.isCached,
  }) : items = List<T>.unmodifiable(items);
}

abstract class DirectoryCacheStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> remove();
}

/// Native bridge stores this in the app's private, local-only data area.
class NativeDirectoryCacheStore implements DirectoryCacheStore {
  static const channel = MethodChannel('tertiary_verify/local_data');
  static const key = 'public-directory-v1';
  static const _ioTimeout = Duration(seconds: 2);

  @override
  Future<String?> read() =>
      channel.invokeMethod<String>('read', {'key': key}).timeout(_ioTimeout);

  @override
  Future<void> write(String value) => channel
      .invokeMethod<void>('write', {'key': key, 'value': value})
      .timeout(_ioTimeout);

  @override
  Future<void> remove() =>
      channel.invokeMethod<void>('remove', {'key': key}).timeout(_ioTimeout);
}

class CachedDirectoryPayload {
  final List<dynamic> payload;
  final DateTime checkedAt;

  const CachedDirectoryPayload(this.payload, this.checkedAt);
}

/// Bounded, best-effort cache for public, read-only directory queries.
/// Never put reports, user details, contact messages or failed responses here.
class DirectoryCache {
  static const maxAge = Duration(days: 30);
  static const maxEntries =
      52; // Two catalogues plus recent course-detail lists.
  static const maxBytes = 8 * 1024 * 1024;

  final DirectoryCacheStore store;
  final DateTime Function() now;
  Future<void>? _pending;

  DirectoryCache({DirectoryCacheStore? store, DateTime Function()? now})
    : store = store ?? NativeDirectoryCacheStore(),
      now = now ?? DateTime.now;

  /// Treat each absolute endpoint URI as a distinct source. In particular, a
  /// local/test server cannot read cached production responses.
  Future<T> _serial<T>(Future<T> Function() action) {
    final previous = _pending;
    final result = previous == null
        ? Future<T>.sync(action)
        : previous.then((_) => action());
    late Future<void> next;
    next = result
        .then<void>((_) {}, onError: (Object _, StackTrace _) {})
        .whenComplete(() {
          if (identical(_pending, next)) _pending = null;
        });
    _pending = next;
    return result;
  }

  static bool _isPublicDirectory(Uri uri) {
    if (!(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty ||
        uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty ||
        uri.userInfo.isNotEmpty) {
      return false;
    }
    final paths = uri.pathSegments;
    if (paths.isEmpty) return false;
    return paths.last == 'find_accredited_institutions' ||
        paths.last == 'find_accredited_courses' ||
        (paths.length >= 2 &&
            paths[paths.length - 2] == 'find_institution_course' &&
            (int.tryParse(paths.last) ?? 0) > 0);
  }

  static bool _isDetail(String key) =>
      Uri.parse(key).pathSegments.length >= 2 &&
      Uri.parse(
            key,
          ).pathSegments.elementAt(Uri.parse(key).pathSegments.length - 2) ==
          'find_institution_course';

  Future<Map<String, CachedDirectoryPayload>> _readEntries() async {
    try {
      final raw = await store.read();
      if (raw == null ||
          raw.length > maxBytes ||
          utf8.encode(raw).length > maxBytes) {
        return {};
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map ||
          decoded['version'] != 1 ||
          decoded['entries'] is! Map) {
        return {};
      }
      final cutoff = now().toUtc();
      final entries = <String, CachedDirectoryPayload>{};
      for (final entry in (decoded['entries'] as Map).entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is! String || value is! Map) continue;
        final uri = Uri.tryParse(key);
        if (uri == null || !_isPublicDirectory(uri)) continue;
        final time = value['checkedAt'];
        final checkedAt = time is String
            ? DateTime.tryParse(time)?.toUtc()
            : null;
        final payload = value['payload'];
        if (checkedAt == null ||
            checkedAt.isAfter(cutoff) ||
            cutoff.difference(checkedAt) > maxAge ||
            payload is! List) {
          continue;
        }
        entries[key] = CachedDirectoryPayload(payload, checkedAt);
      }
      return entries;
    } on Object {
      // Corrupt, unavailable or unwritable storage must not break live browsing.
      return {};
    }
  }

  String _encode(Map<String, CachedDirectoryPayload> entries) => jsonEncode({
    'version': 1,
    'entries': entries.map(
      (key, value) => MapEntry(key, {
        'checkedAt': value.checkedAt.toUtc().toIso8601String(),
        'payload': value.payload,
      }),
    ),
  });

  Future<void> _persist(
    Map<String, CachedDirectoryPayload> entries,
    String protectedKey,
  ) async {
    // Prefer retaining the catalogues; drop least-recently-checked detail
    // lists first. An oversized response is never presented as a truncated,
    // apparently complete list.
    final candidates = entries.keys.where((key) => key != protectedKey).toList()
      ..sort((a, b) {
        if (_isDetail(a) != _isDetail(b)) return _isDetail(a) ? -1 : 1;
        return entries[a]!.checkedAt.compareTo(entries[b]!.checkedAt);
      });
    while (entries.length > maxEntries && candidates.isNotEmpty) {
      entries.remove(candidates.removeAt(0));
    }
    var encoded = _encode(entries);
    while (utf8.encode(encoded).length > maxBytes && candidates.isNotEmpty) {
      entries.remove(candidates.removeAt(0));
      encoded = _encode(entries);
    }
    if (utf8.encode(encoded).length > maxBytes) {
      entries.remove(protectedKey);
      encoded = _encode(entries);
    }
    try {
      if (entries.isEmpty) {
        await store.remove();
      } else {
        await store.write(encoded);
      }
    } on Object {
      // Best effort only: a failed disk write must not hide fresh server data.
    }
  }

  Future<CachedDirectoryPayload?> read(Uri uri) async {
    if (!_isPublicDirectory(uri)) return null;
    return _serial(() async => (await _readEntries())[uri.toString()]);
  }

  Future<void> save(Uri uri, List<dynamic> payload, DateTime checkedAt) async {
    if (!_isPublicDirectory(uri)) return;
    await _serial(() async {
      final entries = await _readEntries();
      final key = uri.toString();
      final previous = entries[key];
      // An older overlapping response must not overwrite a newer snapshot.
      if (previous != null && previous.checkedAt.isAfter(checkedAt)) return;
      final candidate = CachedDirectoryPayload(payload, checkedAt.toUtc());
      final candidateSize = utf8.encode(_encode({key: candidate})).length;
      if (candidateSize > maxBytes) {
        // Forget the older response, but preserve other catalogues.
        entries.remove(key);
      } else {
        entries[key] = candidate;
      }
      await _persist(entries, key);
    });
  }

  Future<void> invalidate(Uri uri) async {
    if (!_isPublicDirectory(uri)) return;
    await _serial(() async {
      final entries = await _readEntries();
      if (entries.remove(uri.toString()) != null) {
        await _persist(entries, '');
      }
    });
  }

  Future<void> clear() => _serial(() async {
    try {
      await store.remove();
    } on Object {
      // Missing storage is equivalent to an empty cache.
    }
  });
}
