const { DataTypes } = require('sequelize');
const sequelize = require('../config/database');

const AUTH_PROVIDERS = ['local', 'google'];
const USER_ROLES = ['student', 'instructor', 'admin'];

const User = sequelize.define(
  'User',
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    username: {
      type: DataTypes.STRING,
      unique: true,
      allowNull: false,
      set(value) {
        if (typeof value === 'string') {
          this.setDataValue('username', value.trim().toLowerCase());
        } else {
          this.setDataValue('username', value);
        }
      },
      validate: {
        notEmpty: true,
        len: [3, 50],
        is: /^\S+$/,
      },
    },
    passwordHash: {
      type: DataTypes.STRING,
      allowNull: true,
    },
    email: {
      type: DataTypes.STRING,
      unique: true,
      allowNull: true,
      validate: {
        isEmail: true,
      },
    },
    googleId: {
      type: DataTypes.STRING,
      unique: true,
      allowNull: true,
    },
    authProvider: {
      type: DataTypes.ENUM(...AUTH_PROVIDERS),
      allowNull: false,
      defaultValue: 'local',
    },
    role: {
      type: DataTypes.ENUM(...USER_ROLES),
      allowNull: false,
      defaultValue: 'student',
    },
  },
  {
    tableName: 'users',
    timestamps: true,
  }
);

User.AUTH_PROVIDERS = AUTH_PROVIDERS;
User.USER_ROLES = USER_ROLES;

module.exports = User;
