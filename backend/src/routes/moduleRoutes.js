const express = require('express');
const {
  authenticateJWT,
  requireEditorAccess,
} = require('../middlewares/authMiddleware');
const {
  getDefaultModule,
  getModuleById,
  createModuleBlock,
  publishModule,
  getCourseCards,
  deleteModule,
  completeModule,
} = require('../controllers/moduleController');

const router = express.Router();

router.use(authenticateJWT);

router.get('/default', getDefaultModule);
router.get('/:moduleId/course-cards', getCourseCards);
router.get('/:moduleId', getModuleById);
router.post('/:moduleId/blocks', requireEditorAccess, createModuleBlock);
router.patch('/:moduleId/publish', requireEditorAccess, publishModule);
router.delete('/:moduleId', requireEditorAccess, deleteModule);
router.post('/:moduleId/complete', completeModule);

module.exports = router;
