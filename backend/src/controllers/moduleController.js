const {
  sequelize,
  Course,
  Module,
  Block,
  UserModuleProgress,
  CoursePurchase,
} = require('../models');
const { ensureDefaultCourseSeed } = require('../seed/defaultCourseSeed');
const {
  isValidUuid,
  validateBlockContent,
  normalizeBlockContent,
} = require('../utils/validators');

const COURSE_AUTHOR_INCLUDE = [
  {
    model: Course,
    as: 'course',
    attributes: ['id', 'authorId'],
  },
];

function isCourseManager(course, user) {
  if (!course) return false;
  if (user?.role === 'admin') return true;
  return user?.id != null && course.authorId === user.id;
}

function buildModuleInclude(publishedOnly) {
  const blockInclude = {
    model: Block,
    as: 'blocks',
    required: false,
  };

  if (publishedOnly) {
    blockInclude.where = { isPublished: true };
  }

  return [blockInclude];
}

/**
 * GET /api/modules/default?publishedOnly=true
 * Returns the first demo module (seeding if needed) with its blocks ordered by orderIndex ASC.
 */
async function getDefaultModule(req, res, next) {
  try {
    const publishedOnly = req.query.publishedOnly === 'true';

    await ensureDefaultCourseSeed();

    const moduleRecord = await Module.findOne({
      include: buildModuleInclude(publishedOnly),
      order: [
        ['orderIndex', 'ASC'],
        ['createdAt', 'ASC'],
        [{ model: Block, as: 'blocks' }, 'orderIndex', 'ASC'],
      ],
    });

    if (!moduleRecord) {
      return res.status(404).json({ error: 'Default module not found' });
    }

    return res.status(200).json(moduleRecord);
  } catch (err) {
    return next(err);
  }
}

/**
 * GET /api/modules/:moduleId?publishedOnly=true
 * Returns a module and all (or only published) blocks ordered by orderIndex ASC.
 */
async function getModuleById(req, res, next) {
  try {
    const { moduleId } = req.params;
    const publishedOnly = req.query.publishedOnly === 'true';

    if (!isValidUuid(moduleId)) {
      return res.status(400).json({ error: 'Invalid moduleId UUID format' });
    }

    const moduleRecord = await Module.findByPk(moduleId, {
      include: buildModuleInclude(publishedOnly),
      order: [[{ model: Block, as: 'blocks' }, 'orderIndex', 'ASC']],
    });

    if (!moduleRecord) {
      return res.status(404).json({ error: 'Module not found' });
    }

    const parentCourse = await Course.findByPk(moduleRecord.courseId, {
      attributes: ['id', 'price', 'authorId'],
    });

    if (parentCourse && Number(parentCourse.price) > 0) {
      const userId = req.user?.id;
      const isAuthor = isValidUuid(userId) && parentCourse.authorId === userId;
      const isAdmin = req.user?.role === 'admin';

      if (!isAuthor && !isAdmin) {
        const purchase = isValidUuid(userId)
          ? await CoursePurchase.findOne({
              where: {
                userId,
                courseId: parentCourse.id,
                status: 'succeeded',
              },
            })
          : null;

        if (!purchase) {
          return res.status(403).json({
            error: 'Debes adquirir este curso para acceder a sus módulos',
          });
        }
      }
    }

    return res.status(200).json(moduleRecord);
  } catch (err) {
    return next(err);
  }
}

/**
 * POST /api/modules/:moduleId/blocks
 * Creates a new draft block at the next sequential orderIndex for the given module.
 */
async function createModuleBlock(req, res, next) {
  const transaction = await sequelize.transaction();

  try {
    const { moduleId } = req.params;
    const { type, content } = req.body;

    if (!isValidUuid(moduleId)) {
      await transaction.rollback();
      return res.status(400).json({ error: 'Invalid moduleId UUID format' });
    }

    if (!Block.BLOCK_TYPES.includes(type)) {
      await transaction.rollback();
      return res.status(400).json({
        error: `Invalid block type. Allowed types: ${Block.BLOCK_TYPES.join(', ')}`,
      });
    }

    const contentError = validateBlockContent(type, content);
    if (contentError) {
      await transaction.rollback();
      return res.status(400).json({ error: contentError });
    }

    const moduleRecord = await Module.findByPk(moduleId, {
      include: COURSE_AUTHOR_INCLUDE,
      transaction,
    });
    if (!moduleRecord) {
      await transaction.rollback();
      return res.status(404).json({ error: 'Module not found' });
    }

    if (!isCourseManager(moduleRecord.course, req.user)) {
      await transaction.rollback();
      return res.status(403).json({
        error: 'Forbidden: only the course author or an admin can modify this module',
      });
    }

    const maxOrderIndex = await Block.max('orderIndex', {
      where: { moduleId },
      transaction,
    });

    const nextOrderIndex =
      typeof maxOrderIndex === 'number' && !Number.isNaN(maxOrderIndex)
        ? maxOrderIndex + 1
        : 0;

    const createdBlock = await Block.create(
      {
        moduleId,
        type,
        orderIndex: nextOrderIndex,
        content: normalizeBlockContent(type, content),
        isPublished: false,
      },
      { transaction }
    );

    await transaction.commit();
    return res.status(201).json(createdBlock);
  } catch (err) {
    await transaction.rollback();
    return next(err);
  }
}

/**
 * PATCH /api/modules/:moduleId/publish
 * Publishes the module and all of its blocks atomically, returning the updated module.
 */
