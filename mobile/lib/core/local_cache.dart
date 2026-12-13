import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight local cache built on top of [SharedPreferences] so cold starts render
/// previously loaded data instantly (stale-while-revalidate) and survive offline boots.
class LocalCache {
  LocalCache(this._prefs);

  static const String _prefix = 'ishchi_cache_v1_';

  final SharedPreferences _prefs;

  String _userKey(int userId, String key) => '${_prefix}u${userId}_$key';
  String _sharedKey(String key) => '${_prefix}shared_$key';

  Map<String, dynamic>? readUserMap(int userId, String key) =>
      _decodeMap(_prefs.getString(_userKey(userId, key)));

  Future<void> writeUserMap(int userId, String key, Map<String, dynamic> value) async {
    try {
      await _prefs.setString(_userKey(userId, key), jsonEncode(value));
    } catch (_) {}
  }

  List<Map<String, dynamic>>? readUserList(int userId, String key) =>
      _decodeList(_prefs.getString(_userKey(userId, key)));

  Future<void> writeUserList(int userId, String key, List<Map<String, dynamic>> values) async {
    try {
      await _prefs.setString(_userKey(userId, key), jsonEncode(values));
    } catch (_) {}
  }

  Map<String, dynamic>? readSharedMap(String key) =>
      _decodeMap(_prefs.getString(_sharedKey(key)));

  Future<void> writeSharedMap(String key, Map<String, dynamic> value) async {
    try {
      await _prefs.setString(_sharedKey(key), jsonEncode(value));
    } catch (_) {}
  }

  List<Map<String, dynamic>>? readSharedList(String key) =>
      _decodeList(_prefs.getString(_sharedKey(key)));

  Future<void> writeSharedList(String key, List<Map<String, dynamic>> values) async {
    try {
      await _prefs.setString(_sharedKey(key), jsonEncode(values));
    } catch (_) {}
  }

  Future<void> clearUser(int userId) async {
    final prefix = '${_prefix}u${userId}_';
    for (final k in _prefs.getKeys().toList()) {
      if (k.startsWith(prefix)) {
        await _prefs.remove(k);
      }
    }
  }

  Future<void> clearAllDataCache() async {
    for (final k in _prefs.getKeys().toList()) {
      if (k.startsWith(_prefix)) {
        await _prefs.remove(k);
      }
    }
  }

  /// Clears both JSON response cache and cached network images safely.
  Future<void> clearAllWithMedia() async {
    await clearAllDataCache();
    try {
      await DefaultCacheManager().emptyCache();
    } catch (_) {}
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    } catch (_) {}
  }

  int estimateDataCacheBytes() {
    var total = 0;
    for (final k in _prefs.getKeys()) {
      if (k.startsWith(_prefix)) {
        final v = _prefs.get(k);
        if (v is String) {
          total += utf8.encode(v).length;
        }
      }
    }
    return total;
  }

  int cachedKeyCount() => _prefs.getKeys().where((k) => k.startsWith(_prefix)).length;

  Map<String, dynamic>? _decodeMap(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final parsed = jsonDecode(raw);
      return parsed is Map<String, dynamic> ? parsed : null;
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>>? _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final parsed = jsonDecode(raw);
      if (parsed is! List) return null;
      return parsed.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return null;
    }
  }
}
