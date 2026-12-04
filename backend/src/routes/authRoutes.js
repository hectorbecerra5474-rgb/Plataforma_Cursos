const express = require('express');
const { authenticateJWT } = require('../middlewares/authMiddleware');
const {
  register,
  login,
  me,
  updateProfile,
  updatePassword,
} = require('../controllers/authController');

const router = express.Router();

router.post('/register', register);
router.post('/login', login);
router.get('/me', authenticateJWT, me);
router.patch('/profile', authenticateJWT, updateProfile);
router.patch('/password', authenticateJWT, updatePassword);

module.exports = router;
