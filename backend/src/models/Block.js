const { DataTypes } = require('sequelize');
const sequelize = require('../config/database');

const BLOCK_TYPES = [
  'TEXT',
  'CARD',
  'MULTIPLE_CHOICE',
  'TRUE_FALSE',
  'MATCHING',
  'BUILD',
  'VIDEO',
];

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
    },
    content: {
      type: DataTypes.JSONB,
      allowNull: false,
      defaultValue: {},
    },
    isPublished: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
    },
  },
  {
    tableName: 'blocks',
    timestamps: true,
    indexes: [
      {
        fields: ['moduleId', 'orderIndex'],
      },
    ],
  }
);

Block.BLOCK_TYPES = BLOCK_TYPES;

module.exports = Block;