async function publishModule(req, res, next) {
  const transaction = await sequelize.transaction();

  try {
    const { moduleId } = req.params;

    if (!isValidUuid(moduleId)) {
      await transaction.rollback();
      return res.status(400).json({ error: 'Invalid moduleId UUID format' });
    }

    const moduleRecord = await Module.findByPk(moduleId, {
      include: COURSE_AUTHOR_INCLUDE,
      transaction,
    });
    if (!moduleRecord) {
      await transaction.rollback();
      return res.status(404).json({ error: 'Module not found' });
    }

    if (!isCourseManager(moduleRecord.course, req.user)) {
      await transaction.rollback();
      return res.status(403).json({
        error: 'Forbidden: only the course author or an admin can modify this module',
      });
    }

    moduleRecord.isPublished = true;
    await moduleRecord.save({ transaction });

    await Block.update(
      { isPublished: true },
      { where: { moduleId }, transaction }
    );

    await transaction.commit();

    const updatedModule = await Module.findByPk(moduleId, {
      include: buildModuleInclude(false),
      order: [[{ model: Block, as: 'blocks' }, 'orderIndex', 'ASC']],
    });

    return res.status(200).json(updatedModule);
  } catch (err) {
    await transaction.rollback();
    return next(err);
  }
}

/**
 * GET /api/modules/:moduleId/course-cards
 * Returns all CARD blocks across every module belonging to the same course,
 * ordered by Module.orderIndex ASC, Block.orderIndex ASC.
 */
async function getCourseCards(req, res, next) {
  try {
    const { moduleId } = req.params;

    if (!isValidUuid(moduleId)) {
      return res.status(400).json({ error: 'Invalid moduleId UUID format' });
    }

    const moduleRecord = await Module.findByPk(moduleId);
    if (!moduleRecord) {
      return res.status(404).json({ error: 'Module not found' });
    }

    const cards = await Block.findAll({
      where: { type: 'CARD' },
      include: [
        {
          model: Module,
          as: 'module',
          attributes: ['id', 'title', 'orderIndex', 'courseId'],
          where: { courseId: moduleRecord.courseId },
        },
      ],
      order: [
        [{ model: Module, as: 'module' }, 'orderIndex', 'ASC'],
        ['orderIndex', 'ASC'],
      ],
    });

    return res.status(200).json(cards);
  } catch (err) {
    return next(err);
  }
}

/**
 * DELETE /api/modules/:moduleId
 * Deletes a module and renormalizes orderIndex of remaining modules in the course.
 */
async function deleteModule(req, res, next) {
  const transaction = await sequelize.transaction();

  try {
    const { moduleId } = req.params;
    if (!isValidUuid(moduleId)) {
      await transaction.rollback();
      return res.status(400).json({ error: 'Invalid moduleId UUID format' });
    }

    const moduleRecord = await Module.findByPk(moduleId, {
      include: COURSE_AUTHOR_INCLUDE,
      transaction,
    });
    if (!moduleRecord) {
      await transaction.rollback();
      return res.status(404).json({ error: 'Module not found' });
    }

    if (!isCourseManager(moduleRecord.course, req.user)) {
      await transaction.rollback();
      return res.status(403).json({
        error: 'Forbidden: only the course author or an admin can modify this module',
      });
    }

    const { courseId } = moduleRecord;
    await moduleRecord.destroy({ transaction });

    const remaining = await Module.findAll({
      where: { courseId },
      order: [
        ['orderIndex', 'ASC'],
        ['createdAt', 'ASC'],
      ],
      transaction,
    });

    for (let i = 0; i < remaining.length; i += 1) {
      if (remaining[i].orderIndex !== i) {
        remaining[i].orderIndex = i;
        await remaining[i].save({ transaction });
      }
    }

    await transaction.commit();
    return res.status(200).json({
      message: 'Module deleted',
      deletedId: moduleId,
    });
  } catch (err) {
    await transaction.rollback();
    return next(err);
  }
}

/**
 * POST /api/modules/:moduleId/complete
 * Marks a regular module completed or evaluates an exam score and updates UserModuleProgress.
 */
async function completeModule(req, res, next) {
  try {
    const { moduleId } = req.params;
    if (!isValidUuid(moduleId)) {
      return res.status(400).json({ error: 'Invalid moduleId UUID format' });
    }

    const rawScore = req.body?.score;
    const score = rawScore === undefined ? 100 : Number(rawScore);

    if (!Number.isInteger(score) || score < 0 || score > 100) {
      return res.status(400).json({
        error: 'score debe ser un entero entre 0 y 100',
      });
    }

    const moduleRecord = await Module.findByPk(moduleId);
    if (!moduleRecord) {
      return res.status(404).json({ error: 'Module not found' });
    }

    const passed = moduleRecord.isExam
      ? score >= moduleRecord.passingScore
      : true;

    let isCompleted = passed;
    let bestScore = score;

    if (isValidUuid(req.user?.id)) {
      const existing = await UserModuleProgress.findOne({
        where: {
          userId: req.user.id,
          moduleId,
        },
      });

      if (existing) {
        bestScore = Math.max(Number(existing.bestScore) || 0, score);
        isCompleted = existing.isCompleted === true || passed;
        existing.bestScore = bestScore;
        if (passed && !existing.isCompleted) {
          existing.isCompleted = true;
          existing.completedAt = existing.completedAt ?? new Date();
        }
        await existing.save();
      } else {
        await UserModuleProgress.create({
          userId: req.user.id,
          moduleId,
          isCompleted: passed,
          bestScore: score,
          completedAt: passed ? new Date() : null,
        });
      }
    }

    return res.status(200).json({
      passed,
      score,
      passingScore: moduleRecord.passingScore,
      progress: {
        isCompleted,
        bestScore,
      },
    });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  getDefaultModule,
  getModuleById,
  createModuleBlock,
  publishModule,
  getCourseCards,
  deleteModule,
  completeModule,
};
