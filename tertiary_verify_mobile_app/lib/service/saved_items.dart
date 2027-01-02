import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../model/course_detail.dart';
import '../model/institution.dart';
import 'tertiary_verify_service.dart';

/// Only bookmark identities and display labels are saved. Accreditation status,
/// contacts, report information and images are deliberately not persisted here.
class SavedItem {
  const SavedItem({
    required this.kind,
    required this.key,
    required this.name,
    this.institutionId,
    this.type = '',
    this.level = '',
  });

  final String kind;
  final String key;
  final String name;
  final int? institutionId;
  final String type;
  final String level;

  factory SavedItem.institution(Institution value) => SavedItem(
    kind: 'institution',
    key: 'institution:${value.id}',
    name: value.name,
    institutionId: value.id,
  );

  factory SavedItem.course(CourseDetail value) => SavedItem(
    kind: 'course',
    key: 'course:${jsonEncode([value.name, value.type, value.level])}',
    name: value.name,
    type: value.type,
    level: value.level,
  );

  factory SavedItem.fromJson(Map<String, dynamic> json) {
    final kind = json['kind'];
    final name = json['name'];
    if (name is! String || name.trim().isEmpty || name.length > 1000) {
      throw const FormatException('Invalid bookmark name');
    }
    if (kind == 'institution' && json['institutionId'] is int) {
      final id = json['institutionId'] as int;
      if (id <= 0) throw const FormatException('Invalid institution');
      return SavedItem(
        kind: kind,
        key: 'institution:$id',
        name: name,
        institutionId: id,
      );
    }
    if (kind == 'course' && json['type'] is String && json['level'] is String) {
      final type = json['type'] as String;
      final level = json['level'] as String;
      if (type.length > 500 || level.length > 100) {
        throw const FormatException('Invalid qualification');
      }
      return SavedItem(
        kind: kind,
        key: 'course:${jsonEncode([name, type, level])}',
        name: name,
        type: type,
        level: level,
      );
    }
    throw const FormatException('Invalid bookmark');
  }

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'name': name,
    'institutionId': institutionId,
    'type': type,
    'level': level,
  };
}

class SavedItemsStore extends ChangeNotifier {
  SavedItemsStore();
  static final instance = SavedItemsStore();
  static const _channel = MethodChannel('tertiary_verify/local_data');
  static const _storageKey = 'student-bookmarks-v1';
  static const maxItems = 200;

  String? _host;
  List<SavedItem> _items = [];
  Future<void>? _loading;
  bool _ready = false;
  bool _busy = false;
  bool _unavailable = false;

  List<SavedItem> get items => List.unmodifiable(_items);
  bool get ready => _ready;
  bool get busy => _busy;
  bool get unavailable => _unavailable;
  bool contains(SavedItem item) => _items.any((entry) => entry.key == item.key);

  Future<void> load() {
    final host = TertiaryVerifyService.hostName;
    if (_host == host && _ready) return Future.value();
    if (_host == host && _loading != null) return _loading!;
    _host = host;
    _ready = false;
    _items = [];
    _unavailable = false;
    return _loading = _read(host);
  }

  Future<void> _read(String host) async {
    try {
      final raw = await _channel
          .invokeMethod<String>('read', {'key': _storageKey})
          .timeout(const Duration(seconds: 3));
      if (_host != host) return;
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is! Map || decoded['version'] != 1) {
          throw const FormatException('Invalid bookmarks');
        }
        if (decoded['host'] == host) {
          final rows = decoded['items'];
          if (rows is! List || rows.length > maxItems) {
            throw const FormatException('Invalid bookmarks');
          }
          final byKey = <String, SavedItem>{};
          for (final row in rows) {
            final item = SavedItem.fromJson(
              Map<String, dynamic>.from(row as Map),
            );
            byKey[item.key] = item;
          }
          _items = byKey.values.toList();
        }
      }
    } catch (_) {
      if (_host != host) return;
      _unavailable = true;
    } finally {
      if (_host == host) {
        _ready = true;
        _loading = null;
        notifyListeners();
      }
    }
  }

  Future<void> reload() async {
    _ready = false;
    await load();
  }

  Future<bool> toggle(SavedItem item) async {
    await load();
    if (_busy || _unavailable) return false;
    final next = [..._items];
    final index = next.indexWhere((entry) => entry.key == item.key);
    if (index >= 0) {
      next.removeAt(index);
    } else {
      if (next.length >= maxItems) return false;
      next.insert(0, item);
    }
    return _persist(next);
  }

  Future<bool> clear() async {
    await load();
    if (_busy) return false;
    // Explicit user-directed reset also recovers a malformed local document.
    _busy = true;
    notifyListeners();
    try {
      await _channel
          .invokeMethod<void>('remove', {'key': _storageKey})
          .timeout(const Duration(seconds: 3));
      _items = [];
      _unavailable = false;
      return true;
    } catch (_) {
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> _persist(List<SavedItem> next) async {
    final host = _host;
    _busy = true;
    notifyListeners();
    try {
      await _channel
          .invokeMethod<void>('write', {
            'key': _storageKey,
            'value': jsonEncode({
              'version': 1,
              'host': host,
              'items': next.map((item) => item.toJson()).toList(),
            }),
          })
          .timeout(const Duration(seconds: 3));
      if (_host != host) return false;
      _items = next;
      return true;
    } catch (_) {
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
