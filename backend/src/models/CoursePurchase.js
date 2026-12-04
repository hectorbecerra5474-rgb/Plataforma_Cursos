const { DataTypes } = require('sequelize');
const sequelize = require('../config/database');

const CoursePurchase = sequelize.define(
  'CoursePurchase',
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    userId: {
      type: DataTypes.UUID,
      allowNull: false,
      references: {
        model: 'users',
        key: 'id',
      },
      onDelete: 'CASCADE',
      onUpdate: 'CASCADE',
    },
    courseId: {
      type: DataTypes.UUID,
      allowNull: false,
      references: {
        model: 'courses',
        key: 'id',
      },
      onDelete: 'CASCADE',
      onUpdate: 'CASCADE',
    },
    stripePaymentIntentId: {
      type: DataTypes.STRING,
      unique: true,
      allowNull: false,
    },
    amount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
    },
    currency: {
      type: DataTypes.STRING,
      allowNull: false,
      defaultValue: 'mxn',
    },
    status: {
      type: DataTypes.STRING,
      allowNull: false,
      defaultValue: 'succeeded',
      validate: {
        isIn: [['succeeded', 'pending', 'failed']],
      },
    },
  },
  {
    tableName: 'course_purchases',
    timestamps: true,
    indexes: [
      {
        unique: true,
        fields: ['userId', 'courseId'],
      },
    ],
  }
);

module.exports = CoursePurchase;
