const { sequelize, Module, Block } = require('../models');
const { isValidUuid, isPlainObject } = require('../utils/validators');

/**
 * GET /api/modules/:moduleId
 * Returns a module and all of its blocks ordered by orderIndex ascending.
 */
async function getModuleById(req, res, next) {
  try {
    const { moduleId } = req.params;

    if (!isValidUuid(moduleId)) {
      return res.status(400).json({ error: 'Invalid moduleId UUID format' });
    }

    const moduleRecord = await Module.findByPk(moduleId, {
      include: [
        {
          model: Block,
          as: 'blocks',
        },
      ],
      order: [[{ model: Block, as: 'blocks' }, 'orderIndex', 'ASC']],
    });

    if (!moduleRecord) {
      return res.status(404).json({ error: 'Module not found' });
    }

    return res.status(200).json(moduleRecord);
  } catch (err) {
    return next(err);
  }
}

/**
 * POST /api/modules/:moduleId/blocks
 * Creates a new block at the next sequential orderIndex for the given module.
 */
async function createModuleBlock(req, res, next) {
  const transaction = await sequelize.transaction();

  try {
    const { moduleId } = req.params;
    const { type, content } = req.body;

    if (!isValidUuid(moduleId)) {
      await transaction.rollback();
      return res.status(400).json({ error: 'Invalid moduleId UUID format' });
    }

    if (!Block.BLOCK_TYPES.includes(type)) {
      await transaction.rollback();
      return res.status(400).json({
        error: `Invalid block type. Allowed types: ${Block.BLOCK_TYPES.join(', ')}`,
      });
    }

    if (!isPlainObject(content)) {
      await transaction.rollback();
      return res.status(400).json({
        error: 'Invalid content: must be a JSON object',
      });
    }

    const moduleRecord = await Module.findByPk(moduleId, { transaction });
    if (!moduleRecord) {
      await transaction.rollback();
      return res.status(404).json({ error: 'Module not found' });
    }

    const maxOrderIndex = await Block.max('orderIndex', {
      where: { moduleId },
      transaction,
    });

    const nextOrderIndex =
      typeof maxOrderIndex === 'number' && !Number.isNaN(maxOrderIndex)
        ? maxOrderIndex + 1
        : 0;

    const createdBlock = await Block.create(
      {
        moduleId,
        type,
        orderIndex: nextOrderIndex,
        content,
      },
      { transaction }
    );

    await transaction.commit();
    return res.status(201).json(createdBlock);
  } catch (err) {
    await transaction.rollback();
    return next(err);
  }
}

module.exports = {
  getModuleById,
  createModuleBlock,
};
