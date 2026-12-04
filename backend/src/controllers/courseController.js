const {
  sequelize,
  Course,
  Module,
  Block,
  UserModuleProgress,
  CoursePurchase,
} = require('../models');
const { ensureDefaultCourseSeed } = require('../seed/defaultCourseSeed');
const { isValidUuid, extractYoutubeVideoId } = require('../utils/validators');

function hasEditorAccess(user) {
  if (process.env.ALLOW_DEMO_EDITOR !== 'false') {
    return true;
  }
  return ['instructor', 'admin'].includes(user?.role);
}

function isCourseManager(course, user) {
  if (!course) return false;
  if (user?.role === 'admin') return true;
  return user?.id != null && course.authorId === user.id;
}

function normalizeOptionalUrl(value) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : null;
}

function parsePrice(rawPrice) {
  if (rawPrice === undefined || rawPrice === null || rawPrice === '') {
    return 0;
  }
  const num = Number(rawPrice);
  if (Number.isNaN(num) || num < 0) {
    return null;
  }
  return Number(num.toFixed(2));
}

async function fetchCompletedModuleIds(userId, moduleIds) {
  if (!isValidUuid(userId) || moduleIds.length === 0) {
    return new Map();
  }

  const progressRows = await UserModuleProgress.findAll({
    where: {
      userId,
      moduleId: moduleIds,
    },
    attributes: ['moduleId', 'isCompleted', 'bestScore'],
  });

  const progressMap = new Map();
  for (const row of progressRows) {
    progressMap.set(row.moduleId, {
      isCompleted: row.isCompleted === true,
      bestScore: Number(row.bestScore) || 0,
    });
  }
  return progressMap;
}

async function fetchPurchasedCourseSet(userId, courseIds) {
  if (!isValidUuid(userId) || courseIds.length === 0) {
    return new Set();
  }

  const purchases = await CoursePurchase.findAll({
    where: {
      userId,
      courseId: courseIds,
      status: 'succeeded',
    },
    attributes: ['courseId'],
  });

  return new Set(purchases.map((p) => p.courseId));
}

function computeIsPurchased(course, user, purchasedSet) {
  if (Number(course.price) <= 0) return true;
  if (isValidUuid(user?.id) && course.authorId === user.id) return true;
  if (user?.role === 'admin') return true;
  return purchasedSet.has(course.id);
}

/**
 * GET /api/courses
 * Returns courses visible to the user with published module count & user completion count.
 */
async function listCourses(req, res, next) {
  try {
    await ensureDefaultCourseSeed();

    const isEditor = hasEditorAccess(req.user);
    const courses = await Course.findAll({
      where: isEditor ? {} : { isPublished: true },
      include: [
        {
          model: Module,
          as: 'modules',
          attributes: ['id', 'isPublished'],
          required: false,
        },
      ],
      order: [['createdAt', 'ASC']],
    });

    const publishedModuleIds = [];
    for (const course of courses) {
      for (const mod of course.modules || []) {
        if (mod.isPublished) {
          publishedModuleIds.push(mod.id);
        }
      }
    }

    const progressMap = await fetchCompletedModuleIds(
      req.user?.id,
      publishedModuleIds
    );
    const purchasedSet = await fetchPurchasedCourseSet(
      req.user?.id,
      courses.map((c) => c.id)
    );

    const result = courses.map((course) => {
      const publishedModules = (course.modules || []).filter(
        (m) => m.isPublished
      );
      const completedModules = publishedModules.filter(
        (m) => progressMap.get(m.id)?.isCompleted === true
      ).length;

      return {
        id: course.id,
        title: course.title,
        description: course.description,
        bannerUrl: course.bannerUrl,
        promoVideoUrl: course.promoVideoUrl,
        price: Number(course.price) || 0,
        isPublished: course.isPublished === true,
        isPurchased: computeIsPurchased(course, req.user, purchasedSet),
        authorId: course.authorId,
        totalModules: publishedModules.length,
        completedModules,
      };
    });

    return res.status(200).json(result);
  } catch (err) {
    return next(err);
  }
}

/**
 * POST /api/courses
 * Creates a new draft course along with 1 initial draft module inside a transaction.
 */
