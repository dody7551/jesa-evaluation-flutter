/// Short, single-word (when possible) labels for radar spokes only.
/// Full [ThemeScore.nom] stays unchanged for diagnostic / backend matching.
String radarSpokeDisplayLabel(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;

  var folded = _fold(trimmed);
  final exact = _aliases[folded];
  if (exact != null) return exact;

  for (final r in _orderedRules) {
    if (r.pattern.hasMatch(folded)) return r.label;
  }

  var stripped = _stripLeadPrefixes(trimmed);
  if (stripped != trimmed) {
    folded = _fold(stripped);
    final e2 = _aliases[folded];
    if (e2 != null) return e2;
    for (final r in _orderedRules) {
      if (r.pattern.hasMatch(folded)) return r.label;
    }
  }

  final fromTokens = _labelFromSignificantTokens(stripped);
  if (fromTokens != null) return fromTokens;

  final parts = stripped.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return _capWord(trimmed);
  return _capWord(parts.first);
}

class _Rule {
  const _Rule(this.pattern, this.label);
  final RegExp pattern;
  final String label;
}

const Set<String> _stop = {
  'de',
  'du',
  'des',
  'la',
  'le',
  'les',
  'et',
  'à',
  'au',
  'aux',
  'un',
  'une',
  'en',
  'd',
  'l',
  'ce',
  'cette',
  'cet',
  'son',
  'sa',
  'ses',
  'pour',
  'sur',
  'dans',
};

String _fold(String s) {
  var t = s.toLowerCase().replaceAll('’', "'").trim();
  const from = 'àâäéèêëïîôùûüçœæ';
  const to = 'aaaeeeeiioouuicea';
  final b = StringBuffer();
  for (final i in t.runes) {
    final ch = String.fromCharCode(i);
    final j = from.indexOf(ch);
    b.write(j >= 0 ? to[j] : ch);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Exact match after fold (full category title as sent by API / normalized).
final Map<String, String> _aliases = {
  _fold('Plan d\'accompagnement'): 'Accompagnement',
  _fold('Plan de accompagnement'): 'Accompagnement',
  _fold('Registre de réunion'): 'Réunions',
  _fold('Registre des réunions'): 'Réunions',
  _fold('Plan de développement'): 'Développement',
  _fold('Plan développement'): 'Développement',
  _fold('Maintenance préventive'): 'Maintenance',
  _fold('Fiabilité des équipements'): 'Fiabilité',
  _fold('Dimensionnement des équipes'): 'Dimension',
};

/// First matching rule wins; put more specific patterns before generic ones.
final List<_Rule> _orderedRules = [
  _Rule(RegExp(r'dimensionnement'), 'Dimension'),
  _Rule(RegExp(r'implication.{0,48}direction'), 'Direction'),
  _Rule(RegExp(r'direction.{0,25}amelioration'), 'Direction'),
  _Rule(RegExp(r'amelioration.{0,25}direction'), 'Direction'),
  _Rule(RegExp(r'maintenance'), 'Maintenance'),
  _Rule(RegExp(r'fiabilite'), 'Fiabilité'),
  _Rule(RegExp(r'accompagnement'), 'Accompagnement'),
  _Rule(RegExp(r'developpement'), 'Développement'),
  _Rule(RegExp(r'registre.{0,30}reunion'), 'Réunions'),
  _Rule(RegExp(r'reunion'), 'Réunions'),
  _Rule(RegExp(r'direction'), 'Direction'),
  _Rule(RegExp(r'audit'), 'Audit'),
  _Rule(RegExp(r'formation'), 'Formation'),
  _Rule(RegExp(r'securite|surete'), 'Sécurité'),
  _Rule(RegExp(r'risque'), 'Risques'),
  _Rule(RegExp(r'environnement'), 'Environnement'),
  _Rule(RegExp(r'qualite'), 'Qualité'),
  _Rule(RegExp(r'traceabilite'), 'Traçabilité'),
  _Rule(RegExp(r'document'), 'Documents'),
  _Rule(RegExp(r'equipement'), 'Équipements'),
  _Rule(RegExp(r'equipe|equipes'), 'Équipes'),
];

String _stripLeadPrefixes(String s) {
  var lower = s.toLowerCase().replaceAll('’', "'");
  final rules = [
    'registre des ',
    'registre de ',
    'plan des ',
    'plan de ',
    "plan d'",
    'plan du ',
  ];
  for (final p in rules) {
    if (lower.startsWith(p)) {
      return s.substring(p.length).trim();
    }
  }
  return s;
}

String _tokenKey(String w) {
  var t = w.toLowerCase().replaceAll('’', "'");
  if (t.endsWith('.')) t = t.substring(0, t.length - 1);
  return t;
}

bool _isStop(String word) => _stop.contains(_tokenKey(word));

String? _labelFromSignificantTokens(String s) {
  final parts = s.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  for (final w in parts) {
    if (_isStop(w)) continue;
    final f = _fold(w);
    final alias = _tokenToLabel[f];
    if (alias != null) return alias;
    for (final r in _orderedRules) {
      if (r.pattern.hasMatch(f)) return r.label;
    }
  }
  return null;
}

/// Single-token → label (folded token keys).
final Map<String, String> _tokenToLabel = {
  _fold('dimensionnement'): 'Dimension',
  _fold('maintenance'): 'Maintenance',
  _fold('préventive'): 'Maintenance',
  _fold('fiabilité'): 'Fiabilité',
  _fold('réunions'): 'Réunions',
  _fold('réunion'): 'Réunions',
  _fold('accompagnement'): 'Accompagnement',
  _fold('développement'): 'Développement',
};

String _capWord(String w) {
  if (w.isEmpty) return w;
  final lower = w.toLowerCase();
  return '${lower[0].toUpperCase()}${lower.substring(1)}';
}

/// Outer padding (px) reserved for spoke labels.
double radarChartOuterLabelPadding(int spokeCount) {
  if (spokeCount > 10) return 38;
  if (spokeCount > 7) return 36;
  return 34;
}
