class Question {
  final int id;
  final String text;
  final String optionA;
  final String optionB;
  final String optionC;
  final String optionD;
  final String category;
  /// Poids de la question pour le scoring pondéré (défaut : 1)
  final int poids;

  Question({
    required this.id,
    required this.text,
    required this.optionA,
    required this.optionB,
    required this.optionC,
    required this.optionD,
    required this.category,
    this.poids = 1,
  });

  factory Question.fromJson(Map<String, dynamic> json) {
    final rawPoids = json['poids'];
    final int poids = (rawPoids is num && rawPoids > 0)
        ? rawPoids.toInt()
        : 1;

    return Question(
      id: json['id'] as int,
      text: json['text'] as String,
      optionA: json['optionA'] as String,
      optionB: json['optionB'] as String,
      optionC: json['optionC'] as String,
      optionD: json['optionD'] as String,
      category: json['category'] as String,
      poids: poids,
    );
  }
}
