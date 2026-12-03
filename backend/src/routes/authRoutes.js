const express = require('express');
const { authenticateJWT } = require('../middlewares/authMiddleware');
const { register, login, me } = require('../controllers/authController');

const router = express.Router();

router.post('/register', register);
router.post('/login', login);
router.get('/me', authenticateJWT, me);

module.exports = router;
