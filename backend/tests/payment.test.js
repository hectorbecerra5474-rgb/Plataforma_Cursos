const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const jwt = require('jsonwebtoken');

const { app } = require('../server');
const {
  sequelize,
  User,
  Course,
  Module,
  CoursePurchase,
} = require('../src/models');
const {
  setStripeClientForTesting,
} = require('../src/controllers/paymentController');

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

describe('Stripe Payments, Course Delete & Access Control API', () => {
  const original = {};
  const studentId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  const authorId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
  const courseId = '11111111-1111-4111-8111-111111111111';
  const moduleId = '22222222-2222-4222-8222-222222222222';
  let studentToken;
  let authorToken;

  before(async () => {
    original.transaction = sequelize.transaction;
    original.courseFindByPk = Course.findByPk;
    original.moduleFindByPk = Module.findByPk;
    original.purchaseFindOne = CoursePurchase.findOne;
    original.purchaseCreate = CoursePurchase.create;
    original.purchaseFindAll = CoursePurchase.findAll;

    studentToken = jwt.sign(
      { id: studentId, username: 'student1', role: 'student' },
      process.env.JWT_SECRET || 'dev-lms-secret-key',
      { algorithm: 'HS256' }
    );
    authorToken = jwt.sign(
      { id: authorId, username: 'author1', role: 'instructor' },
      process.env.JWT_SECRET || 'dev-lms-secret-key',
      { algorithm: 'HS256' }
    );

    server = http.createServer(app);
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    const { port } = server.address();
    baseUrl = `http://127.0.0.1:${port}`;
  });

  after(async () => {
    setStripeClientForTesting(null);
    sequelize.transaction = original.transaction;
    Course.findByPk = original.courseFindByPk;
    Module.findByPk = original.moduleFindByPk;
    CoursePurchase.findOne = original.purchaseFindOne;
    CoursePurchase.create = original.purchaseCreate;
    CoursePurchase.findAll = original.purchaseFindAll;
    await new Promise((resolve) => server.close(resolve));
  });

  beforeEach(() => {
    sequelize.transaction = async () => ({
      commit: async () => {},
      rollback: async () => {},
    });
  });

  it('defines CoursePurchase model and associations', () => {
    assert.ok(CoursePurchase.rawAttributes.userId);
    assert.ok(CoursePurchase.rawAttributes.courseId);
    assert.ok(CoursePurchase.rawAttributes.stripePaymentIntentId);
    assert.ok(CoursePurchase.rawAttributes.amount);
    assert.ok(CoursePurchase.rawAttributes.currency);
    assert.ok(CoursePurchase.rawAttributes.status);
    assert.ok(User.associations.purchases);
    assert.ok(Course.associations.purchases);
  });

  it('POST /api/payments/create-intent creates MXN PaymentIntent for paid course', async () => {
    let createdParams;
    setStripeClientForTesting({
      paymentIntents: {
        create: async (params) => {
          createdParams = params;
          return {
            id: 'pi_test_123',
            client_secret: 'pi_test_123_secret_abc',
            amount: params.amount,
            currency: params.currency,
          };
        },
      },
    });

    Course.findByPk = async (id) => ({
      id,
      price: '199.50',
      authorId,
    });
    CoursePurchase.findOne = async () => null;

    const res = await request('POST', '/api/payments/create-intent', {
      headers: { Authorization: `Bearer ${studentToken}` },
      body: { courseId },
    });

    assert.equal(res.status, 200);
    assert.equal(res.data.paymentIntentId, 'pi_test_123');
    assert.equal(res.data.clientSecret, 'pi_test_123_secret_abc');
    assert.equal(createdParams.amount, 19950);
    assert.equal(createdParams.currency, 'mxn');
    assert.deepEqual(createdParams.metadata, { userId: studentId, courseId });
  });

  it('POST /api/payments/confirm verifies Stripe intent and saves CoursePurchase', async () => {
    setStripeClientForTesting({
      paymentIntents: {
        retrieve: async (id) => ({
          id,
          status: 'succeeded',
          amount: 19950,
          currency: 'mxn',
          metadata: { userId: studentId, courseId },
        }),
      },
    });

    CoursePurchase.findOne = async () => null;
    let savedPurchase;
    CoursePurchase.create = async (payload) => {
      savedPurchase = { id: 'pur-1', ...payload };
      return savedPurchase;
    };

    const res = await request('POST', '/api/payments/confirm', {
      headers: { Authorization: `Bearer ${studentToken}` },
      body: { paymentIntentId: 'pi_test_123', courseId },
    });

    assert.equal(res.status, 200);
    assert.equal(savedPurchase.status, 'succeeded');
    assert.equal(savedPurchase.amount, 199.5);
    assert.equal(savedPurchase.stripePaymentIntentId, 'pi_test_123');
  });

  it('DELETE /api/courses/:courseId enforces authorId/admin ownership', async () => {
    let destroyed = false;
    Course.findByPk = async (id) => ({
      id,
      authorId,
      async destroy() {
        destroyed = true;
      },
    });

    const forbiddenRes = await request('DELETE', `/api/courses/${courseId}`, {
      headers: { Authorization: `Bearer ${studentToken}` },
    });
    assert.equal(forbiddenRes.status, 403);
    assert.equal(destroyed, false);

    const okRes = await request('DELETE', `/api/courses/${courseId}`, {
      headers: { Authorization: `Bearer ${authorToken}` },
    });
    assert.equal(okRes.status, 200);
    assert.equal(destroyed, true);
  });

  it('GET /api/modules/:moduleId blocks unpaid paid courses with 403 and allows purchased', async () => {
    Module.findByPk = async (id) => ({
      id,
      courseId,
      title: 'Módulo 1',
      blocks: [],
    });
    Course.findByPk = async (id) => ({
      id,
      price: '250.00',
      authorId,
    });
    CoursePurchase.findOne = async () => null;

    const blockedRes = await request('GET', `/api/modules/${moduleId}`, {
      headers: { Authorization: `Bearer ${studentToken}` },
    });
    assert.equal(blockedRes.status, 403);

    CoursePurchase.findOne = async () => ({ id: 'pur-1', status: 'succeeded' });
    const okRes = await request('GET', `/api/modules/${moduleId}`, {
      headers: { Authorization: `Bearer ${studentToken}` },
    });
    assert.equal(okRes.status, 200);
  });
});
