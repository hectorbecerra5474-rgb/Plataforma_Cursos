const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const jwt = require('jsonwebtoken');

const { app } = require('../server');
const {
  User,
  Course,
  Module,
  UserModuleProgress,
  Certificate,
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

describe('Certificates SHA-256 & Verification API', () => {
  const original = {};
  const userId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  const courseId = '11111111-1111-4111-8111-111111111111';
  let token;

  before(async () => {
    original.courseFindByPk = Course.findByPk;
    original.moduleFindAll = Module.findAll;
    original.progressFindAll = UserModuleProgress.findAll;
    original.userFindByPk = User.findByPk;
    original.certFindOne = Certificate.findOne;
    original.certCreate = Certificate.create;

    token = jwt.sign(
      { id: userId, username: 'hector', role: 'student' },
      process.env.JWT_SECRET || 'dev-lms-secret-key',
      { algorithm: 'HS256' }
    );

    server = http.createServer(app);
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    const { port } = server.address();
    baseUrl = `http://127.0.0.1:${port}`;
  });

  after(async () => {
    Course.findByPk = original.courseFindByPk;
    Module.findAll = original.moduleFindAll;
    UserModuleProgress.findAll = original.progressFindAll;
    User.findByPk = original.userFindByPk;
    Certificate.findOne = original.certFindOne;
    Certificate.create = original.certCreate;
    await new Promise((resolve) => server.close(resolve));
  });

  it('defines Certificate model with 0x+64 hash field and associations', () => {
    assert.ok(Certificate.rawAttributes.userId);
    assert.ok(Certificate.rawAttributes.courseId);
    assert.ok(Certificate.rawAttributes.certificateHash);
    assert.ok(Certificate.rawAttributes.issuedAt);
    assert.ok(User.associations.certificates);
    assert.ok(Course.associations.certificates);
  });

  it('POST /api/courses/:courseId/certificate returns 403 if not 100% completed', async () => {
    Course.findByPk = async (id) => ({ id, title: 'Curso Lógica' });
    Module.findAll = async () => [{ id: 'm1' }, { id: 'm2' }];
    UserModuleProgress.findAll = async () => [{ moduleId: 'm1' }];

    const res = await request(
      'POST',
      `/api/courses/${courseId}/certificate`,
      { headers: { Authorization: `Bearer ${token}` } }
    );

    assert.equal(res.status, 403);
  });

  it('POST /api/courses/:courseId/certificate issues 0x+64 SHA-256 certificate at 100%', async () => {
    Course.findByPk = async (id) => ({ id, title: 'Curso Lógica' });
    Module.findAll = async () => [{ id: 'm1' }, { id: 'm2' }];
    UserModuleProgress.findAll = async () => [
      { moduleId: 'm1' },
      { moduleId: 'm2' },
    ];
    User.findByPk = async (id) => ({ id, username: 'hector' });
    Certificate.findOne = async () => null;
    Certificate.create = async (payload) => ({
      id: 'cert-1',
      ...payload,
    });

    const res = await request(
      'POST',
      `/api/courses/${courseId}/certificate`,
      { headers: { Authorization: `Bearer ${token}` } }
    );

    assert.equal(res.status, 201);
    assert.match(res.data.certificate.certificateHash, /^0x[0-9a-f]{64}$/);
    assert.equal(res.data.certificate.studentName, 'hector');
    assert.equal(res.data.certificate.courseTitle, 'Curso Lógica');
  });

  it('GET /api/certificates/verify/:hash returns 200 if found or 404 if invalid', async () => {
    const validHash = '0x' + 'a'.repeat(64);
    Certificate.findOne = async ({ where }) =>
      where.certificateHash === validHash
        ? {
            certificateHash: validHash,
            issuedAt: new Date('2026-12-03T12:00:00Z'),
            user: { username: 'hector' },
            course: { title: 'Curso Lógica' },
          }
        : null;

    const okRes = await request(
      'GET',
      `/api/certificates/verify/${validHash.toUpperCase()}`
    );
    assert.equal(okRes.status, 200);
    assert.equal(okRes.data.verified, true);
    assert.equal(okRes.data.studentName, 'hector');
    assert.equal(okRes.data.courseTitle, 'Curso Lógica');

    const badRes = await request('GET', '/api/certificates/verify/0xdeadbeef');
    assert.equal(badRes.status, 404);
    assert.equal(badRes.data.verified, false);
  });
});
