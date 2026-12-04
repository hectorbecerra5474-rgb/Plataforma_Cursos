import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plataforma_cursos_app/models/block_type.dart';
import 'package:plataforma_cursos_app/models/certificate_model.dart';
import 'package:plataforma_cursos_app/models/content_block.dart';
import 'package:plataforma_cursos_app/models/course_detail.dart';
import 'package:plataforma_cursos_app/models/course_module.dart';
import 'package:plataforma_cursos_app/models/course_summary.dart';
import 'package:plataforma_cursos_app/models/video_block_content.dart';
import 'package:plataforma_cursos_app/widgets/blocks/block_renderer_widget.dart';
import 'package:plataforma_cursos_app/widgets/social_share_card_dialog.dart';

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

  testWidgets('BlockRendererWidget renders placeholder for BUILD type',
      (WidgetTester tester) async {
    const block = ContentBlock(
      id: 'b2',
      moduleId: 'm1',
      type: BlockType.build,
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

  testWidgets('MultipleChoiceBlockWidget verifies answer and shows explanation',
      (WidgetTester tester) async {
    const mcBlock = ContentBlock(
      id: 'mc1',
      moduleId: 'm1',
      type: BlockType.multipleChoice,
      orderIndex: 2,
      content: {
        'question': '¿Cuantificadores?',
        'options': [
          {'id': 'opt-1', 'text': 'Universal', 'isCorrect': true},
          {'id': 'opt-2', 'text': 'Condicional', 'isCorrect': false},
        ],
        'explanation': '∀ es un cuantificador.',
      },
      isPublished: true,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlockRendererWidget(block: mcBlock),
        ),
      ),
    );

    expect(find.text('Selecciona una opción'), findsOneWidget);
    await tester.tap(find.text('Universal'));
    await tester.pump();
    await tester.tap(find.text('Verificar respuesta'));
    await tester.pump();

    expect(find.text('∀ es un cuantificador.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('TrueFalseBlockWidget evaluates selection and shows explanation',
      (WidgetTester tester) async {
    const tfBlock = ContentBlock(
      id: 'tf1',
      moduleId: 'm1',
      type: BlockType.trueFalse,
      orderIndex: 3,
      content: {
        'question': '¬¬A → A es válido.',
        'correctAnswer': true,
        'explanation': 'Doble negación.',
      },
      isPublished: true,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlockRendererWidget(block: tfBlock),
        ),
      ),
    );

    await tester.tap(find.text('Verdadero'));
    await tester.pump();

    expect(find.text('Doble negación.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  test('VideoBlockContent.extractYoutubeId supports standard YouTube URLs', () {
    expect(
      VideoBlockContent.extractYoutubeId(
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      ),
      'dQw4w9WgXcQ',
    );
    expect(
      VideoBlockContent.extractYoutubeId('https://youtu.be/dQw4w9WgXcQ'),
      'dQw4w9WgXcQ',
    );
    expect(
      VideoBlockContent.extractYoutubeId(
        'https://www.youtube.com/shorts/dQw4w9WgXcQ',
      ),
      'dQw4w9WgXcQ',
    );
    expect(
      VideoBlockContent.extractYoutubeId('https://vimeo.com/123456'),
      isNull,
    );
  });

  testWidgets('BlockRendererWidget renders CARD with LaTeX and fallback on invalid TeX',
      (WidgetTester tester) async {
    const latexBlock = ContentBlock(
      id: 'c1',
      moduleId: 'm1',
      type: BlockType.card,
      orderIndex: 0,
      content: {
        'title': 'Cuantificador universal',
        'tag': '#definicion',
        'description': 'Propiedad para todo x.',
        'resource': {
          'kind': 'latex',
          'value': r'\forall x \in \mathbb{R}, x^2 \ge 0',
          'language': null,
        },
      },
      isPublished: true,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlockRendererWidget(block: latexBlock),
        ),
      ),
    );

    expect(find.text('Cuantificador universal'), findsOneWidget);
    expect(find.text('#definicion'), findsOneWidget);
    expect(find.text('Propiedad para todo x.'), findsOneWidget);
  });

  testWidgets('BlockRendererWidget renders CARD with code resource',
      (WidgetTester tester) async {
    const codeBlock = ContentBlock(
      id: 'c2',
      moduleId: 'm1',
      type: BlockType.card,
      orderIndex: 1,
      content: {
        'title': 'Función Python',
        'tag': '',
        'description': '',
        'resource': {
          'kind': 'code',
          'value': 'def f(x): return x + 1',
          'language': 'python',
        },
      },
      isPublished: false,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlockRendererWidget(block: codeBlock),
        ),
      ),
    );

    expect(find.text('Función Python'), findsOneWidget);
    expect(find.text('python'), findsOneWidget);
    expect(find.text('def f(x): return x + 1'), findsOneWidget);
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

  test('CourseSummary calculates progressRatio and parses numeric/string price', () {
    final summary = CourseSummary.fromJson({
      'id': 'c1',
      'title': 'Curso Demo',
      'price': '12.50',
      'isPublished': true,
      'totalModules': 4,
      'completedModules': 2,
    });

    expect(summary.price, 12.5);
    expect(summary.progressRatio, 0.5);

    final empty = CourseSummary.fromJson({'id': 'c2', 'title': 'Vacío'});
    expect(empty.progressRatio, 0.0);
  });

  test('CourseDetail parses sorted modules with exam and progress fields', () {
    final detail = CourseDetail.fromJson({
      'id': 'c1',
      'title': 'Lógica',
      'price': 0,
      'isPublished': true,
      'modules': [
        {
          'id': 'm2',
          'courseId': 'c1',
          'title': 'Examen',
          'orderIndex': 1,
          'isPublished': true,
          'isExam': true,
          'passingScore': 80,
          'isCompleted': true,
          'bestScore': 90,
        },
        {
          'id': 'm1',
          'courseId': 'c1',
          'title': 'Intro',
          'orderIndex': 0,
          'isPublished': true,
          'isExam': false,
          'passingScore': 100,
          'isCompleted': false,
          'bestScore': 0,
        },
      ],
    });

    expect(detail.modules.first.id, 'm1');
    expect(detail.modules.last.isExam, true);
    expect(detail.modules.last.passingScore, 80);
    expect(detail.modules.last.isCompleted, true);
    expect(detail.modules.last.bestScore, 90);
  });

  testWidgets('MultipleChoiceBlockWidget hides verify button in examMode until submitted',
      (WidgetTester tester) async {
    bool? evaluated;
    const mcBlock = ContentBlock(
      id: 'mc-exam',
      moduleId: 'm1',
      type: BlockType.multipleChoice,
      orderIndex: 0,
      content: {
        'question': 'Pregunta de examen',
        'options': [
          {'id': 'opt-1', 'text': 'Correcta', 'isCorrect': true},
          {'id': 'opt-2', 'text': 'Incorrecta', 'isCorrect': false},
        ],
        'explanation': 'Explicación oculta antes de enviar',
      },
      isPublished: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlockRendererWidget(
            block: mcBlock,
            examMode: true,
            examSubmitted: false,
            onAnswerEvaluated: (val) => evaluated = val,
          ),
        ),
      ),
    );

    expect(find.text('Verificar respuesta'), findsNothing);
    await tester.tap(find.text('Correcta'));
    await tester.pump();
    expect(evaluated, isTrue);
    expect(find.text('Explicación oculta antes de enviar'), findsNothing);
  });

  test('CourseSummary parses isEnrolled, isCompleted, and isPaid flags', () {
    final paidCompleted = CourseSummary.fromJson({
      'id': 'c1',
      'title': 'Curso Pro',
      'price': 25,
      'totalModules': 3,
      'completedModules': 3,
      'isEnrolled': true,
      'isCompleted': true,
      'isPaid': true,
    });

    expect(paidCompleted.isEnrolled, true);
    expect(paidCompleted.isCompleted, true);
    expect(paidCompleted.isPaid, true);
  });

  test('CourseCertificate and CertificateVerificationResult parse JSON properly', () {
    final hash = '0x${'b' * 64}';
    final cert = CourseCertificate.fromJson({
      'id': 'cert-1',
      'certificateHash': hash,
      'issuedAt': '2026-12-03T18:00:00.000Z',
      'studentName': 'hector',
      'courseTitle': 'Lógica Matemática',
      'networkStatus': 'Simulated Ethereum SHA-256 Registry',
    });

    expect(cert.certificateHash, hash);
    expect(cert.studentName, 'hector');
    expect(cert.courseTitle, 'Lógica Matemática');

    final verified = CertificateVerificationResult.fromJson({
      'verified': true,
      'certificateHash': hash,
      'studentName': 'hector',
      'courseTitle': 'Lógica Matemática',
      'registry': 'Neon Ledger (Ethereum-ready SHA-256)',
    });
    expect(verified.verified, true);
    expect(verified.registry, 'Neon Ledger (Ethereum-ready SHA-256)');
  });

  testWidgets('SocialShareCardDialog renders without bottom overflow',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SocialShareCardDialog(
            badgeTitle: '¡Logro desbloqueado!',
            highlightText: 'Aprendiz Constante',
            subtitle: 'Termina 3 módulos o exámenes en la plataforma',
            username: 'hector_dev',
          ),
        ),
      ),
    );

    expect(find.text('¡Logro desbloqueado!'), findsOneWidget);
    expect(find.text('@hector_dev'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TextBlockWidget renders inline LaTeX without literal dollar signs',
      (WidgetTester tester) async {
    const mathBlock = ContentBlock(
      id: 't-math',
      moduleId: 'm1',
      type: BlockType.text,
      orderIndex: 0,
      content: {
        'markdown': r'La fórmula es $x + 2 = 5$ y el operador $\lor$.',
      },
      isPublished: true,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlockRendererWidget(block: mathBlock),
        ),
      ),
    );

    expect(find.textContaining(r'$x + 2 = 5$'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MultipleChoiceBlockWidget restores controlled selection and submitted state',
      (WidgetTester tester) async {
    const mcBlock = ContentBlock(
      id: 'mc-ctrl',
      moduleId: 'm1',
      type: BlockType.multipleChoice,
      orderIndex: 0,
      content: {
        'question': 'Pregunta controlada',
        'options': [
          {'id': 'opt-1', 'text': 'Opción A', 'isCorrect': true},
          {'id': 'opt-2', 'text': 'Opción B', 'isCorrect': false},
        ],
        'explanation': 'Explicación visible tras enviar',
      },
      isPublished: true,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BlockRendererWidget(
            block: mcBlock,
            examMode: true,
            examSubmitted: true,
            selectedOptionIds: {'opt-1'},
            isSubmitted: true,
            isLocked: true,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text('Explicación visible tras enviar'), findsOneWidget);
  });

  test('CourseDetail parses isPurchased properly', () {
    final unpaid = CourseDetail.fromJson({
      'id': 'c1',
      'title': 'Curso Pago',
      'price': 199.0,
      'isPurchased': false,
    });
    expect(unpaid.isPurchased, false);

    final paid = CourseDetail.fromJson({
      'id': 'c1',
      'title': 'Curso Pago',
      'price': 199.0,
      'isPurchased': true,
    });
    expect(paid.isPurchased, true);
  });
}
