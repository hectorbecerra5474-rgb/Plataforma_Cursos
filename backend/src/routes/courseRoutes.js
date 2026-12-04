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
} = require('../controllers/courseController');

const router = express.Router();

router.use(authenticateJWT);

router.get('/', listCourses);
router.post('/', requireEditorAccess, createCourse);
router.get('/:courseId', getCourseById);
router.put('/:courseId', requireEditorAccess, updateCourse);
router.delete('/:courseId', requireEditorAccess, deleteCourse);

module.exports = router;
