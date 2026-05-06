import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/question_service.dart';
import 'admin_login_screen.dart';
import 'admin_evaluations_screen.dart';
import 'admin_users_screen.dart';

// ─── Navigation items ─────────────────────────────────────────────────────────

enum _AdminPage { overview, evaluations, users }

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  _AdminPage _page = _AdminPage.overview;
  final _service = QuestionService();

  void _logout() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AdminLoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 720;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      body: isWide
          ? Row(
              children: [
                _Sidebar(
                  current: _page,
                  onSelect: (p) => setState(() => _page = p),
                  onLogout: _logout,
                ),
                Expanded(child: _pageWidget(_page)),
              ],
            )
          : Column(
              children: [
                _TopBar(
                  current: _page,
                  onSelect: (p) => setState(() => _page = p),
                  onLogout: _logout,
                ),
                Expanded(child: _pageWidget(_page)),
              ],
            ),
    );
  }

  Widget _pageWidget(_AdminPage page) => switch (page) {
        _AdminPage.overview    => _OverviewTab(service: _service),
        _AdminPage.evaluations => const AdminEvaluationsScreen(),
        _AdminPage.users       => const AdminUsersScreen(),
      };
}

// ─── Sidebar (wide) ───────────────────────────────────────────────────────────

class _Sidebar extends StatelessWidget {
  final _AdminPage current;
  final void Function(_AdminPage) onSelect;
  final VoidCallback onLogout;

  const _Sidebar({
    required this.current,
    required this.onSelect,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      color: const Color(0xFF1A2B42),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 40),
          // Logo
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE87722),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.admin_panel_settings_rounded,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Admin',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 36),

          _NavItem(
            icon: Icons.dashboard_rounded,
            label: 'Vue d\'ensemble',
            selected: current == _AdminPage.overview,
            onTap: () => onSelect(_AdminPage.overview),
          ),
          _NavItem(
            icon: Icons.assignment_rounded,
            label: 'Évaluations',
            selected: current == _AdminPage.evaluations,
            onTap: () => onSelect(_AdminPage.evaluations),
          ),
          _NavItem(
            icon: Icons.people_rounded,
            label: 'Techniciens',
            selected: current == _AdminPage.users,
            onTap: () => onSelect(_AdminPage.users),
          ),

