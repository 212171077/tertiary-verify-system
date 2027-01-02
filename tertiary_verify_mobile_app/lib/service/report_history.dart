import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

enum ReportKind { institution, course }

class ReportReference {
  const ReportReference({
    required this.reference,
    required this.kind,
    required this.submittedAt,
  });

  final String reference;
  final ReportKind kind;
  final DateTime submittedAt;

  // New server-issued references are 32 hex characters. Allow a bounded
  // alphanumeric ref with hyphens for backwards-compatible server responses.
  static bool isValidReference(String value) =>
      RegExp(r'^[A-Za-z0-9-]{6,128}$').hasMatch(value);

  Map<String, Object> toJson() => {
    'reference': reference,
    'kind': kind.name,
    'submittedAt': submittedAt.toUtc().toIso8601String(),
  };

  factory ReportReference.fromJson(Object? value) {
    if (value is! Map ||
        value['reference'] is! String ||
        value['kind'] is! String ||
        value['submittedAt'] is! String) {
      throw const FormatException('Invalid saved report');
    }
    final reference = value['reference'] as String;
    if (!isValidReference(reference)) {
      throw const FormatException('Invalid saved report reference');
    }
    return ReportReference(
      reference: reference,
      kind: ReportKind.values.byName(value['kind'] as String),
      submittedAt: DateTime.parse(value['submittedAt'] as String).toUtc(),
    );
  }
}

/// Storage contains only acknowledgement references, type, and submission
/// time. The Android implementation encrypts with a device-specific Keystore
/// key and excludes ciphertext from backup; iOS uses device-only Keychain.
/// There is no account, telemetry, or server-side history.
class ReportHistory {
  static const channel = MethodChannel('tertiary_verify/report_history');
  static Future<void>? _pending;
  static const _maxRecords = 1000;
  static const _storageTimeout = Duration(seconds: 5);

  static Future<T?> _invoke<T>(String method, [Object? arguments]) =>
      channel.invokeMethod<T>(method, arguments).timeout(_storageTimeout);

  static Future<T> _serialized<T>(Future<T> Function() action) async {
    while (_pending != null) {
      await _pending;
    }
    final done = Completer<void>();
    _pending = done.future;
    try {
      return await action();
    } finally {
      // Failures release the lock so future operations can recover.
      _pending = null;
      done.complete();
    }
  }

  static Future<List<ReportReference>> _read() async {
    final raw = await _invoke<String>('read');
    if (raw == null) return [];
    final payload = jsonDecode(raw);
    if (payload is! Map ||
        payload['version'] != 1 ||
        payload['reports'] is! List ||
        (payload['reports'] as List).length > _maxRecords) {
      throw const FormatException('Invalid saved reports');
    }
    final records = (payload['reports'] as List)
        .map(ReportReference.fromJson)
        .toList();
    records.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    return records;
  }

  static Future<void> _write(List<ReportReference> records) async {
    if (records.isEmpty) {
      await _invoke<void>('clear');
      return;
    }
    await _invoke<void>(
      'write',
      jsonEncode({
        'version': 1,
        'reports': records.map((r) => r.toJson()).toList(),
      }),
    );
  }

  static Future<List<ReportReference>> load() =>
      _serialized(() async => List.unmodifiable(await _read()));

  static Future<void> save(
    String reference,
    ReportKind kind, {
    DateTime? submittedAt,
  }) => _serialized(() async {
    final clean = reference.trim();
    if (!ReportReference.isValidReference(clean)) {
      throw const FormatException('Invalid report reference');
    }
    final current = await _read();
    if (current.any((r) => r.reference.toUpperCase() == clean.toUpperCase())) {
      return;
    }
    if (current.length >= _maxRecords) {
      // Do not silently discard an older reference.
      throw StateError('Report history is full');
    }
    current.add(
      ReportReference(
        reference: clean,
        kind: kind,
        submittedAt: (submittedAt ?? DateTime.now()).toUtc(),
      ),
    );
    await _write(current);
  });

  static Future<void> remove(String reference) => _serialized(() async {
    final current = await _read();
    current.removeWhere(
      (r) => r.reference.toUpperCase() == reference.toUpperCase(),
    );
    await _write(current);
  });

  static Future<void> clear() => _serialized(() => _invoke<void>('clear'));
}