async function createCourse(req, res, next) {
  const transaction = await sequelize.transaction();

  try {
    const rawTitle = req.body?.title;
    if (typeof rawTitle !== 'string' || rawTitle.trim().length === 0) {
      await transaction.rollback();
      return res.status(400).json({ error: 'El título del curso es obligatorio' });
    }

    const bannerUrl = normalizeOptionalUrl(req.body?.bannerUrl);
    const promoVideoUrl = normalizeOptionalUrl(req.body?.promoVideoUrl);
    if (promoVideoUrl && !extractYoutubeVideoId(promoVideoUrl)) {
      await transaction.rollback();
      return res.status(400).json({
        error: 'La URL de video promocional debe ser un enlace válido de YouTube',
      });
    }

    const price = parsePrice(req.body?.price);
    if (price === null) {
      await transaction.rollback();
      return res.status(400).json({
        error: 'El precio debe ser un número mayor o igual a 0',
      });
    }

    const description =
      typeof req.body?.description === 'string'
        ? req.body.description.trim()
        : null;

    const course = await Course.create(
      {
        title: rawTitle.trim(),
        description,
        bannerUrl,
        promoVideoUrl,
        price,
        isPublished: false,
        authorId: isValidUuid(req.user?.id) ? req.user.id : null,
      },
      { transaction }
    );

    const initialModule = await Module.create(
      {
        courseId: course.id,
        title: 'Módulo 1: Introducción',
        orderIndex: 0,
        isPublished: false,
        isExam: false,
        passingScore: 100,
      },
      { transaction }
    );

    await transaction.commit();

    return res.status(201).json({
      id: course.id,
      title: course.title,
      description: course.description,
      bannerUrl: course.bannerUrl,
      promoVideoUrl: course.promoVideoUrl,
      price: Number(course.price) || 0,
      isPublished: course.isPublished === true,
      authorId: course.authorId,
      modules: [
        {
          id: initialModule.id,
          courseId: initialModule.courseId,
          title: initialModule.title,
          orderIndex: initialModule.orderIndex,
          isPublished: initialModule.isPublished,
          isExam: initialModule.isExam,
          passingScore: initialModule.passingScore,
          isCompleted: false,
          bestScore: 0,
        },
      ],
    });
  } catch (err) {
    await transaction.rollback();
    return next(err);
  }
}

/**
 * GET /api/courses/:courseId
 * Returns full course detail with ordered modules, published blocks count, and user progress.
 */
async function getCourseById(req, res, next) {
  try {
    const { courseId } = req.params;
    if (!isValidUuid(courseId)) {
      return res.status(400).json({ error: 'Invalid courseId UUID format' });
    }

    const isEditor = hasEditorAccess(req.user);

    const course = await Course.findByPk(courseId, {
      include: [
        {
          model: Module,
          as: 'modules',
          where: isEditor ? undefined : { isPublished: true },
          required: false,
          include: [
            {
              model: Block,
              as: 'blocks',
              attributes: ['id', 'isPublished'],
              where: { isPublished: true },
              required: false,
            },
          ],
        },
      ],
      order: [[{ model: Module, as: 'modules' }, 'orderIndex', 'ASC']],
    });

    if (!course) {
      return res.status(404).json({ error: 'Curso no encontrado' });
    }

    const modules = course.modules || [];
    const moduleIds = modules.map((m) => m.id);
    const progressMap = await fetchCompletedModuleIds(req.user?.id, moduleIds);
    const purchasedSet = await fetchPurchasedCourseSet(req.user?.id, [
      course.id,
    ]);

    return res.status(200).json({
      id: course.id,
      title: course.title,
      description: course.description,
      bannerUrl: course.bannerUrl,
      promoVideoUrl: course.promoVideoUrl,
      price: Number(course.price) || 0,
      isPublished: course.isPublished === true,
      isPurchased: computeIsPurchased(course, req.user, purchasedSet),
      authorId: course.authorId,
      modules: modules.map((m) => {
        const progress = progressMap.get(m.id);
        return {
          id: m.id,
          courseId: m.courseId,
          title: m.title,
          orderIndex: m.orderIndex,
          isPublished: m.isPublished === true,
          isExam: m.isExam === true,
          passingScore: Number(m.passingScore) || 100,
          isCompleted: progress?.isCompleted === true,
          bestScore: progress?.bestScore ?? 0,
          blocksCount: Array.isArray(m.blocks) ? m.blocks.length : 0,
        };
      }),
    });
  } catch (err) {
    return next(err);
  }
}

