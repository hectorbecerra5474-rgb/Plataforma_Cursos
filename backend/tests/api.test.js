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

describe('LMS Backend Polymorphic Blocks Verification', () => {
  const originalMethods = {};

  before(async () => {
    originalMethods.transaction = sequelize.transaction;
    originalMethods.courseCount = Course.count;
    originalMethods.moduleFindOne = Module.findOne;
    originalMethods.moduleFindByPk = Module.findByPk;
    originalMethods.blockMax = Block.max;
    originalMethods.blockCreate = Block.create;
    originalMethods.blockFindByPk = Block.findByPk;
    originalMethods.blockFindAll = Block.findAll;
    originalMethods.blockUpdate = Block.update;

    server = http.createServer(app);
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    const { port } = server.address();
    baseUrl = `http://127.0.0.1:${port}`;
  });

  after(async () => {
    sequelize.transaction = originalMethods.transaction;
    Course.count = originalMethods.courseCount;
    Module.findOne = originalMethods.moduleFindOne;
    Module.findByPk = originalMethods.moduleFindByPk;
    Block.max = originalMethods.blockMax;
    Block.create = originalMethods.blockCreate;
    Block.findByPk = originalMethods.blockFindByPk;
    Block.findAll = originalMethods.blockFindAll;
    Block.update = originalMethods.blockUpdate;
    await new Promise((resolve) => server.close(resolve));
  });

  beforeEach(() => {
    sequelize.transaction = async () => ({
      commit: async () => {},
      rollback: async () => {},
    });
  });

  it('defines Course, Module, Block models with polymorphic ENUM and associations', () => {
    assert.ok(Course.rawAttributes.id);
    assert.ok(Course.rawAttributes.title);
    assert.ok(Course.rawAttributes.isPublished);
    assert.ok(Course.rawAttributes.authorId);

    assert.ok(Module.rawAttributes.id);
    assert.ok(Module.rawAttributes.courseId);
    assert.ok(Module.rawAttributes.title);
    assert.ok(Module.rawAttributes.orderIndex);
    assert.ok(Module.rawAttributes.isPublished);

    assert.ok(Block.rawAttributes.id);
    assert.ok(Block.rawAttributes.moduleId);
    assert.deepEqual(Block.rawAttributes.type.values, [
      'TEXT',
      'CARD',
      'MULTIPLE_CHOICE',
      'TRUE_FALSE',
      'MATCHING',
      'BUILD',
      'VIDEO',
    ]);
    assert.ok(Block.rawAttributes.orderIndex);
    assert.ok(Block.rawAttributes.content);
    assert.ok(Block.rawAttributes.isPublished);

    assert.equal(Course.associations.modules.associationType, 'HasMany');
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

  it('GET /api/modules/default?publishedOnly=true returns seeded module with published filter', async () => {
    Course.count = async () => 1;
    let capturedOptions;

    Module.findOne = async (options) => {
      capturedOptions = options;
      return {
        id: '11111111-1111-4111-8111-111111111111',
        title: 'Módulo 1: Introducción',
        orderIndex: 0,
        isPublished: true,
        blocks: [
          {
            id: '33333333-3333-4333-8333-333333333333',
            type: 'TEXT',
            orderIndex: 0,
            isPublished: true,
            content: { markdown: '# Bienvenido' },
          },
        ],
      };
    };

    const res = await request('GET', '/api/modules/default?publishedOnly=true', {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
    });

    assert.equal(res.status, 200);
    assert.equal(res.data.title, 'Módulo 1: Introducción');
    assert.deepEqual(capturedOptions.include[0].where, { isPublished: true });
    assert.equal(capturedOptions.include[0].required, false);
  });

  it('POST /api/modules/:moduleId/blocks validates TEXT markdown and creates draft block', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    const signedJwt = jwt.sign(
      { id: 'local-dev-user', role: 'student' },
      process.env.JWT_SECRET || 'dev-lms-secret-key',
      { algorithm: 'HS256' }
    );

    const emptyMarkdownRes = await request(
      'POST',
      `/api/modules/${moduleId}/blocks`,
      {
        headers: { Authorization: `Bearer ${signedJwt}` },
        body: { type: 'TEXT', content: { markdown: '   ' } },
      }
    );
    assert.equal(emptyMarkdownRes.status, 400);

    Module.findByPk = async (id) => ({
      id,
      title: 'Module 1',
      course: { authorId: 'local-dev-user' },
    });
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
    assert.equal(res.data.orderIndex, 3);
    assert.equal(res.data.isPublished, false);
    assert.deepEqual(res.data.content, { markdown: '# Hello LMS' });
  });

  it('PUT /api/blocks/:blockId updates block content and marks draft by default', async () => {
    const blockId = '55555555-5555-4555-8555-555555555555';
    const mockBlock = {
      id: blockId,
      type: 'TEXT',
      isPublished: true,
      content: { markdown: 'old' },
      module: { course: { authorId: 'local-dev-user' } },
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
    assert.equal(res.data.isPublished, false);
    assert.deepEqual(res.data.content, { markdown: 'updated content' });
  });

  it('DELETE /api/blocks/:blockId deletes block and renormalizes orderIndex', async () => {
    const blockId = '55555555-5555-4555-8555-555555555555';
    const remainingBlock = {
      id: '66666666-6666-4666-8666-666666666666',
      orderIndex: 2,
      async save() {
        return this;
      },
    };

    Block.findByPk = async () => ({
      id: blockId,
      moduleId: '11111111-1111-4111-8111-111111111111',
      module: { course: { authorId: 'local-dev-user' } },
      async destroy() {},
    });
    Block.findAll = async () => [remainingBlock];

    const res = await request('DELETE', `/api/blocks/${blockId}`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
    });

    assert.equal(res.status, 200);
    assert.equal(remainingBlock.orderIndex, 0);
  });

  it('PATCH /api/modules/:moduleId/publish publishes module and blocks', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    const mockModule = {
      id: moduleId,
      isPublished: false,
      course: { authorId: 'local-dev-user' },
      async save() {
        return this;
      },
    };
    let blocksUpdated = false;
    let callCount = 0;

    Module.findByPk = async () => {
      callCount += 1;
      if (callCount === 1) return mockModule;
      return {
        id: moduleId,
        isPublished: true,
        blocks: [{ id: 'b1', isPublished: true, orderIndex: 0 }],
      };
    };
    Block.update = async (values) => {
      blocksUpdated = values.isPublished === true;
      return [1];
    };

    const res = await request('PATCH', `/api/modules/${moduleId}/publish`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
    });

    assert.equal(res.status, 200);
    assert.equal(mockModule.isPublished, true);
    assert.equal(blocksUpdated, true);
    assert.equal(res.data.blocks[0].isPublished, true);
  });

  it('POST /api/modules/:moduleId/blocks validates CARD schema and normalizes optional fields', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    Module.findByPk = async (id) => ({
      id,
      title: 'Module 1',
      course: { authorId: 'local-dev-user' },
    });
    Block.max = async () => 0;
    Block.create = async (payload) => ({
      id: '77777777-7777-4777-8777-777777777777',
      ...payload,
    });

    const invalidRes = await request('POST', `/api/modules/${moduleId}/blocks`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: {
        type: 'CARD',
        content: {
          title: '',
          resource: { kind: 'invalid', value: 'x' },
        },
      },
    });
    assert.equal(invalidRes.status, 400);

    const validRes = await request('POST', `/api/modules/${moduleId}/blocks`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: {
        type: 'CARD',
        content: {
          title: ' Cuantificador universal ',
          resource: {
            kind: 'latex',
            value: '\\forall x \\in \\mathbb{R}, x^2 \\ge 0',
          },
        },
      },
    });
    assert.equal(validRes.status, 201);
    assert.equal(validRes.data.content.title, 'Cuantificador universal');
    assert.equal(validRes.data.content.tag, '');
    assert.equal(validRes.data.content.description, '');
    assert.equal(validRes.data.content.resource.language, null);
  });

  it('GET /api/modules/:moduleId/course-cards returns ordered CARD blocks across the course', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    const courseId = '22222222-2222-4222-8222-222222222222';
    let capturedQuery;

    Module.findByPk = async (id) => ({ id, courseId });
    Block.findAll = async (options) => {
      capturedQuery = options;
      return [
        {
          id: 'c1',
          type: 'CARD',
          orderIndex: 0,
          content: { title: 'Card 1', resource: { kind: 'text', value: 'A' } },
        },
      ];
    };

    const res = await request(
      'GET',
      `/api/modules/${moduleId}/course-cards`,
      { headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` } }
    );

    assert.equal(res.status, 200);
    assert.equal(res.data.length, 1);
    assert.deepEqual(capturedQuery.where, { type: 'CARD' });
    assert.deepEqual(capturedQuery.include[0].where, { courseId });
    assert.deepEqual(capturedQuery.order, [
      [{ model: Module, as: 'module' }, 'orderIndex', 'ASC'],
      ['orderIndex', 'ASC'],
    ]);
  });

  it('POST /api/modules/:moduleId/blocks validates MULTIPLE_CHOICE schema', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    Module.findByPk = async (id) => ({
      id,
      title: 'Module 1',
      course: { authorId: 'local-dev-user' },
    });
    Block.max = async () => 0;
    Block.create = async (payload) => ({ id: 'mc-1', ...payload });

    const noCorrectRes = await request(
      'POST',
      `/api/modules/${moduleId}/blocks`,
      {
        headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
        body: {
          type: 'MULTIPLE_CHOICE',
          content: {
            question: 'Pregunta?',
            options: [
              { id: '1', text: 'A', isCorrect: false },
              { id: '2', text: 'B', isCorrect: false },
            ],
          },
        },
      }
    );
    assert.equal(noCorrectRes.status, 400);

    const validRes = await request('POST', `/api/modules/${moduleId}/blocks`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: {
        type: 'MULTIPLE_CHOICE',
        content: {
          question: '¿Cuantificadores?',
          options: [
            { id: 'opt-1', text: 'Universal', isCorrect: true },
            { id: 'opt-2', text: 'Condicional', isCorrect: false },
          ],
          explanation: 'Explicación',
        },
      },
    });
    assert.equal(validRes.status, 201);
    assert.equal(validRes.data.content.options.length, 2);
  });

  it('POST /api/modules/:moduleId/blocks validates TRUE_FALSE schema', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    Module.findByPk = async (id) => ({
      id,
      title: 'Module 1',
      course: { authorId: 'local-dev-user' },
    });
    Block.max = async () => 0;
    Block.create = async (payload) => ({ id: 'tf-1', ...payload });

    const badBoolRes = await request(
      'POST',
      `/api/modules/${moduleId}/blocks`,
      {
        headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
        body: {
          type: 'TRUE_FALSE',
          content: { question: '¿Es válido?', correctAnswer: 'true' },
        },
      }
    );
    assert.equal(badBoolRes.status, 400);

    const validRes = await request('POST', `/api/modules/${moduleId}/blocks`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: {
        type: 'TRUE_FALSE',
        content: { question: '¬¬A → A es válido', correctAnswer: true },
      },
    });
    assert.equal(validRes.status, 201);
    assert.equal(validRes.data.content.correctAnswer, true);
  });

  it('POST /api/modules/:moduleId/blocks validates MATCHING schema and defaults instruction', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    Module.findByPk = async (id) => ({
      id,
      title: 'Module 1',
      course: { authorId: 'local-dev-user' },
    });
    Block.max = async () => 0;
    Block.create = async (payload) => ({ id: 'match-1', ...payload });

    const onePairRes = await request(
      'POST',
      `/api/modules/${moduleId}/blocks`,
      {
        headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
        body: {
          type: 'MATCHING',
          content: {
            pairs: [
              { id: 'p1', left: { kind: 'latex', value: '\\forall' }, right: 'Para todo' },
            ],
          },
        },
      }
    );
    assert.equal(onePairRes.status, 400);

    const validRes = await request('POST', `/api/modules/${moduleId}/blocks`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: {
        type: 'MATCHING',
        content: {
          pairs: [
            { id: 'p1', left: { kind: 'latex', value: '\\forall' }, right: 'Para todo' },
            { id: 'p2', left: { kind: 'latex', value: '\\exists' }, right: 'Existe' },
          ],
        },
      },
    });
    assert.equal(validRes.status, 201);
    assert.equal(
      validRes.data.content.instruction,
      'Relaciona los pares correspondientes'
    );
  });

  it('POST /api/modules/:moduleId/blocks validates VIDEO YouTube URL and extracts videoId', async () => {
    const moduleId = '11111111-1111-4111-8111-111111111111';
    Module.findByPk = async (id) => ({
      id,
      title: 'Module 1',
      course: { authorId: 'local-dev-user' },
    });
    Block.max = async () => 0;
    Block.create = async (payload) => ({ id: 'vid-1', ...payload });

    const badUrlRes = await request(
      'POST',
      `/api/modules/${moduleId}/blocks`,
      {
        headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
        body: {
          type: 'VIDEO',
          content: { url: 'https://vimeo.com/123456' },
        },
      }
    );
    assert.equal(badUrlRes.status, 400);

    const validRes = await request('POST', `/api/modules/${moduleId}/blocks`, {
      headers: { Authorization: `Bearer ${LOCAL_TEST_TOKEN}` },
      body: {
        type: 'VIDEO',
        content: {
          title: 'Intro',
          url: 'https://youtu.be/dQw4w9WgXcQ',
          caption: 'Demo',
        },
      },
    });
    assert.equal(validRes.status, 201);
    assert.equal(validRes.data.content.videoId, 'dQw4w9WgXcQ');
  });
});
