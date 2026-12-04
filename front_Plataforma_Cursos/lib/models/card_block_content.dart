import '../core/locale_controller.dart';

enum CardResourceKind {
  latex,
  code,
  image,
  text;

  static CardResourceKind fromApiString(String? value) {
    switch (value?.toLowerCase()) {
      case 'latex':
        return CardResourceKind.latex;
      case 'code':
        return CardResourceKind.code;
      case 'image':
        return CardResourceKind.image;
      case 'text':
      default:
        return CardResourceKind.text;
    }
  }

  String toApiString() {
    switch (this) {
      case CardResourceKind.latex:
        return 'latex';
      case CardResourceKind.code:
        return 'code';
      case CardResourceKind.image:
        return 'image';
      case CardResourceKind.text:
        return 'text';
    }
  }

  String get displayLabel {
    final t = LocaleController.instance.strings.t;
    switch (this) {
      case CardResourceKind.latex:
        return t('LaTeX');
      case CardResourceKind.code:
        return t('Código');
      case CardResourceKind.image:
        return t('Imagen');
      case CardResourceKind.text:
        return t('Texto');
    }
  }
}

class CardResource {
  final CardResourceKind kind;
  final String value;
  final String? language;

  const CardResource({
    required this.kind,
    required this.value,
    this.language,
  });

  factory CardResource.fromJson(Map<String, dynamic> json) {
    final rawLanguage = json['language']?.toString().trim();
    return CardResource(
      kind: CardResourceKind.fromApiString(json['kind']?.toString()),
      value: json['value']?.toString() ?? '',
      language:
          rawLanguage != null && rawLanguage.isNotEmpty ? rawLanguage : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'kind': kind.toApiString(),
      'value': value,
      'language': language,
    };
  }
}

class CardBlockContent {
  final String title;
  final String tag;
  final String description;
  final CardResource resource;

  const CardBlockContent({
    required this.title,
    this.tag = '',
    this.description = '',
    required this.resource,
  });

  factory CardBlockContent.fromJson(Map<String, dynamic> json) {
    final rawResource = json['resource'];
    return CardBlockContent(
      title: json['title']?.toString() ?? '',
      tag: json['tag']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      resource: rawResource is Map<String, dynamic>
          ? CardResource.fromJson(rawResource)
          : const CardResource(kind: CardResourceKind.text, value: ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'tag': tag,
      'description': description,
      'resource': resource.toJson(),
    };
  }
}
