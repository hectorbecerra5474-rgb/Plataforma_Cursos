class MultipleChoiceOption {
  final String id;
  final String text;
  final bool isCorrect;

  const MultipleChoiceOption({
    required this.id,
    required this.text,
    required this.isCorrect,
  });

  factory MultipleChoiceOption.fromJson(Map<String, dynamic> json) {
    return MultipleChoiceOption(
      id: json['id']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      isCorrect: json['isCorrect'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'text': text,
      'isCorrect': isCorrect,
    };
  }
}

class MultipleChoiceBlockContent {
  final String question;
  final List<MultipleChoiceOption> options;
  final String explanation;

  const MultipleChoiceBlockContent({
    required this.question,
    required this.options,
    this.explanation = '',
  });

  bool get isMultiSelect => options.where((o) => o.isCorrect).length > 1;

  factory MultipleChoiceBlockContent.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    final options = rawOptions is List
        ? rawOptions
            .whereType<Map<String, dynamic>>()
            .map(MultipleChoiceOption.fromJson)
            .toList()
        : <MultipleChoiceOption>[];

    return MultipleChoiceBlockContent(
      question: json['question']?.toString() ?? '',
      options: options,
      explanation: json['explanation']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'question': question,
      'options': options.map((o) => o.toJson()).toList(),
      'explanation': explanation,
    };
  }
}
