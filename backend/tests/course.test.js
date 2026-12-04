const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const jwt = require('jsonwebtoken');

const { app } = require('../server');
const {
  sequelize,
  Course,
  Module,
  UserModuleProgress,
} = require('../src/models');
const { LOCAL_TEST_TOKEN } = require('../src/middlewares/authMiddleware');

let server;
let baseUrl;

async function request(method, path, { headers = {}, body } = {}) {
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...headers,
    },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const data = await res.json();
  return { status: res.status, data };
}

describe('Course Catalog, Cover & Progress API Verification', () => {
  const original = {};

  before(async () => {
    original.transaction = sequelize.transaction;
    original.courseCount = Course.count;
    original.courseFindAll = Course.findAll;
    original.courseCreate = Course.create;
    original.courseFindByPk = Course.findByPk;
    original.moduleCreate = Module.create;
    original.progressFindAll = UserModuleProgress.findAll;

    server = http.createServer(app);
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    const { port } = server.address();
    baseUrl = `http://127.0.0.1:${port}`;
  });

  after(async () => {
    sequelize.transaction = original.transaction;
    Course.count = original.courseCount;
    Course.findAll = original.courseFindAll;
    Course.create = original.courseCreate;
    Course.findByPk = original.courseFindByPk;
    Module.create = original.moduleCreate;
    UserModuleProgress.findAll = original.progressFindAll;
    await new Promise((resolve) => server.close(resolve));
  });

  beforeEach(() => {
    sequelize.transaction = async () => ({
      commit: async () => {},
      rollback: async () => {},
    });
  });

  it('defines new Course, Module, and UserModuleProgress fields', () => {
    assert.ok(Course.rawAttributes.bannerUrl);
    assert.ok(Course.rawAttributes.promoVideoUrl);
    assert.ok(Course.rawAttributes.price);

    assert.ok(Module.rawAttributes.isExam);
    assert.ok(Module.rawAttributes.passingScore);

    assert.ok(UserModuleProgress.rawAttributes.userId);
    assert.ok(UserModuleProgress.rawAttributes.moduleId);
    assert.ok(UserModuleProgress.rawAttributes.isCompleted);
    assert.ok(UserModuleProgress.rawAttributes.bestScore);
    assert.ok(UserModuleProgress.rawAttributes.completedAt);
  });

  it('GET /api/courses returns courses with published module and completion counts', async () => {
    const userId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    const token = jwt.sign(
      { id: userId, username: 'student1', role: 'student' },
      process.env.JWT_SECRET || 'dev-lms-secret-key',
      { algorithm: 'HS256' }
    );

    Course.count = async () => 1;
    Course.findAll = async () => [
      {
        id: '11111111-1111-4111-8111-111111111111',
        title: 'Lógica Matemática',
        description: 'Curso de lógica',
        bannerUrl: null,
        promoVideoUrl: null,
        price: '19.99',
        isPublished: true,
        authorId: userId,
        modules: [
          { id: 'm1', isPublished: true },
          { id: 'm2', isPublished: true },
          { id: 'm3', isPublished: false },
        ],
      },
    ];
    UserModuleProgress.findAll = async () => [
      { moduleId: 'm1', isCompleted: true, bestScore: 100 },
    ];

    const res = await request('GET', '/api/courses', {
      headers: { Authorization: `Bearer ${token}` },
    });

    assert.equal(res.status, 200);
    assert.equal(res.data.length, 1);
    assert.equal(res.data[0].totalModules, 2);
    assert.equal(res.data[0].completedModules, 1);
    assert.equal(res.data[0].price, 19.99);
  });

  it('POST /api/courses creates course + initial draft module atomically', async () => {
    const courseId = '22222222-2222-4222-8222-222222222222';
    Course.create = async (payload) => ({ id: courseId, ...payload });
    Module.create = async (payload) => ({
      id: '33333333-3333-4333-8333-333333333333',
      ...payload,
    });

    const badVideoRes = await request('POST', '/api/courses', {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: {
        title: 'Nuevo Curso',
        promoVideoUrl: 'https://vimeo.com/123',
      },
    });
    assert.equal(badVideoRes.status, 400);

    const res = await request('POST', '/api/courses', {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: {
        title: 'Nuevo Curso',
        description: '# Portada',
        price: 0,
      },
    });

    assert.equal(res.status, 201);
    assert.equal(res.data.title, 'Nuevo Curso');
    assert.equal(res.data.isPublished, false);
    assert.equal(res.data.modules.length, 1);
    assert.equal(res.data.modules[0].title, 'Módulo 1: Introducción');
  });

  it('GET /api/courses/:courseId returns modules with user progress', async () => {
    const courseId = '11111111-1111-4111-8111-111111111111';
    const userId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    const token = jwt.sign(
      { id: userId, username: 'student1', role: 'student' },
      process.env.JWT_SECRET || 'dev-lms-secret-key',
      { algorithm: 'HS256' }
    );

    Course.findByPk = async (id) => ({
      id,
      title: 'Curso 1',
      description: 'Descripción',
      bannerUrl: null,
      promoVideoUrl: 'https://youtu.be/dQw4w9WgXcQ',
      price: '0.00',
      isPublished: true,
      authorId: userId,
      modules: [
        {
          id: 'm1',
          courseId: id,
          title: 'Módulo 1',
          orderIndex: 0,
          isPublished: true,
          isExam: false,
          passingScore: 100,
        },
      ],
    });
    UserModuleProgress.findAll = async () => [
      { moduleId: 'm1', isCompleted: true, bestScore: 95 },
    ];

    const res = await request('GET', `/api/courses/${courseId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });

    assert.equal(res.status, 200);
    assert.equal(res.data.modules[0].isCompleted, true);
    assert.equal(res.data.modules[0].bestScore, 95);
  });

  it('PUT /api/courses/:courseId validates promoVideoUrl and updates course', async () => {
    const courseId = '11111111-1111-4111-8111-111111111111';
    const mockCourse = {
      id: courseId,
      title: 'Viejo',
      description: '',
      bannerUrl: null,
      promoVideoUrl: null,
      price: 0,
      isPublished: false,
      authorId: null,
      modules: [],
      async save() {
        return this;
      },
    };
    Course.findByPk = async () => mockCourse;

    const badRes = await request('PUT', `/api/courses/${courseId}`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: { promoVideoUrl: 'not-a-youtube-url' },
    });
    assert.equal(badRes.status, 400);

    const okRes = await request('PUT', `/api/courses/${courseId}`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: {
        title: 'Actualizado',
        promoVideoUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        price: 15,
        isPublished: true,
      },
    });
    assert.equal(okRes.status, 200);
    assert.equal(okRes.data.title, 'Actualizado');
    assert.equal(okRes.data.price, 15);
    assert.equal(okRes.data.isPublished, true);
  });
});
