import 'package:flutter/material.dart';
import '../services/question_service.dart';
import '../utils/score_engine.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _service = QuestionService();
  late Future<List<dynamic>> _future;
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
          return _ErrorPlaceholder(
            message: snap.error.toString().replaceFirst('Exception: ', ''),
            onRetry: _refresh,
          );
        }

        final evals = snap.data!;

        // Agréger par technicien
        final Map<String, _TechSummary> techMap = {};
        for (final e in evals) {
          final name = (e['auditorName'] as String?) ?? 'Inconnu';
          final pct = (e['percentage'] as num?)?.toDouble() ?? 0;
          final existing = techMap[name];
          if (existing == null) {
            techMap[name] = _TechSummary(name: name, total: 1, sumPct: pct);
          } else {
            techMap[name] = _TechSummary(
              name: name,
              total: existing.total + 1,
              sumPct: existing.sumPct + pct,
            );
          }
        }

        var techs = techMap.values.toList()
          ..sort((a, b) => a.name.compareTo(b.name));

        // Filtre recherche
        if (_search.isNotEmpty) {
          techs = techs
              .where((t) =>
                  t.name.toLowerCase().contains(_search.toLowerCase()))
              .toList();
        }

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
                          'Techniciens',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1A2B42),
                          ),
                        ),
                        Text(
                          'Vue agrégée des performances par technicien',
                          style: TextStyle(
                              fontSize: 13, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filled(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Actualiser',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Recherche ─────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Rechercher un technicien…',
                  prefixIcon:
                      const Icon(Icons.search_rounded, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                        color: Colors.black.withAlpha(25)),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                      vertical: 10, horizontal: 14),
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
            ),
            const SizedBox(height: 16),

            // ── Liste ─────────────────────────────────────────────────
            Expanded(
              child: techs.isEmpty
                  ? const Center(
                      child: Text('Aucun technicien trouvé.',
                          style: TextStyle(color: Colors.black45)))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 4),
                      itemCount: techs.length,
                      itemBuilder: (_, i) =>
                          _TechCard(tech: techs[i]),
                    ),
            ),
          ],
        );
      },
    );
  }
}

// ─── Modèle local ─────────────────────────────────────────────────────────────

class _TechSummary {
  final String name;
  final int total;
  final double sumPct;

  const _TechSummary({
    required this.name,
    required this.total,
    required this.sumPct,
  });

  double get avgPct => total > 0 ? sumPct / total : 0;
}

// ─── Carte technicien ─────────────────────────────────────────────────────────

class _TechCard extends StatelessWidget {
  final _TechSummary tech;
  const _TechCard({required this.tech});

  Color _levelColor(double pct) {
    if (pct >= 90) return Colors.green;
    if (pct >= 75) return const Color(0xFF1565C0);
    if (pct >= 50) return Colors.orange;
    return Colors.red;
  }

  String _levelLabel(BuildContext context, double pct) {
    final en = Localizations.localeOf(context).languageCode == 'en';
    return industrialMaturityLabelFromPercent(pct, english: en);
  }

  @override
  Widget build(BuildContext context) {
    final avg = tech.avgPct;
    final color = _levelColor(avg);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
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
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 26,
            backgroundColor: const Color(0xFF1A3C6E).withAlpha(20),
            child: Text(
              tech.name.isNotEmpty
                  ? tech.name[0].toUpperCase()
                  : '?',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1A3C6E),
              ),
            ),
          ),
          const SizedBox(width: 16),

          // Infos + barre
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tech.name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1A2B42),
                        ),
                      ),
                    ),
                    // Badge niveau
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withAlpha(25),
                        borderRadius: BorderRadius.circular(20),
                        border:
                            Border.all(color: color.withAlpha(80)),
                      ),
                      child: Text(
                        _levelLabel(context, avg),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${tech.total} évaluation${tech.total > 1 ? 's' : ''} · moyenne ${avg.toStringAsFixed(1)}%',
                  style: const TextStyle(
                      fontSize: 12, color: Colors.black45),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: avg / 100,
                    minHeight: 7,
                    backgroundColor: Colors.black.withAlpha(12),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 16),
          // Pourcentage
          Text(
            '${avg.toStringAsFixed(0)}%',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Error placeholder ────────────────────────────────────────────────────────

class _ErrorPlaceholder extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorPlaceholder(
      {required this.message, required this.onRetry});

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
