const {
  sequelize,
  Course,
  Module,
  UserModuleProgress,
} = require('../models');
const { ensureDefaultCourseSeed } = require('../seed/defaultCourseSeed');
const { isValidUuid, extractYoutubeVideoId } = require('../utils/validators');

function hasEditorAccess(user) {
  if (process.env.ALLOW_DEMO_EDITOR !== 'false') {
    return true;
  }
  return ['instructor', 'admin'].includes(user?.role);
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
 * Returns full course detail with ordered modules and user progress per module.
 */
async function getCourseById(req, res, next) {
  try {
    const { courseId } = req.params;
    if (!isValidUuid(courseId)) {
      return res.status(400).json({ error: 'Invalid courseId UUID format' });
    }

    const course = await Course.findByPk(courseId, {
      include: [
        {
          model: Module,
          as: 'modules',
          required: false,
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

    return res.status(200).json({
      id: course.id,
      title: course.title,
      description: course.description,
      bannerUrl: course.bannerUrl,
      promoVideoUrl: course.promoVideoUrl,
      price: Number(course.price) || 0,
      isPublished: course.isPublished === true,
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
 * Deletes a course and cascades to its modules, blocks, and user progress.
 */
async function deleteCourse(req, res, next) {
  try {
    const { courseId } = req.params;
    if (!isValidUuid(courseId)) {
      return res.status(400).json({ error: 'Invalid courseId UUID format' });
    }

    const course = await Course.findByPk(courseId);
    if (!course) {
      return res.status(404).json({ error: 'Curso no encontrado' });
    }

    await course.destroy();
    return res.status(200).json({
      message: 'Curso eliminado',
      deletedId: courseId,
    });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  listCourses,
  createCourse,
  getCourseById,
  updateCourse,
  deleteCourse,
};
