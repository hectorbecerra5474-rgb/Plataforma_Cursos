const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');

const { app } = require('../server');
const { User } = require('../src/models');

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

describe('Auth API Verification', () => {
  const original = {};

  before(async () => {
    original.findOne = User.findOne;
    original.create = User.create;
    original.findByPk = User.findByPk;

    server = http.createServer(app);
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    const { port } = server.address();
    baseUrl = `http://127.0.0.1:${port}`;
  });

  after(async () => {
    User.findOne = original.findOne;
    User.create = original.create;
    User.findByPk = original.findByPk;
    await new Promise((resolve) => server.close(resolve));
  });

  it('defines User model fields for local and future Google OAuth2', () => {
    assert.ok(User.rawAttributes.id);
    assert.ok(User.rawAttributes.username);
    assert.ok(User.rawAttributes.passwordHash);
    assert.ok(User.rawAttributes.email);
    assert.ok(User.rawAttributes.googleId);
    assert.deepEqual(User.rawAttributes.authProvider.values, ['local', 'google']);
    assert.deepEqual(User.rawAttributes.role.values, [
      'student',
      'instructor',
      'admin',
    ]);
  });

  it('POST /api/auth/register hashes password, creates user, and returns 201 + HS256 JWT', async () => {
    User.findOne = async () => null;
    User.create = async (payload) => ({
      id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      username: payload.username,
      role: payload.role,
      passwordHash: payload.passwordHash,
    });

    const res = await request('POST', '/api/auth/register', {
      body: { username: '  Hector_Dev ', password: 'secret123' },
    });

    assert.equal(res.status, 201);
    assert.equal(res.data.user.username, 'hector_dev');
    assert.equal(res.data.user.role, 'student');
    assert.ok(res.data.token);

    const decoded = jwt.verify(
      res.data.token,
      process.env.JWT_SECRET || 'dev-lms-secret-key',
      { algorithms: ['HS256'] }
    );
    assert.equal(decoded.username, 'hector_dev');
  });

  it('POST /api/auth/register returns 409 when username already exists', async () => {
    User.findOne = async () => ({ id: 'existing-id', username: 'hector_dev' });

    const res = await request('POST', '/api/auth/register', {
      body: { username: 'hector_dev', password: 'secret123' },
    });

    assert.equal(res.status, 409);
  });

  it('POST /api/auth/login verifies bcrypt hash and returns token or 401', async () => {
    const hash = await bcrypt.hash('secret123', 10);
    User.findOne = async ({ where }) =>
      where.username === 'hector_dev'
        ? {
            id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
            username: 'hector_dev',
            role: 'student',
            passwordHash: hash,
          }
        : null;

    const okRes = await request('POST', '/api/auth/login', {
      body: { username: 'Hector_Dev', password: 'secret123' },
    });
    assert.equal(okRes.status, 200);
    assert.ok(okRes.data.token);

    const badRes = await request('POST', '/api/auth/login', {
      body: { username: 'hector_dev', password: 'wrong' },
    });
    assert.equal(badRes.status, 401);
    assert.equal(badRes.data.error, 'Credenciales inválidas');
  });

  it('GET /api/auth/me returns authenticated user when JWT is valid', async () => {
    const token = jwt.sign(
      {
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        username: 'hector_dev',
        role: 'student',
      },
      process.env.JWT_SECRET || 'dev-lms-secret-key',
      { algorithm: 'HS256', expiresIn: '7d' }
    );

    User.findByPk = async (id) => ({
      id,
      username: 'hector_dev',
      role: 'student',
      email: null,
      authProvider: 'local',
    });

    const res = await request('GET', '/api/auth/me', {
      headers: { Authorization: `Bearer ${token}` },
    });

    assert.equal(res.status, 200);
    assert.equal(res.data.user.username, 'hector_dev');
  });
});
