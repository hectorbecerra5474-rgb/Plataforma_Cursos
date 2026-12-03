const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const jwt = require('jsonwebtoken');

const { app } = require('../server');
const { sequelize, Course, Module, Block } = require('../src/models');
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

describe('LMS Backend Step 1 Verification', () => {
  const originalMethods = {};

  before(async () => {
    originalMethods.transaction = sequelize.transaction;
    originalMethods.moduleFindByPk = Module.findByPk;
    originalMethods.blockMax = Block.max;
    originalMethods.blockCreate = Block.create;
    originalMethods.blockFindByPk = Block.findByPk;

    server = http.createServer(app);
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    const { port } = server.address();
    baseUrl = `http://127.0.0.1:${port}`;
  });

  after(async () => {
    sequelize.transaction = originalMethods.transaction;
    Module.findByPk = originalMethods.moduleFindByPk;
    Block.max = originalMethods.blockMax;
    Block.create = originalMethods.blockCreate;
    Block.findByPk = originalMethods.blockFindByPk;
    await new Promise((resolve) => server.close(resolve));
  });

  beforeEach(() => {
    sequelize.transaction = async () => ({
      commit: async () => {},
      rollback: async () => {},
    });
  });

  it('defines Course, Module, Block models and associations correctly', () => {
    assert.ok(Course.rawAttributes.id);
    assert.ok(Course.rawAttributes.title);
    assert.ok(Course.rawAttributes.description);

    assert.ok(Module.rawAttributes.id);
    assert.ok(Module.rawAttributes.courseId);
    assert.ok(Module.rawAttributes.title);
    assert.ok(Module.rawAttributes.orderIndex);

    assert.ok(Block.rawAttributes.id);
    assert.ok(Block.rawAttributes.moduleId);
    assert.ok(Block.rawAttributes.type);
    assert.deepEqual(Block.rawAttributes.type.values, [
      'TEXT',
      'CARD',
      'QUIZ',
      'VIDEO',
      'MATCHING',
    ]);
    assert.ok(Block.rawAttributes.orderIndex);
    assert.ok(Block.rawAttributes.content);

    assert.ok(Course.associations.modules);
    assert.equal(Course.associations.modules.associationType, 'HasMany');
    assert.ok(Module.associations.blocks);
    assert.equal(Module.associations.blocks.associationType, 'HasMany');
  });

  it('rejects requests without a valid JWT token', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    const noAuth = await request('GET', `/api/modules/${moduleId}`);
    assert.equal(noAuth.status, 401);

    const badAuth = await request('GET', `/api/modules/${moduleId}`, {
      headers: { Authorization: 'Bearer invalid-token' },
    });
    assert.equal(badAuth.status, 401);
  });

  it('GET /api/modules/:moduleId returns module and ordered blocks with hardcoded local token', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    let capturedOptions;

    Module.findByPk = async (id, options) => {
      capturedOptions = options;
      return {
        id,
        courseId: '22222222-2222-4222-8222-222222222222',
        title: 'Intro Module',
        orderIndex: 0,
        blocks: [
          { id: '33333333-3333-4333-8333-333333333333', orderIndex: 0, type: 'TEXT' },
          { id: '44444444-4444-4444-8444-444444444444', orderIndex: 1, type: 'QUIZ' },
        ],
      };
    };

    const res = await request('GET', `/api/modules/${moduleId}`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
    });

    assert.equal(res.status, 200);
    assert.equal(res.data.id, moduleId);
    assert.equal(res.data.blocks.length, 2);
    assert.deepEqual(capturedOptions.order, [
      [{ model: Block, as: 'blocks' }, 'orderIndex', 'ASC'],
    ]);
  });

  it('POST /api/modules/:moduleId/blocks calculates next orderIndex and creates block with signed JWT', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    const signedJwt = jwt.sign(
      { id: 'user-1', role: 'author' },
      process.env.JWT_SECRET || 'dev-lms-secret-key'
    );

    Module.findByPk = async (id) => ({ id, title: 'Module 1' });
    Block.max = async () => 2;
    Block.create = async (payload) => ({
      id: '55555555-5555-4555-8555-555555555555',
      ...payload,
    });

    const res = await request('POST', `/api/modules/${moduleId}/blocks`, {
      headers: { Authorization: `Bearer ${signedJwt}` },
      body: {
        type: 'TEXT',
        content: { markdown: '# Hello LMS' },
      },
    });

    assert.equal(res.status, 201);
    assert.equal(res.data.moduleId, moduleId);
    assert.equal(res.data.type, 'TEXT');
    assert.equal(res.data.orderIndex, 3);
    assert.deepEqual(res.data.content, { markdown: '# Hello LMS' });
  });

  it('PUT /api/blocks/:blockId updates block content', async () => {
    const blockId = '55555555-5555-4555-8555-555555555555';
    const mockBlock = {
      id: blockId,
      type: 'TEXT',
      content: { markdown: 'old' },
      async save() {
        return this;
      },
    };

    Block.findByPk = async (id) => (id === blockId ? mockBlock : null);

    const res = await request('PUT', `/api/blocks/${blockId}`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: {
        content: { markdown: 'updated content' },
      },
    });

    assert.equal(res.status, 200);
    assert.deepEqual(res.data.content, { markdown: 'updated content' });
  });
});
