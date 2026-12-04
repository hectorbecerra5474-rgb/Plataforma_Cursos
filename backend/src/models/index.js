const sequelize = require('../config/database');
const Course = require('./Course');
const Module = require('./Module');
const Block = require('./Block');
const User = require('./User');
const UserModuleProgress = require('./UserModuleProgress');
const Certificate = require('./Certificate');
const CoursePurchase = require('./CoursePurchase');

// Associations
User.hasMany(Course, {
  foreignKey: 'authorId',
  as: 'courses',
});
Course.belongsTo(User, {
  foreignKey: 'authorId',
  as: 'author',
});

Course.hasMany(Module, {
  foreignKey: 'courseId',
  as: 'modules',
  onDelete: 'CASCADE',
});
Module.belongsTo(Course, {
  foreignKey: 'courseId',
  as: 'course',
});

Module.hasMany(Block, {
  foreignKey: 'moduleId',
  as: 'blocks',
  onDelete: 'CASCADE',
});
Block.belongsTo(Module, {
  foreignKey: 'moduleId',
  as: 'module',
});

User.hasMany(UserModuleProgress, {
  foreignKey: 'userId',
  as: 'moduleProgress',
  onDelete: 'CASCADE',
});
UserModuleProgress.belongsTo(User, {
  foreignKey: 'userId',
  as: 'user',
});

Module.hasMany(UserModuleProgress, {
  foreignKey: 'moduleId',
  as: 'userProgress',
  onDelete: 'CASCADE',
});
UserModuleProgress.belongsTo(Module, {
  foreignKey: 'moduleId',
  as: 'module',
});

User.hasMany(Certificate, {
  foreignKey: 'userId',
  as: 'certificates',
  onDelete: 'CASCADE',
});
Certificate.belongsTo(User, {
  foreignKey: 'userId',
  as: 'user',
});

Course.hasMany(Certificate, {
  foreignKey: 'courseId',
  as: 'certificates',
  onDelete: 'CASCADE',
});
Certificate.belongsTo(Course, {
  foreignKey: 'courseId',
  as: 'course',
});

User.hasMany(CoursePurchase, {
  foreignKey: 'userId',
  as: 'purchases',
  onDelete: 'CASCADE',
});
CoursePurchase.belongsTo(User, {
  foreignKey: 'userId',
  as: 'user',
});

Course.hasMany(CoursePurchase, {
  foreignKey: 'courseId',
  as: 'purchases',
  onDelete: 'CASCADE',
});
CoursePurchase.belongsTo(Course, {
  foreignKey: 'courseId',
  as: 'course',
});

module.exports = {
  sequelize,
  Course,
  Module,
  Block,
  User,
  UserModuleProgress,
  Certificate,
  CoursePurchase,
};