/**
 * PUT /api/courses/:courseId
 * Updates course metadata, cover media, price, or publish state.
 */
async function updateCourse(req, res, next) {
  try {
    const { courseId } = req.params;
    if (!isValidUuid(courseId)) {
      return res.status(400).json({ error: 'Invalid courseId UUID format' });
    }

    const course = await Course.findByPk(courseId);
    if (!course) {
      return res.status(404).json({ error: 'Curso no encontrado' });
    }

    if (!isCourseManager(course, req.user)) {
      return res.status(403).json({
        error: 'Solo el autor del curso o un administrador puede actualizarlo',
      });
    }

    if (req.body?.title !== undefined) {
      if (
        typeof req.body.title !== 'string' ||
        req.body.title.trim().length === 0
      ) {
        return res
          .status(400)
          .json({ error: 'El título del curso no puede estar vacío' });
      }
      course.title = req.body.title.trim();
    }

    if (req.body?.description !== undefined) {
      course.description =
        typeof req.body.description === 'string'
          ? req.body.description
          : null;
    }

    if (req.body?.bannerUrl !== undefined) {
      course.bannerUrl = normalizeOptionalUrl(req.body.bannerUrl);
    }

    if (req.body?.promoVideoUrl !== undefined) {
      const normalizedVideo = normalizeOptionalUrl(req.body.promoVideoUrl);
      if (normalizedVideo && !extractYoutubeVideoId(normalizedVideo)) {
        return res.status(400).json({
          error: 'La URL de video promocional debe ser un enlace válido de YouTube',
        });
      }
      course.promoVideoUrl = normalizedVideo;
    }

    if (req.body?.price !== undefined) {
      const parsedPrice = parsePrice(req.body.price);
      if (parsedPrice === null) {
        return res.status(400).json({
          error: 'El precio debe ser un número mayor o igual a 0',
        });
      }
      course.price = parsedPrice;
    }

    if (req.body?.isPublished !== undefined) {
      if (typeof req.body.isPublished !== 'boolean') {
        return res
          .status(400)
          .json({ error: 'isPublished debe ser un booleano' });
      }
      course.isPublished = req.body.isPublished;
    }

    await course.save();

    req.params.courseId = course.id;
    return getCourseById(req, res, next);
  } catch (err) {
    return next(err);
  }
}

/**
 * DELETE /api/courses/:courseId
 * Deletes a course if the authenticated user is the course author or an admin.
 */
async function deleteCourse(req, res, next) {
  const transaction = await sequelize.transaction();

  try {
    const { courseId } = req.params;
    if (!isValidUuid(courseId)) {
      await transaction.rollback();
      return res.status(400).json({ error: 'Invalid courseId UUID format' });
    }

    const course = await Course.findByPk(courseId, { transaction });
    if (!course) {
      await transaction.rollback();
      return res.status(404).json({ error: 'Curso no encontrado' });
    }

    if (!isCourseManager(course, req.user)) {
      await transaction.rollback();
      return res.status(403).json({
        error: 'Solo el autor del curso o un administrador puede eliminarlo',
      });
    }

    await course.destroy({ transaction });
    await transaction.commit();

    return res.status(200).json({
      message: 'Curso eliminado',
      deletedId: courseId,
    });
  } catch (err) {
    await transaction.rollback();
    return next(err);
  }
}

/**
 * POST /api/courses/:courseId/modules
 * Creates a new draft module or exam at the next sequential orderIndex.
 */
