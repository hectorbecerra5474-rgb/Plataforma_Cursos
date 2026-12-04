class TrueFalseBlockContent {
  final String question;
  final bool correctAnswer;
  final String explanation;

  const TrueFalseBlockContent({
    required this.question,
    required this.correctAnswer,
    this.explanation = '',
  });

  factory TrueFalseBlockContent.fromJson(Map<String, dynamic> json) {
    return TrueFalseBlockContent(
      question: json['question']?.toString() ?? '',
      correctAnswer: json['correctAnswer'] == true,
      explanation: json['explanation']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'question': question,
      'correctAnswer': correctAnswer,
      'explanation': explanation,
    };
  }
}
