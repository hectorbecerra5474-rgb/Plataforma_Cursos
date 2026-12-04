const { sequelize, Course, Module, Block } = require('../models');

const DEMO_COURSE_TITLE = 'Curso Demo';
const DEMO_MODULE_TITLE = 'Módulo 1: Introducción';
const DEMO_MARKDOWN =
  '# Bienvenido al Módulo 1\n\nEdita este contenido desde el modo editor.';

/**
 * Ensures at least one demo Course, Module, and initial TEXT Block exist.
 * Idempotent: does nothing if courses already exist.
 */
async function ensureDefaultCourseSeed() {
  const existingCount = await Course.count();
  if (existingCount > 0) {
    return null;
  }

  return sequelize.transaction(async (transaction) => {
    const doubleCheck = await Course.count({ transaction });
    if (doubleCheck > 0) {
      return null;
    }

    const course = await Course.create(
      {
        title: DEMO_COURSE_TITLE,
        description: 'Curso inicial de demostración para el motor de bloques.',
        bannerUrl: null,
        promoVideoUrl: null,
        price: 0,
        isPublished: true,
      },
      { transaction }
    );

    const moduleRecord = await Module.create(
      {
        courseId: course.id,
        title: DEMO_MODULE_TITLE,
        orderIndex: 0,
        isPublished: true,
        isExam: false,
        passingScore: 100,
      },
      { transaction }
    );

    await Block.create(
      {
        moduleId: moduleRecord.id,
        type: 'TEXT',
        orderIndex: 0,
        isPublished: true,
        content: {
          markdown: DEMO_MARKDOWN,
        },
      },
      { transaction }
    );

    return moduleRecord;
  });
}

module.exports = {
  ensureDefaultCourseSeed,
};
