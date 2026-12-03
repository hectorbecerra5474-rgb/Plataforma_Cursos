const express = require('express');
const { authenticateJWT } = require('../middlewares/authMiddleware');
const { updateBlockContent } = require('../controllers/blockController');

const router = express.Router();

router.use(authenticateJWT);

router.put('/:blockId', updateBlockContent);

module.exports = router;
