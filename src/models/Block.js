const { DataTypes } = require('sequelize');
const sequelize = require('../config/database');

const BLOCK_TYPES = ['TEXT', 'CARD', 'QUIZ', 'VIDEO', 'MATCHING'];

const Block = sequelize.define(
  'Block',
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    moduleId: {
      type: DataTypes.UUID,
      allowNull: false,
      references: {
        model: 'modules',
        key: 'id',
      },
      onDelete: 'CASCADE',
      onUpdate: 'CASCADE',
    },
    type: {
      type: DataTypes.ENUM(...BLOCK_TYPES),
      allowNull: false,
    },
    orderIndex: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 0,
    },
    content: {
      type: DataTypes.JSONB,
      allowNull: false,
      defaultValue: {},
    },
  },
  {
    tableName: 'blocks',
    timestamps: true,
  }
);

Block.BLOCK_TYPES = BLOCK_TYPES;

module.exports = Block;
