const { sequelize, Block, Module, Course } = require('../models');
const {
  isValidUuid,
  validateBlockContent,
  normalizeBlockContent,
} = require('../utils/validators');

const BLOCK_COURSE_INCLUDE = [
  {
    model: Module,
    as: 'module',
    attributes: ['id', 'courseId'],
    include: [
      {
        model: Course,
        as: 'course',
        attributes: ['id', 'authorId'],
      },
    ],
  },
];

function isCourseManager(course, user) {
  if (!course) return false;
  if (user?.role === 'admin') return true;
  return user?.id != null && course.authorId === user.id;
}

/**
 * PUT /api/blocks/:blockId
 * Updates content (and optional orderIndex) of an existing block.
 * Marks isPublished = false by default unless explicitly specified.
 */
async function updateBlockContent(req, res, next) {
  try {
    const { blockId } = req.params;
    const { content, orderIndex, isPublished } = req.body;

    if (!isValidUuid(blockId)) {
      return res.status(400).json({ error: 'Invalid blockId UUID format' });
    }

    const block = await Block.findByPk(blockId, {
      include: BLOCK_COURSE_INCLUDE,
    });
    if (!block) {
      return res.status(404).json({ error: 'Block not found' });
    }

    if (!isCourseManager(block.module?.course, req.user)) {
      return res.status(403).json({
        error: 'Forbidden: only the course author or an admin can modify this block',
      });
    }

    const contentError = validateBlockContent(block.type, content);
    if (contentError) {
      return res.status(400).json({ error: contentError });
    }

    if (orderIndex !== undefined) {
      if (!Number.isInteger(orderIndex) || orderIndex < 0) {
        return res.status(400).json({
          error: 'Invalid orderIndex: must be a non-negative integer',
        });
      }
      block.orderIndex = orderIndex;
    }

    block.content = normalizeBlockContent(block.type, content);
    block.isPublished = typeof isPublished === 'boolean' ? isPublished : false;
    await block.save();

    return res.status(200).json(block);
  } catch (err) {
    return next(err);
  }
}

/**
 * DELETE /api/blocks/:blockId
 * Deletes a block and renormalizes remaining orderIndex values within a transaction.
 */
async function deleteBlock(req, res, next) {
  const transaction = await sequelize.transaction();

  try {
    const { blockId } = req.params;

    if (!isValidUuid(blockId)) {
      await transaction.rollback();
      return res.status(400).json({ error: 'Invalid blockId UUID format' });
    }

    const block = await Block.findByPk(blockId, {
      include: BLOCK_COURSE_INCLUDE,
      transaction,
    });
    if (!block) {
      await transaction.rollback();
      return res.status(404).json({ error: 'Block not found' });
    }

    if (!isCourseManager(block.module?.course, req.user)) {
      await transaction.rollback();
      return res.status(403).json({
        error: 'Forbidden: only the course author or an admin can modify this block',
      });
    }

    const { moduleId } = block;
    await block.destroy({ transaction });

    const remainingBlocks = await Block.findAll({
      where: { moduleId },
      order: [
        ['orderIndex', 'ASC'],
        ['createdAt', 'ASC'],
      ],
      transaction,
    });

    for (let i = 0; i < remainingBlocks.length; i += 1) {
      if (remainingBlocks[i].orderIndex !== i) {
        remainingBlocks[i].orderIndex = i;
        await remainingBlocks[i].save({ transaction });
      }
    }

    await transaction.commit();
    return res.status(200).json({
      message: 'Block deleted',
      deletedId: blockId,
    });
  } catch (err) {
    await transaction.rollback();
    return next(err);
  }
}

module.exports = {
  updateBlockContent,
  deleteBlock,
};
