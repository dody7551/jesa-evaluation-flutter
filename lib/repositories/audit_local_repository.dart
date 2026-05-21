import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/history_item.dart';
import '../services/audit_progress_service.dart';
import '../services/question_service.dart';

/// Local audit lifecycle helpers: tombstones for removed history rows and
/// orchestrated cleanup of related on-device data.
class AuditLocalRepository extends ChangeNotifier {
  AuditLocalRepository._();
  static final AuditLocalRepository instance = AuditLocalRepository._();

  static const String _kDeletedIds  = 'audit_deleted_ids_v1';
  static const String _kDeletedKeys = 'audit_deleted_keys_v1';

  SharedPreferences? _prefs;
  final Set<int> _deletedIds = {};
  final Set<String> _deletedKeys = {};

  Future<void> load(SharedPreferences prefs) async {
    _prefs = prefs;
    _deletedIds
      ..clear()
      ..addAll(_readIntList(prefs.getStringList(_kDeletedIds)));
    _deletedKeys
      ..clear()
      ..addAll(prefs.getStringList(_kDeletedKeys) ?? const []);
    notifyListeners();
  }

  static Set<int> _readIntList(List<String>? raw) {
    if (raw == null) return {};
    return raw.map(int.tryParse).whereType<int>().toSet();
  }

  /// Stable fallback key when [HistoryItem.id] is missing.
  static String itemKey(HistoryItem item) =>
      '${item.id ?? ''}|${item.username ?? ''}|${item.siteName ?? ''}|${item.createdAt}';

  bool isDeleted(HistoryItem item) {
    final id = item.id;
    if (id != null && _deletedIds.contains(id)) return true;
    return _deletedKeys.contains(itemKey(item));
  }

  List<HistoryItem> filterVisible(Iterable<HistoryItem> items) =>
      items.where((i) => !isDeleted(i)).toList(growable: false);

  /// Removes an audit from local history and clears related on-device data.
  ///
  /// Backend deletion is best-effort; local tombstone is always applied so the
  /// row stays hidden even offline.
  Future<void> deleteAudit(
    HistoryItem item, {
    QuestionService? questionService,
  }) async {
    final id = item.id;
    if (id != null) {
      _deletedIds.add(id);
      try {
        await (questionService ?? QuestionService()).deleteAudit(id);
      } catch (e) {
        debugPrint('[AuditLocalRepository] backend delete ignored: $e');
      }
    } else {
      _deletedKeys.add(itemKey(item));
    }

    await _clearRelatedLocalData(item);
    await _persist();
    notifyListeners();
  }

  Future<void> _clearRelatedLocalData(HistoryItem item) async {
    final username = item.username ?? '';
    final site     = item.siteName ?? '';
    if (username.isNotEmpty && site.isNotEmpty) {
      await AuditProgressService.clearIfMatching(
        username: username,
        site:     site,
      );
    }
  }

  Future<void> _persist() async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      await prefs.setStringList(
        _kDeletedIds,
        _deletedIds.map((e) => e.toString()).toList(growable: false),
      );
      await prefs.setStringList(
        _kDeletedKeys,
        _deletedKeys.toList(growable: false),
      );
    } catch (e) {
      debugPrint('[AuditLocalRepository] persist failed: $e');
    }
  }
}