          const Spacer(),
          Divider(color: Colors.white.withAlpha(20)),
          _NavItem(
            icon: Icons.logout_rounded,
            label: 'Déconnexion',
            selected: false,
            onTap: onLogout,
            danger: true,
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// ─── Top bar (narrow) ─────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final _AdminPage current;
  final void Function(_AdminPage) onSelect;
  final VoidCallback onLogout;

  const _TopBar({
    required this.current,
    required this.onSelect,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF1A2B42),
      padding: const EdgeInsets.only(top: 40, bottom: 8),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.admin_panel_settings_rounded,
                    color: Color(0xFFE87722), size: 22),
                const SizedBox(width: 8),
                const Text('Admin',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.logout_rounded,
                      color: Colors.white54, size: 20),
                  onPressed: onLogout,
                  tooltip: 'Déconnexion',
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                _TabBtn(
                  label: 'Vue d\'ensemble',
                  icon: Icons.dashboard_rounded,
                  selected: current == _AdminPage.overview,
                  onTap: () => onSelect(_AdminPage.overview),
                ),
                _TabBtn(
                  label: 'Évaluations',
                  icon: Icons.assignment_rounded,
                  selected: current == _AdminPage.evaluations,
                  onTap: () => onSelect(_AdminPage.evaluations),
                ),
                _TabBtn(
                  label: 'Techniciens',
                  icon: Icons.people_rounded,
                  selected: current == _AdminPage.users,
                  onTap: () => onSelect(_AdminPage.users),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _TabBtn({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFE87722).withAlpha(40)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? const Color(0xFFE87722)
                : Colors.white.withAlpha(30),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 15,
                color: selected
                    ? const Color(0xFFE87722)
                    : Colors.white60),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected
                    ? const Color(0xFFE87722)
                    : Colors.white60,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Nav item sidebar ─────────────────────────────────────────────────────────

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool danger;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger
        ? Colors.redAccent
        : selected
            ? const Color(0xFFE87722)
            : Colors.white60;

    return InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFE87722).withAlpha(25)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight:
                    selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
            if (selected) ...[
              const Spacer(),
              Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: Color(0xFFE87722),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Vue d'ensemble ───────────────────────────────────────────────────────────

class _OverviewTab extends StatefulWidget {
  final QuestionService service;
  const _OverviewTab({required this.service});

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  late Future<List<dynamic>> _evalFuture;

  @override
  void initState() {
    super.initState();
    _evalFuture = widget.service.fetchEvaluations();
  }

  void _refresh() => setState(
      () => _evalFuture = widget.service.fetchEvaluations());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _evalFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return _ErrorView(
            message: snap.error.toString().replaceFirst('Exception: ', ''),
            onRetry: _refresh,
          );
        }

        final evals = snap.data!;
        final total = evals.length;

        double avgPct = 0;
        double bestPct = 0;
        final Map<String, int> bySite = {};
        final Map<String, int> byTech = {};

        for (final e in evals) {
          final pct = (e['percentage'] as num?)?.toDouble() ?? 0;
          avgPct += pct;
          if (pct > bestPct) bestPct = pct;

          final site = (e['entityName'] as String?) ?? '?';
          bySite[site] = (bySite[site] ?? 0) + 1;

          final tech = (e['auditorName'] as String?) ?? '?';
          byTech[tech] = (byTech[tech] ?? 0) + 1;
        }
        if (total > 0) avgPct /= total;

        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Vue d\'ensemble',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1A2B42),
                            ),
                          ),
                          Text(
                            'Statistiques globales de toutes les évaluations',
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
                const SizedBox(height: 24),

                // ── KPI cards ──────────────────────────────────────
                LayoutBuilder(builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final cols = w > 600 ? 3 : (w > 380 ? 2 : 1);
                  return Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _KpiCard(
                        label: 'Total évaluations',
                        value: '$total',
                        icon: Icons.assignment_rounded,
                        color: const Color(0xFF1A3C6E),
                        width: (w - 16 * (cols - 1)) / cols,
                      ),
                      _KpiCard(
                        label: 'Score moyen',
                        value: '${avgPct.toStringAsFixed(1)}%',
                        icon: Icons.bar_chart_rounded,
                        color: const Color(0xFFE87722),
                        width: (w - 16 * (cols - 1)) / cols,
                      ),
                      _KpiCard(
                        label: 'Meilleur score',
                        value: '${bestPct.toStringAsFixed(1)}%',
                        icon: Icons.emoji_events_rounded,
                        color: Colors.green,
                        width: (w - 16 * (cols - 1)) / cols,
                      ),
                    ],
                  );
                }),
                const SizedBox(height: 24),

                // ── Charts row ─────────────────────────────────────
                LayoutBuilder(builder: (context, constraints) {
                  final wide = constraints.maxWidth > 600;
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                            child:
                                _SiteBarChart(bySite: bySite)),
                        const SizedBox(width: 16),
                        Expanded(
                            child:
                                _TechPieChart(byTech: byTech)),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      _SiteBarChart(bySite: bySite),
                      const SizedBox(height: 16),
                      _TechPieChart(byTech: byTech),
                    ],
                  );
                }),
                const SizedBox(height: 24),

                // ── Recent evaluations ─────────────────────────────
                _DashCard(
                  title: 'Dernières évaluations',
                  child: evals.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('Aucune évaluation.'),
                        )
                      : Column(
                          children: evals
                              .take(8)
                              .map((e) => _EvalRow(eval: e))
                              .toList(),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ─── KPI Card ─────────────────────────────────────────────────────────────────

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final double width;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(15),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withAlpha(25),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.black54,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Dashboard card wrapper ───────────────────────────────────────────────────

class _DashCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _DashCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1A2B42),
              ),
            ),
          ),
          Divider(height: 1, color: Colors.black.withAlpha(12)),
          child,
        ],
      ),
    );
  }
}

