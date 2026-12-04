import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plataforma_cursos_app/models/block_type.dart';
import 'package:plataforma_cursos_app/models/content_block.dart';
import 'package:plataforma_cursos_app/models/course_module.dart';
import 'package:plataforma_cursos_app/widgets/blocks/block_renderer_widget.dart';

void main() {
  testWidgets('BlockRendererWidget renders TEXT markdown block',
      (WidgetTester tester) async {
    const block = ContentBlock(
      id: 'b1',
      moduleId: 'm1',
      type: BlockType.text,
      orderIndex: 0,
      content: {'markdown': '# Hola Mundo\n\nContenido de prueba.'},
      isPublished: true,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlockRendererWidget(block: block),
        ),
      ),
    );

    expect(find.text('Hola Mundo'), findsOneWidget);
    expect(find.text('Contenido de prueba.'), findsOneWidget);
  });

  testWidgets('BlockRendererWidget renders placeholder for unsupported types',
      (WidgetTester tester) async {
    const block = ContentBlock(
      id: 'b2',
      moduleId: 'm1',
      type: BlockType.multipleChoice,
      orderIndex: 1,
      content: {},
      isPublished: false,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlockRendererWidget(block: block),
        ),
      ),
    );

    expect(find.textContaining('Próximamente'), findsOneWidget);
  });

  test('CourseModule sorts blocks by orderIndex', () {
    final module = CourseModule.fromJson({
      'id': 'm1',
      'courseId': 'c1',
      'title': 'Módulo 1',
      'orderIndex': 0,
      'isPublished': true,
      'blocks': [
        {
          'id': 'b2',
          'moduleId': 'm1',
          'type': 'TEXT',
          'orderIndex': 2,
          'content': {'markdown': 'Segundo'},
          'isPublished': true,
        },
        {
          'id': 'b1',
          'moduleId': 'm1',
          'type': 'TEXT',
          'orderIndex': 0,
          'content': {'markdown': 'Primero'},
          'isPublished': true,
        },
      ],
    });

    expect(module.blocks.first.id, 'b1');
    expect(module.blocks.last.id, 'b2');
  });
}
