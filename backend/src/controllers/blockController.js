const { Block } = require('../models');
const { isValidUuid, isPlainObject } = require('../utils/validators');

/**
 * PUT /api/blocks/:blockId
 * Updates the content JSONB payload of an existing block.
 */
async function updateBlockContent(req, res, next) {
  try {
    const { blockId } = req.params;
    const { content } = req.body;

    if (!isValidUuid(blockId)) {
      return res.status(400).json({ error: 'Invalid blockId UUID format' });
    }

    if (!isPlainObject(content)) {
      return res.status(400).json({
        error: 'Invalid content: must be a JSON object',
      });
    }

    const block = await Block.findByPk(blockId);
    if (!block) {
      return res.status(404).json({ error: 'Block not found' });
    }

    block.content = content;
    await block.save();

    return res.status(200).json(block);
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  updateBlockContent,
};
