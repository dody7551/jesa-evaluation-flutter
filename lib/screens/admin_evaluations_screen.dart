import 'package:flutter/material.dart';
import '../services/question_service.dart';
import '../utils/score_engine.dart';

class AdminEvaluationsScreen extends StatefulWidget {
  const AdminEvaluationsScreen({super.key});

  @override
  State<AdminEvaluationsScreen> createState() =>
      _AdminEvaluationsScreenState();
}

class _AdminEvaluationsScreenState extends State<AdminEvaluationsScreen> {
  final _service = QuestionService();
  late Future<List<dynamic>> _future;

  String _filterTech = '';
  String _filterSite = '';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _future = _service.fetchEvaluations();
  }

  void _refresh() => setState(() => _future = _service.fetchEvaluations());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return _ErrView(
            message:
                snap.error.toString().replaceFirst('Exception: ', ''),
            onRetry: _refresh,
          );
        }

        final all = snap.data!;

        // Valeurs uniques pour les filtres
        final techs = all
            .map((e) => (e['auditorName'] as String?) ?? '')
            .toSet()
            .where((s) => s.isNotEmpty)
            .toList()
          ..sort();
        final sites = all
            .map((e) => (e['entityName'] as String?) ?? '')
            .toSet()
            .where((s) => s.isNotEmpty)
            .toList()
          ..sort();

        // Filtrage
        var filtered = all.where((e) {
          final tech = (e['auditorName'] as String?) ?? '';
          final site = (e['entityName'] as String?) ?? '';
          final techMatch =
              _filterTech.isEmpty || tech == _filterTech;
          final siteMatch =
              _filterSite.isEmpty || site == _filterSite;
          final searchMatch = _search.isEmpty ||
              tech.toLowerCase().contains(_search.toLowerCase()) ||
              site.toLowerCase().contains(_search.toLowerCase());
          return techMatch && siteMatch && searchMatch;
        }).toList();

        // Tri par date décroissante
        filtered.sort((a, b) {
          final da = (a['createdAt'] as String?) ?? '';
          final db = (b['createdAt'] as String?) ?? '';
          return db.compareTo(da);
        });

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ───────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Évaluations',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1A2B42),
                          ),
                        ),
                        Text(
                          'Historique complet de toutes les évaluations',
                          style: TextStyle(
                              fontSize: 13, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${filtered.length} résultat${filtered.length > 1 ? 's' : ''}',
                    style: const TextStyle(
                        fontSize: 12, color: Colors.black45),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Actualiser',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ── Filtres ───────────────────────────────────────────────
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  // Recherche
                  SizedBox(
                    width: 200,
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Recherche…',
                        prefixIcon: const Icon(Icons.search_rounded,
                            size: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                              color: Colors.black.withAlpha(25)),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                            vertical: 8, horizontal: 12),
                        isDense: true,
                      ),
                      style: const TextStyle(fontSize: 13),
                      onChanged: (v) => setState(() => _search = v),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Filtre technicien
                  _FilterChip(
                    label: 'Technicien',
                    value: _filterTech,
                    options: ['', ...techs],
                    optionLabel: (v) => v.isEmpty ? 'Tous' : v,
                    onChanged: (v) =>
                        setState(() => _filterTech = v ?? ''),
                  ),
                  const SizedBox(width: 10),

                  // Filtre site
                  _FilterChip(
                    label: 'Site',
                    value: _filterSite,
                    options: ['', ...sites],
                    optionLabel: (v) => v.isEmpty ? 'Tous' : v,
                    onChanged: (v) =>
                        setState(() => _filterSite = v ?? ''),
                  ),

                  // Reset filtres
                  if (_filterTech.isNotEmpty ||
                      _filterSite.isNotEmpty ||
                      _search.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    TextButton.icon(
                      onPressed: () => setState(() {
                        _filterTech = '';
                        _filterSite = '';
                        _search = '';
                      }),
                      icon: const Icon(Icons.clear_rounded,
                          size: 14),
                      label: const Text('Réinitialiser',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ── Tableau ───────────────────────────────────────────────
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucune évaluation trouvée.',
                        style:
                            TextStyle(color: Colors.black45),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(12),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => Divider(
                              height: 1,
                              color: Colors.black.withAlpha(10),
                            ),
                            itemBuilder: (_, i) => _EvalTile(
                              eval: filtered[i],
                              rank: i + 1,
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}

// ─── Filtre dropdown ──────────────────────────────────────────────────────────

class _FilterChip extends StatelessWidget {
  final String label;
  final String value;
  final List<String> options;
  final String Function(String) optionLabel;
  final void Function(String?) onChanged;

  const _FilterChip({
    required this.label,
    required this.value,
    required this.options,
    required this.optionLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final active = value.isNotEmpty;
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: active
            ? const Color(0xFF1A3C6E).withAlpha(20)
            : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: active
              ? const Color(0xFF1A3C6E)
              : Colors.black.withAlpha(30),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          hint: Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.black54)),
          icon: const Icon(Icons.expand_more_rounded, size: 16),
          isDense: true,
          style: TextStyle(
            fontSize: 12,
            color: active
                ? const Color(0xFF1A3C6E)
                : Colors.black87,
            fontWeight:
                active ? FontWeight.w700 : FontWeight.normal,
          ),
          items: options
              .map((o) => DropdownMenuItem(
                    value: o,
                    child: Text(optionLabel(o)),
                  ))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

// ─── Ligne évaluation ─────────────────────────────────────────────────────────

class _EvalTile extends StatelessWidget {
  final dynamic eval;
  final int rank;

  const _EvalTile({required this.eval, required this.rank});

  Color _color(double pct) {
    if (pct >= 90) return Colors.green;
    if (pct >= 75) return const Color(0xFF1565C0);
    if (pct >= 50) return Colors.orange;
    return Colors.red;
  }

  String _level(BuildContext context, double pct) {
    final en = Localizations.localeOf(context).languageCode == 'en';
    return industrialMaturityLabelFromPercent(pct, english: en);
  }

  @override
  Widget build(BuildContext context) {
    final pct = (eval['percentage'] as num?)?.toDouble() ?? 0;
    final tech = (eval['auditorName'] as String?) ?? '—';
    final site = (eval['entityName'] as String?) ?? '—';
    final date = (eval['createdAt'] as String?) ?? '';
    final shortDate = date.length >= 10 ? date.substring(0, 10) : date;
    final color = _color(pct);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          // Rang
          SizedBox(
            width: 28,
            child: Text(
              '$rank',
              style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black38,
                  fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 10),

          // Avatar
          CircleAvatar(
            radius: 17,
            backgroundColor: const Color(0xFF1A3C6E).withAlpha(20),
            child: Text(
              tech.isNotEmpty ? tech[0].toUpperCase() : '?',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1A3C6E),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Infos
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tech,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A2B42),
                  ),
                ),
                Text(
                  '$site · $shortDate',
                  style: const TextStyle(
                      fontSize: 11, color: Colors.black45),
                ),
              ],
            ),
          ),

          // Barre progression
          SizedBox(
            width: 80,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: pct / 100,
                minHeight: 6,
                backgroundColor: Colors.black.withAlpha(12),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Badge niveau + %
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${pct.toStringAsFixed(0)}%',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                _level(context, pct),
                style: TextStyle(fontSize: 10, color: color),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Error view ───────────────────────────────────────────────────────────────

class _ErrView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded,
                size: 56, color: Colors.red),
            const SizedBox(height: 16),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}
