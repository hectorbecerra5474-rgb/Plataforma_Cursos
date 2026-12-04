const express = require('express');
const {
  authenticateJWT,
  requireEditorAccess,
} = require('../middlewares/authMiddleware');
const {
  listCourses,
  createCourse,
  getCourseById,
  updateCourse,
  deleteCourse,
  createCourseModule,
  reorderCourseModules,
} = require('../controllers/courseController');

const router = express.Router();

router.use(authenticateJWT);

router.get('/', listCourses);
router.post('/', requireEditorAccess, createCourse);
router.get('/:courseId', getCourseById);
router.put('/:courseId', requireEditorAccess, updateCourse);
router.delete('/:courseId', requireEditorAccess, deleteCourse);
router.post('/:courseId/modules', requireEditorAccess, createCourseModule);
router.patch(
  '/:courseId/modules/reorder',
  requireEditorAccess,
  reorderCourseModules
);

module.exports = router;
