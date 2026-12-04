const express = require('express');
const { authenticateJWT } = require('../middlewares/authMiddleware');
const {
  getMyCourses,
  getMyAchievements,
} = require('../controllers/userProgressController');

const router = express.Router();

router.use(authenticateJWT);

router.get('/me/courses', getMyCourses);
router.get('/me/achievements', getMyAchievements);

module.exports = router;
