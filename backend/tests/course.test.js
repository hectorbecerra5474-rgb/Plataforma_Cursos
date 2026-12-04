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
  CoursePurchase,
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
    original.moduleMax = Module.max;
    original.moduleFindAll = Module.findAll;
    original.moduleFindByPk = Module.findByPk;
    original.progressFindAll = UserModuleProgress.findAll;
    original.progressFindOne = UserModuleProgress.findOne;
    original.progressCreate = UserModuleProgress.create;
    original.purchaseFindAll = CoursePurchase.findAll;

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
    Module.max = original.moduleMax;
    Module.findAll = original.moduleFindAll;
    Module.findByPk = original.moduleFindByPk;
    UserModuleProgress.findAll = original.progressFindAll;
    UserModuleProgress.findOne = original.progressFindOne;
    UserModuleProgress.create = original.progressCreate;
    CoursePurchase.findAll = original.purchaseFindAll;
    await new Promise((resolve) => server.close(resolve));
  });

  beforeEach(() => {
    sequelize.transaction = async () => ({
      commit: async () => {},
      rollback: async () => {},
    });
    CoursePurchase.findAll = async () => [];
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
      authorId: 'local-dev-user',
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

  it('POST /api/courses/:courseId/modules creates module or exam at next orderIndex', async () => {
    const courseId = '11111111-1111-4111-8111-111111111111';
    Course.findByPk = async (id) => ({ id, authorId: 'local-dev-user' });
    Module.max = async () => 1;
    Module.create = async (payload) => ({
      id: '44444444-4444-4444-8444-444444444444',
      ...payload,
    });

    const res = await request('POST', `/api/courses/${courseId}/modules`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: { title: 'Examen Final', isExam: true, passingScore: 80 },
    });

    assert.equal(res.status, 201);
    assert.equal(res.data.orderIndex, 2);
    assert.equal(res.data.isExam, true);
    assert.equal(res.data.passingScore, 80);
  });

  it('PATCH /api/courses/:courseId/modules/reorder updates orderIndex transactionally', async () => {
    const courseId = '11111111-1111-4111-8111-111111111111';
    const m1 = {
      id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
      orderIndex: 0,
      async save() {},
    };
    const m2 = {
      id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
      orderIndex: 1,
      async save() {},
    };

    Course.findByPk = async (id) => ({ id, authorId: 'local-dev-user' });
    Module.findAll = async () => [m1, m2];

    const res = await request(
      'PATCH',
      `/api/courses/${courseId}/modules/reorder`,
      {
        headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
        body: { orderedModuleIds: [m2.id, m1.id] },
      }
    );

    assert.equal(res.status, 200);
    assert.equal(m2.orderIndex, 0);
    assert.equal(m1.orderIndex, 1);
  });

  it('DELETE /api/modules/:moduleId deletes module and renormalizes orderIndex', async () => {
    const moduleId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
    const remaining = {
      id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
      orderIndex: 2,
      async save() {},
    };

    Module.findByPk = async () => ({
      id: moduleId,
      courseId: '11111111-1111-4111-8111-111111111111',
      course: { authorId: 'local-dev-user' },
      async destroy() {},
    });
    Module.findAll = async () => [remaining];

    const res = await request('DELETE', `/api/modules/${moduleId}`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
    });

    assert.equal(res.status, 200);
    assert.equal(remaining.orderIndex, 0);
  });

  it('POST /api/modules/:moduleId/complete evaluates exam score and updates UserModuleProgress', async () => {
    const userId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    const moduleId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
    const token = jwt.sign(
      { id: userId, username: 'student1', role: 'student' },
      process.env.JWT_SECRET || 'dev-lms-secret-key',
      { algorithm: 'HS256' }
    );

    Module.findByPk = async () => ({
      id: moduleId,
      isExam: true,
      passingScore: 80,
    });
    UserModuleProgress.findOne = async () => null;
    let createdPayload;
    UserModuleProgress.create = async (payload) => {
      createdPayload = payload;
      return payload;
    };

    const failRes = await request('POST', `/api/modules/${moduleId}/complete`, {
      headers: { Authorization: `Bearer ${token}` },
      body: { score: 60 },
    });
    assert.equal(failRes.status, 200);
    assert.equal(failRes.data.passed, false);
    assert.equal(createdPayload.isCompleted, false);
    assert.equal(createdPayload.bestScore, 60);

    const passRes = await request('POST', `/api/modules/${moduleId}/complete`, {
      headers: { Authorization: `Bearer ${token}` },
      body: { score: 90 },
    });
    assert.equal(passRes.status, 200);
    assert.equal(passRes.data.passed, true);
    assert.equal(createdPayload.isCompleted, true);
    assert.equal(createdPayload.bestScore, 90);
  });
});
