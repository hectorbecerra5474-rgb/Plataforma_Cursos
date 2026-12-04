const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');

const { app } = require('../server');
const {
  User,
  Course,
  UserModuleProgress,
  CoursePurchase,
} = require('../src/models');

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

describe('User Profile, My Courses & Achievements API Verification', () => {
  const original = {};
  const userId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  let token;

  before(async () => {
    original.userFindByPk = User.findByPk;
    original.userFindOne = User.findOne;
    original.courseFindAll = Course.findAll;
    original.progressFindAll = UserModuleProgress.findAll;
    original.purchaseFindAll = CoursePurchase.findAll;

    token = jwt.sign(
      { id: userId, username: 'student1', role: 'student' },
      process.env.JWT_SECRET || 'dev-lms-secret-key',
      { algorithm: 'HS256' }
    );

    server = http.createServer(app);
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    const { port } = server.address();
    baseUrl = `http://127.0.0.1:${port}`;
  });

  after(async () => {
    User.findByPk = original.userFindByPk;
    User.findOne = original.userFindOne;
    Course.findAll = original.courseFindAll;
    UserModuleProgress.findAll = original.progressFindAll;
    CoursePurchase.findAll = original.purchaseFindAll;
    await new Promise((resolve) => server.close(resolve));
  });

  it('PATCH /api/auth/profile normalizes username, checks 409 uniqueness, and updates user', async () => {
    const mockUser = {
      id: userId,
      username: 'student1',
      role: 'student',
      async save() {},
    };
    User.findByPk = async () => mockUser;
    User.findOne = async ({ where }) =>
      where.username === 'taken_name' ? { id: 'other-id' } : null;

    const conflictRes = await request('PATCH', '/api/auth/profile', {
      headers: { Authorization: `Bearer ${token}` },
      body: { username: 'taken_name' },
    });
    assert.equal(conflictRes.status, 409);

    const okRes = await request('PATCH', '/api/auth/profile', {
      headers: { Authorization: `Bearer ${token}` },
      body: { username: '  New_Handle ' },
    });
    assert.equal(okRes.status, 200);
    assert.equal(okRes.data.user.username, 'new_handle');
  });

  it('PATCH /api/auth/password verifies currentPassword and hashes newPassword', async () => {
    const oldHash = await bcrypt.hash('oldpass1', 10);
    const mockUser = {
      id: userId,
      passwordHash: oldHash,
      async save() {},
    };
    User.findByPk = async () => mockUser;

    const wrongRes = await request('PATCH', '/api/auth/password', {
      headers: { Authorization: `Bearer ${token}` },
      body: { currentPassword: 'wrong', newPassword: 'newpass123' },
    });
    assert.equal(wrongRes.status, 401);
    assert.equal(wrongRes.data.error, 'La contraseña actual es incorrecta');

    const okRes = await request('PATCH', '/api/auth/password', {
      headers: { Authorization: `Bearer ${token}` },
      body: { currentPassword: 'oldpass1', newPassword: 'newpass123' },
    });
    assert.equal(okRes.status, 200);
    const updatedMatches = await bcrypt.compare(
      'newpass123',
      mockUser.passwordHash
    );
    assert.equal(updatedMatches, true);
  });

  it('GET /api/users/me/courses returns enrollment, completion, and isPaid flags', async () => {
    CoursePurchase.findAll = async () => [];
    UserModuleProgress.findAll = async () => [
      { moduleId: 'm1' },
      { moduleId: 'm2' },
    ];
    Course.findAll = async () => [
      {
        id: 'c1',
        title: 'Curso Completo',
        description: 'Desc',
        bannerUrl: null,
        promoVideoUrl: null,
        price: '10.00',
        isPublished: true,
        authorId: 'other',
        modules: [{ id: 'm1' }, { id: 'm2' }],
      },
      {
        id: 'c2',
        title: 'Curso No Iniciado',
        description: 'Desc 2',
        bannerUrl: null,
        promoVideoUrl: null,
        price: '0.00',
        isPublished: true,
        authorId: userId,
        modules: [{ id: 'm3' }],
      },
    ];

    const res = await request('GET', '/api/users/me/courses', {
      headers: { Authorization: `Bearer ${token}` },
    });

    assert.equal(res.status, 200);
    assert.equal(res.data[0].isCompleted, true);
    assert.equal(res.data[0].isEnrolled, true);
    assert.equal(res.data[0].isPaid, true);
    assert.equal(res.data[1].isCompleted, false);
    assert.equal(res.data[1].isEnrolled, true);
    assert.equal(res.data[1].isPaid, false);
  });

  it('GET /api/users/me/achievements evaluates 3 modules and 1 course badges', async () => {
    UserModuleProgress.findAll = async () => [
      { moduleId: 'm1' },
      { moduleId: 'm2' },
      { moduleId: 'm3' },
    ];
    Course.findAll = async () => [
      {
        id: 'c1',
        modules: [{ id: 'm1' }, { id: 'm2' }],
      },
      {
        id: 'c2',
        modules: [{ id: 'm3' }, { id: 'm4' }],
      },
    ];

    const res = await request('GET', '/api/users/me/achievements', {
      headers: { Authorization: `Bearer ${token}` },
    });

    assert.equal(res.status, 200);
    assert.equal(res.data.stats.completedModulesCount, 3);
    assert.equal(res.data.stats.completedCoursesCount, 1);
    assert.equal(res.data.achievements.length, 2);
    assert.equal(res.data.achievements[0].unlocked, true);
    assert.equal(res.data.achievements[1].unlocked, true);
  });
});
