import 'package:translator/translator.dart';

import '../core/locale_controller.dart';

final class ContentTranslatorService {
  ContentTranslatorService._();

  static final ContentTranslatorService instance =
      ContentTranslatorService._();

  final Map<String, String> _cache = {};
  final GoogleTranslator _translator = GoogleTranslator();

  static final RegExp _mathPattern =
      RegExp(r'\$\$([\s\S]*?)\$\$|\$([^$\n]+?)\$');
  static final RegExp _markerPattern = RegExp(r'\[\[MATH_(\d+)\]\]');

  bool _shouldTranslate(String targetLang, String text) {
    return targetLang == 'en' && text.trim().isNotEmpty;
  }

  Future<String> translate(
    String text, {
    required String targetLang,
    String sourceLang = 'es',
  }) async {
    if (!_shouldTranslate(targetLang, text)) return text;

    final key = '$targetLang:$text';
    final cached = _cache[key];
    if (cached != null) return cached;

    final mathTokens = <String>[];
    final masked = text.replaceAllMapped(_mathPattern, (match) {
      final token = '[[MATH_${mathTokens.length}]]';
      mathTokens.add(match.group(0)!);
      return token;
    });

    try {
      final translation = await _translator.translate(
        masked,
        from: sourceLang,
        to: targetLang,
      );
      final restored = translation.text.replaceAllMapped(
        _markerPattern,
        (match) {
          final index = int.tryParse(match.group(1) ?? '');
          if (index == null || index < 0 || index >= mathTokens.length) {
            return match.group(0) ?? '';
          }
          return mathTokens[index];
        },
      );
      _cache[key] = restored;
      return restored;
    } catch (_) {
      return text;
    }
  }

  Future<List<String>> translateList(
    List<String> values, {
    required String targetLang,
    String sourceLang = 'es',
  }) {
    return Future.wait(
      values.map(
        (value) => translate(
          value,
          targetLang: targetLang,
          sourceLang: sourceLang,
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> translateCourseJson(
    Map<String, dynamic> json, {
    required String targetLang,
  }) async {
    final copy = Map<String, dynamic>.from(json);
    await _translateFields(copy, const ['title', 'description'], targetLang);
    return copy;
  }

  Future<List<Map<String, dynamic>>> translateCourseList(
    List<Map<String, dynamic>> items, {
    required String targetLang,
  }) {
    return Future.wait(
      items.map(
        (item) => translateCourseJson(item, targetLang: targetLang),
      ),
    );
  }

  Future<Map<String, dynamic>> translateModuleJson(
    Map<String, dynamic> json, {
    required String targetLang,
  }) async {
    final copy = Map<String, dynamic>.from(json);
    await _translateFields(copy, const ['title', 'description'], targetLang);
    return copy;
  }

  Future<Map<String, dynamic>> translateBlockJson(
    Map<String, dynamic> block, {
    required String targetLang,
  }) async {
    final copy = Map<String, dynamic>.from(block);
    final rawContent = copy['content'];
    if (rawContent is! Map<String, dynamic>) return copy;

    final content = Map<String, dynamic>.from(rawContent);
    final type = (copy['type']?.toString() ?? '').toUpperCase();

    switch (type) {
      case 'TEXT':
        await _translateFields(content, const ['markdown'], targetLang);
        break;
      case 'CARD':
        await _translateFields(
          content,
          const ['title', 'description'],
          targetLang,
        );
        break;
      case 'MULTIPLE_CHOICE':
        await _translateFields(
          content,
          const ['question', 'explanation'],
          targetLang,
        );
        await _translateListField(
          content,
          'options',
          const ['text'],
          targetLang,
        );
        break;
      case 'TRUE_FALSE':
        await _translateFields(
          content,
          const ['question', 'explanation'],
          targetLang,
        );
        break;
      case 'MATCHING':
        await _translateFields(
          content,
          const ['instruction'],
          targetLang,
        );
        await _translateMatchingPairs(content, targetLang);
        break;
      case 'BUILD':
      case 'VIDEO':
        await _translateFields(
          content,
          const ['title', 'description', 'instruction'],
          targetLang,
        );
        break;
    }

    copy['content'] = content;
    return copy;
  }

  Future<List<Map<String, dynamic>>> translateBlockList(
    List<dynamic> blocks, {
    required String targetLang,
  }) {
    return Future.wait(
      blocks.whereType<Map<String, dynamic>>().map(
            (block) => translateBlockJson(block, targetLang: targetLang),
          ),
    );
  }

  Future<void> _translateFields(
    Map<String, dynamic> json,
    List<String> fields,
    String targetLang,
  ) async {
    for (final field in fields) {
      final value = json[field];
      if (value is String && value.trim().isNotEmpty) {
        json[field] = await translate(value, targetLang: targetLang);
      }
    }
  }

  Future<void> _translateListField(
    Map<String, dynamic> json,
    String listKey,
    List<String> fields,
    String targetLang,
  ) async {
    final raw = json[listKey];
    if (raw is! List) return;

    final translated = <dynamic>[];
    for (final item in raw) {
      if (item is! Map<String, dynamic>) {
        translated.add(item);
        continue;
      }
      final copy = Map<String, dynamic>.from(item);
      await _translateFields(copy, fields, targetLang);
      translated.add(copy);
    }
    json[listKey] = translated;
  }

  Future<void> _translateMatchingPairs(
    Map<String, dynamic> content,
    String targetLang,
  ) async {
    final rawPairs = content['pairs'];
    if (rawPairs is! List) return;

    final translated = <dynamic>[];
    for (final item in rawPairs) {
      if (item is! Map<String, dynamic>) {
        translated.add(item);
        continue;
      }
      final pair = Map<String, dynamic>.from(item);

      final right = pair['right'];
      if (right is String && right.trim().isNotEmpty) {
        pair['right'] = await translate(right, targetLang: targetLang);
      }

      final left = pair['left'];
      if (left is String && left.trim().isNotEmpty) {
        pair['left'] = await translate(left, targetLang: targetLang);
      } else if (left is Map<String, dynamic>) {
        final leftCopy = Map<String, dynamic>.from(left);
        final kind = leftCopy['kind']?.toString().toLowerCase() ?? '';
        if (kind != 'latex' && kind != 'image' && kind != 'code') {
          final value = leftCopy['value'];
          if (value is String && value.trim().isNotEmpty) {
            leftCopy['value'] = await translate(value, targetLang: targetLang);
          }
        }
        pair['left'] = leftCopy;
      }
      translated.add(pair);
    }
    content['pairs'] = translated;
  }
}

extension LocalizedContent on Map<String, dynamic> {
  Future<Map<String, dynamic>> localized({
    required String targetLang,
    bool isBlock = false,
  }) {
    final service = ContentTranslatorService.instance;
    return isBlock
        ? service.translateBlockJson(this, targetLang: targetLang)
        : service.translateCourseJson(this, targetLang: targetLang);
  }

  static String currentTargetLang() => LocaleController.instance.locale.value;
}
