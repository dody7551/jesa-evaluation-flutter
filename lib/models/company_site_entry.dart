/// One row from GET /api/companies/{company}/sites
class CompanySiteEntry {
  final String  site;
  final String? entity;

  const CompanySiteEntry({
    required this.site,
    this.entity,
  });

  /// Accepts legacy [String] items or `{ "site": "...", "entity": "..." }`.
  factory CompanySiteEntry.fromJson(dynamic json) {
    if (json is String) {
      final s = json.trim();
      return CompanySiteEntry(site: s, entity: null);
    }
    if (json is Map) {
      final m = Map<String, dynamic>.from(json);
      final site = (m['site']?.toString() ?? '').trim();
      final rawEntity = m['entity']?.toString().trim();
      return CompanySiteEntry(
        site: site,
        entity: (rawEntity == null || rawEntity.isEmpty) ? null : rawEntity,
      );
    }
    return const CompanySiteEntry(site: '');
  }
}
