const express = require('express');
const { authenticateJWT } = require('../middlewares/authMiddleware');
const {
  getModuleById,
  createModuleBlock,
} = require('../controllers/moduleController');

const router = express.Router();

router.use(authenticateJWT);

router.get('/:moduleId', getModuleById);
router.post('/:moduleId/blocks', createModuleBlock);

module.exports = router;
