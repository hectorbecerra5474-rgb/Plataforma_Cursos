import 'card_block_content.dart';

class MatchingPair {
  final String id;
  final CardResource left;
  final String right;

  const MatchingPair({
    required this.id,
    required this.left,
    required this.right,
  });

  factory MatchingPair.fromJson(Map<String, dynamic> json) {
    final rawLeft = json['left'];
    return MatchingPair(
      id: json['id']?.toString() ?? '',
      left: rawLeft is Map<String, dynamic>
          ? CardResource.fromJson(rawLeft)
          : const CardResource(kind: CardResourceKind.text, value: ''),
      right: json['right']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'left': {
        'kind': left.kind.toApiString(),
        'value': left.value,
      },
      'right': right,
    };
  }
}

class MatchingBlockContent {
  final String instruction;
  final List<MatchingPair> pairs;

  const MatchingBlockContent({
    this.instruction = 'Relaciona los pares correspondientes',
    required this.pairs,
  });

  factory MatchingBlockContent.fromJson(Map<String, dynamic> json) {
    final rawPairs = json['pairs'];
    final pairs = rawPairs is List
        ? rawPairs
            .whereType<Map<String, dynamic>>()
            .map(MatchingPair.fromJson)
            .toList()
        : <MatchingPair>[];

    final instruction = json['instruction']?.toString().trim();

    return MatchingBlockContent(
      instruction: instruction != null && instruction.isNotEmpty
          ? instruction
          : 'Relaciona los pares correspondientes',
      pairs: pairs,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'instruction': instruction,
      'pairs': pairs.map((p) => p.toJson()).toList(),
    };
  }
}