// ─── Bar chart par site ───────────────────────────────────────────────────────

class _SiteBarChart extends StatelessWidget {
  final Map<String, int> bySite;
  const _SiteBarChart({required this.bySite});

  @override
  Widget build(BuildContext context) {
    if (bySite.isEmpty) return const SizedBox();
    final entries = bySite.entries.toList();
    final maxVal = entries.map((e) => e.value).reduce((a, b) => a > b ? a : b);

    final colors = [
      const Color(0xFF1A3C6E),
      const Color(0xFFE87722),
      const Color(0xFF2E7D32),
      const Color(0xFF6A1B9A),
    ];

    return _DashCard(
      title: 'Évaluations par site',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: SizedBox(
          height: 180,
          child: BarChart(
            BarChartData(
              maxY: (maxVal + 1).toDouble(),
              barTouchData: BarTouchData(enabled: true),
              titlesData: FlTitlesData(
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (val, _) {
                      final i = val.toInt();
                      if (i < 0 || i >= entries.length) {
                        return const SizedBox();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          entries[i].key,
                          style: const TextStyle(
                              fontSize: 10, color: Colors.black54),
                        ),
                      );
                    },
                  ),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (val, _) => Text(
                      val.toInt().toString(),
                      style: const TextStyle(
                          fontSize: 10, color: Colors.black38),
                    ),
                  ),
                ),
                rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
              ),
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: Colors.black.withAlpha(15), strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              barGroups: [
                for (int i = 0; i < entries.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: entries[i].value.toDouble(),
                        color: colors[i % colors.length],
                        width: 28,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Pie chart par technicien ─────────────────────────────────────────────────

class _TechPieChart extends StatelessWidget {
  final Map<String, int> byTech;
  const _TechPieChart({required this.byTech});

  @override
  Widget build(BuildContext context) {
    if (byTech.isEmpty) return const SizedBox();
    final entries = byTech.entries.toList();
    final palette = [
      const Color(0xFF1A3C6E),
      const Color(0xFFE87722),
      const Color(0xFF2E7D32),
      const Color(0xFF6A1B9A),
      const Color(0xFF00838F),
      const Color(0xFFC62828),
    ];

    return _DashCard(
      title: 'Évaluations par technicien',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: SizedBox(
          height: 180,
          child: Row(
            children: [
              Expanded(
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 30,
                    sections: [
                      for (int i = 0; i < entries.length; i++)
                        PieChartSectionData(
                          value: entries[i].value.toDouble(),
                          color: palette[i % palette.length],
                          radius: 40,
                          title: entries[i].value.toString(),
                          titleStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < entries.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: palette[i % palette.length],
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            entries[i].key,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Ligne évaluation récente ─────────────────────────────────────────────────

class _EvalRow extends StatelessWidget {
  final dynamic eval;
  const _EvalRow({required this.eval});

  Color _pctColor(double pct) {
    if (pct >= 90) return Colors.green;
    if (pct >= 75) return const Color(0xFF1565C0);
    if (pct >= 50) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    final pct = (eval['percentage'] as num?)?.toDouble() ?? 0;
    final site = (eval['entityName'] as String?) ?? '—';
    final tech = (eval['auditorName'] as String?) ?? '—';
    final date = (eval['createdAt'] as String?) ?? '';
    final shortDate = date.length >= 10 ? date.substring(0, 10) : date;
    final color = _pctColor(pct);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          // Avatar technicien
          CircleAvatar(
            radius: 18,
            backgroundColor: const Color(0xFF1A3C6E).withAlpha(25),
            child: Text(
              tech.isNotEmpty ? tech[0].toUpperCase() : '?',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF1A3C6E),
                fontSize: 13,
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
          // Badge %
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withAlpha(25),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${pct.toStringAsFixed(0)}%',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Error view ───────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 56, color: Colors.red),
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
