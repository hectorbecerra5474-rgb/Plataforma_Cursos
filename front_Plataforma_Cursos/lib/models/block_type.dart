enum BlockType {
  text,
  card,
  multipleChoice,
  trueFalse,
  matching,
  build,
  video;

  static BlockType fromApiString(String? value) {
    switch (value?.toUpperCase()) {
      case 'TEXT':
        return BlockType.text;
      case 'CARD':
        return BlockType.card;
      case 'MULTIPLE_CHOICE':
        return BlockType.multipleChoice;
      case 'TRUE_FALSE':
        return BlockType.trueFalse;
      case 'MATCHING':
        return BlockType.matching;
      case 'BUILD':
        return BlockType.build;
      case 'VIDEO':
        return BlockType.video;
      default:
        throw ArgumentError('Unsupported BlockType: $value');
    }
  }

  String toApiString() {
    switch (this) {
      case BlockType.text:
        return 'TEXT';
      case BlockType.card:
        return 'CARD';
      case BlockType.multipleChoice:
        return 'MULTIPLE_CHOICE';
      case BlockType.trueFalse:
        return 'TRUE_FALSE';
      case BlockType.matching:
        return 'MATCHING';
      case BlockType.build:
        return 'BUILD';
      case BlockType.video:
        return 'VIDEO';
    }
  }

  String get displayLabel {
    switch (this) {
      case BlockType.text:
        return 'TEXTO';
      case BlockType.card:
        return 'TARJETA';
      case BlockType.multipleChoice:
        return 'OPCIÓN MÚLTIPLE';
      case BlockType.trueFalse:
        return 'VERDADERO / FALSO';
      case BlockType.matching:
        return 'EMPAREJAR';
      case BlockType.build:
        return 'CONSTRUIR';
      case BlockType.video:
        return 'VIDEO';
    }
  }
}
