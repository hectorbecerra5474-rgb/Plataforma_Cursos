const express = require('express');
const {
  authenticateJWT,
  requireEditorAccess,
} = require('../middlewares/authMiddleware');
const {
  updateBlockContent,
  deleteBlock,
} = require('../controllers/blockController');

const router = express.Router();

router.use(authenticateJWT);

router.put('/:blockId', requireEditorAccess, updateBlockContent);
router.delete('/:blockId', requireEditorAccess, deleteBlock);

module.exports = router;
