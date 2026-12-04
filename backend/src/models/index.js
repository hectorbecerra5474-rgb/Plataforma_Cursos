const sequelize = require('../config/database');
const Course = require('./Course');
const Module = require('./Module');
const Block = require('./Block');
const User = require('./User');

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

module.exports = {
  sequelize,
  Course,
  Module,
  Block,
  User,
};
