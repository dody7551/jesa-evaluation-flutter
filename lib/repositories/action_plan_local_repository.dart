import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/action_plan_item.dart';

/// V1 local persistence via [SharedPreferences] (JSON blob).
///
/// Replace with a remote implementation (Spring Boot REST) later: same
/// [ActionPlanItem.toJson] / `fromJson` contract can feed API DTOs.
class ActionPlanLocalRepository extends ChangeNotifier {
  ActionPlanLocalRepository._();
  static final ActionPlanLocalRepository instance =
      ActionPlanLocalRepository._();

  static const String storageKey = 'action_plan_items_v1';

  SharedPreferences? _prefs;
  final List<ActionPlanItem> _items = [];

  Future<void> load(SharedPreferences prefs) async {
    _prefs = prefs;
    _items.clear();
    final raw = prefs.getString(storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final e in decoded) {
          if (e is Map) {
            try {
              final m = Map<String, dynamic>.from(e);
              final id = m['id'] as String?;
              if (id == null || id.isEmpty) continue;
              _items.add(ActionPlanItem.fromJson(m));
            } catch (err) {
              debugPrint('[ActionPlanLocalRepository] skip row: $err');
            }
          }
        }
      } catch (e) {
        debugPrint('[ActionPlanLocalRepository] load failed: $e');
      }
    }
    notifyListeners();
  }

  List<ActionPlanItem> itemsForAxe(String axeName) {
    final out = _items.where((e) => e.axeName == axeName).toList();
    out.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return out;
  }

  /// All items (e.g. future global AI summary export).
  List<ActionPlanItem> get allItems => List.unmodifiable(_items);

  String _newId() {
    final r = math.Random();
    return 'ap_${DateTime.now().microsecondsSinceEpoch}_${r.nextInt(999999)}';
  }

  Future<void> addForAxe(
    String axeName, {
    String recommendation = '',
    String responsible = '',
    DateTime? deadline,
    int completionPercent = 0,
  }) async {
    final item = ActionPlanItem(
      id: _newId(),
      axeName: axeName,
      recommendation: recommendation,
      responsible: responsible,
      deadline: deadline ?? DateTime.now().add(const Duration(days: 14)),
      completionPercent: ActionPlanItem.normalizeCompletion(completionPercent),
      createdAt: DateTime.now(),
      pendingFirstSave: true,
    );
    _items.add(item);
    await _persist();
    notifyListeners();
  }

  Future<void> update(ActionPlanItem item) async {
    final i = _items.indexWhere((e) => e.id == item.id);
    if (i < 0) return;
    final stored = item.copyWith(pendingFirstSave: false);
    _items[i] = stored;
    await _persist();
    notifyListeners();
  }

  Future<void> delete(String id) async {
    _items.removeWhere((e) => e.id == id);
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      final encoded =
          jsonEncode(_items.map((e) => e.toJson()).toList(growable: false));
      await prefs.setString(storageKey, encoded);
    } catch (e) {
      debugPrint('[ActionPlanLocalRepository] persist failed: $e');
    }
  }
}