async function createCourseModule(req, res, next) {
  const transaction = await sequelize.transaction();

  try {
    const { courseId } = req.params;
    if (!isValidUuid(courseId)) {
      await transaction.rollback();
      return res.status(400).json({ error: 'Invalid courseId UUID format' });
    }

    const rawTitle = req.body?.title;
    if (typeof rawTitle !== 'string' || rawTitle.trim().length === 0) {
      await transaction.rollback();
      return res.status(400).json({ error: 'El título es obligatorio' });
    }

    const isExam = req.body?.isExam === true;
    const rawPassingScore = req.body?.passingScore;
    const passingScore =
      rawPassingScore === undefined ? 100 : Number(rawPassingScore);

    if (
      !Number.isInteger(passingScore) ||
      passingScore < 0 ||
      passingScore > 100
    ) {
      await transaction.rollback();
      return res.status(400).json({
        error: 'passingScore debe ser un entero entre 0 y 100',
      });
    }

    const course = await Course.findByPk(courseId, { transaction });
    if (!course) {
      await transaction.rollback();
      return res.status(404).json({ error: 'Curso no encontrado' });
    }

    if (!isCourseManager(course, req.user)) {
      await transaction.rollback();
      return res.status(403).json({
        error: 'Solo el autor del curso o un administrador puede modificarlo',
      });
    }

    const maxOrderIndex = await Module.max('orderIndex', {
      where: { courseId },
      transaction,
    });
    const nextOrderIndex =
      typeof maxOrderIndex === 'number' && !Number.isNaN(maxOrderIndex)
        ? maxOrderIndex + 1
        : 0;

    const createdModule = await Module.create(
      {
        courseId,
        title: rawTitle.trim(),
        orderIndex: nextOrderIndex,
        isPublished: false,
        isExam,
        passingScore,
      },
      { transaction }
    );

    await transaction.commit();

    return res.status(201).json({
      id: createdModule.id,
      courseId: createdModule.courseId,
      title: createdModule.title,
      orderIndex: createdModule.orderIndex,
      isPublished: createdModule.isPublished,
      isExam: createdModule.isExam,
      passingScore: createdModule.passingScore,
      isCompleted: false,
      bestScore: 0,
      blocksCount: 0,
    });
  } catch (err) {
    await transaction.rollback();
    return next(err);
  }
}

/**
 * PATCH /api/courses/:courseId/modules/reorder
 * Reorders modules of a course inside a transaction.
 */
async function reorderCourseModules(req, res, next) {
  const transaction = await sequelize.transaction();

  try {
    const { courseId } = req.params;
    const { orderedModuleIds } = req.body || {};

    if (!isValidUuid(courseId)) {
      await transaction.rollback();
      return res.status(400).json({ error: 'Invalid courseId UUID format' });
    }

    if (!Array.isArray(orderedModuleIds) || orderedModuleIds.length === 0) {
      await transaction.rollback();
      return res.status(400).json({
        error: 'orderedModuleIds debe ser un arreglo no vacío de UUIDs',
      });
    }

    for (const id of orderedModuleIds) {
      if (!isValidUuid(id)) {
        await transaction.rollback();
        return res.status(400).json({
          error: 'Todos los elementos de orderedModuleIds deben ser UUID válidos',
        });
      }
    }

    const uniqueIds = new Set(orderedModuleIds);
    if (uniqueIds.size !== orderedModuleIds.length) {
      await transaction.rollback();
      return res.status(400).json({
        error: 'orderedModuleIds no debe contener IDs duplicados',
      });
    }

    const course = await Course.findByPk(courseId, { transaction });
    if (!course) {
      await transaction.rollback();
      return res.status(404).json({ error: 'Curso no encontrado' });
    }

    if (!isCourseManager(course, req.user)) {
      await transaction.rollback();
      return res.status(403).json({
        error: 'Solo el autor del curso o un administrador puede modificarlo',
      });
    }

    const modules = await Module.findAll({
      where: { courseId },
      transaction,
    });
    const moduleMap = new Map(modules.map((m) => [m.id, m]));

    for (const id of orderedModuleIds) {
      if (!moduleMap.has(id)) {
        await transaction.rollback();
        return res.status(400).json({
          error: `El módulo ${id} no pertenece al curso`,
        });
      }
    }

    for (let i = 0; i < orderedModuleIds.length; i += 1) {
      const mod = moduleMap.get(orderedModuleIds[i]);
      if (mod.orderIndex !== i) {
        mod.orderIndex = i;
        await mod.save({ transaction });
      }
    }

    await transaction.commit();

    const sorted = orderedModuleIds.map((id) => moduleMap.get(id));
    return res.status(200).json(sorted);
  } catch (err) {
    await transaction.rollback();
    return next(err);
  }
}

module.exports = {
  listCourses,
  createCourse,
  getCourseById,
  updateCourse,
  deleteCourse,
  createCourseModule,
  reorderCourseModules,
};
