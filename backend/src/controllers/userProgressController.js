const { Op } = require('sequelize');
const {
  Course,
  Module,
  UserModuleProgress,
  CoursePurchase,
} = require('../models');
const { isValidUuid } = require('../utils/validators');

async function getCompletedModuleSet(userId) {
  if (!isValidUuid(userId)) {
    return new Set();
  }

  const rows = await UserModuleProgress.findAll({
    where: {
      userId,
      isCompleted: true,
    },
    attributes: ['moduleId'],
  });

  return new Set(rows.map((r) => r.moduleId));
}

/**
 * GET /api/users/me/courses
 * Returns published courses (and drafts authored by the user) with module completion counts.
 */
async function getMyCourses(req, res, next) {
  try {
    const userId = req.user?.id;
    const validUser = isValidUuid(userId);

    const whereClause = validUser
      ? { [Op.or]: [{ isPublished: true }, { authorId: userId }] }
      : { isPublished: true };

    const courses = await Course.findAll({
      where: whereClause,
      include: [
        {
          model: Module,
          as: 'modules',
          attributes: ['id', 'isPublished'],
          where: { isPublished: true },
          required: false,
        },
      ],
      order: [['createdAt', 'ASC']],
    });

    const completedSet = await getCompletedModuleSet(userId);
    let purchasedSet = new Set();
    if (validUser && courses.length > 0) {
      const purchases = await CoursePurchase.findAll({
        where: {
          userId,
          courseId: courses.map((c) => c.id),
          status: 'succeeded',
        },
        attributes: ['courseId'],
      });
      purchasedSet = new Set(purchases.map((p) => p.courseId));
    }

    const result = courses.map((course) => {
      const publishedModules = course.modules || [];
      const totalModules = publishedModules.length;
      const completedModules = publishedModules.filter((m) =>
        completedSet.has(m.id)
      ).length;
      const isCompleted = totalModules > 0 && completedModules >= totalModules;
      const isPaid = Number(course.price) > 0;
      const isPurchased =
        !isPaid ||
        (validUser && course.authorId === userId) ||
        purchasedSet.has(course.id);
      const isEnrolled =
        completedModules > 0 ||
        (validUser && course.authorId === userId) ||
        (isPaid && purchasedSet.has(course.id));

      return {
        id: course.id,
        title: course.title,
        description: course.description,
        bannerUrl: course.bannerUrl,
        promoVideoUrl: course.promoVideoUrl,
        price: Number(course.price) || 0,
        isPublished: course.isPublished === true,
        isPurchased,
        authorId: course.authorId,
        totalModules,
        completedModules,
        isEnrolled,
        isCompleted,
        isPaid,
      };
    });

    return res.status(200).json(result);
  } catch (err) {
    return next(err);
  }
}

/**
 * GET /api/users/me/achievements
 * Computes completed module and course counts and returns unlocked achievement badges.
 */
async function getMyAchievements(req, res, next) {
  try {
    const userId = req.user?.id;
    const completedSet = await getCompletedModuleSet(userId);
    const completedModulesCount = completedSet.size;

    const publishedCourses = await Course.findAll({
      where: { isPublished: true },
      include: [
        {
          model: Module,
          as: 'modules',
          attributes: ['id', 'isPublished'],
          where: { isPublished: true },
          required: false,
        },
      ],
    });

    let completedCoursesCount = 0;
    for (const course of publishedCourses) {
      const publishedModules = course.modules || [];
      const totalModules = publishedModules.length;
      if (totalModules === 0) continue;
      const completedInCourse = publishedModules.filter((m) =>
        completedSet.has(m.id)
      ).length;
      if (completedInCourse >= totalModules) {
        completedCoursesCount += 1;
      }
    }

    const achievements = [
      {
        id: 'complete_3_modules',
        title: 'Aprendiz Constante',
        description: 'Termina 3 módulos o exámenes',
        current: completedModulesCount,
        target: 3,
        unlocked: completedModulesCount >= 3,
      },
      {
        id: 'complete_1_course',
        title: 'Curso Dominado',
        description: 'Termina 1 curso completo al 100%',
        current: completedCoursesCount,
        target: 1,
        unlocked: completedCoursesCount >= 1,
      },
    ];

    return res.status(200).json({
      stats: {
        completedModulesCount,
        completedCoursesCount,
      },
      achievements,
    });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  getMyCourses,
  getMyAchievements,
};
