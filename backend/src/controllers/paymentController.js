const Stripe = require('stripe');
const { Course, CoursePurchase } = require('../models');
const { isValidUuid } = require('../utils/validators');

let stripeOverride = null;

function getStripeClient() {
  if (stripeOverride) return stripeOverride;
  const secretKey = process.env.STRIPE_SECRET_KEY;
  if (!secretKey || secretKey.trim().length === 0) {
    return null;
  }
  return new Stripe(secretKey.trim());
}

/**
 * Allows injecting a mock Stripe instance in unit tests.
 */
function setStripeClientForTesting(client) {
  stripeOverride = client;
}

/**
 * POST /api/payments/create-intent
 * Creates a Stripe PaymentIntent in MXN for a paid course.
 */
async function createPaymentIntent(req, res, next) {
  try {
    const userId = req.user?.id;
    const { courseId } = req.body || {};

    if (!isValidUuid(userId)) {
      return res.status(400).json({
        error: 'Se requiere una cuenta registrada válida para realizar compras',
      });
    }

    if (!isValidUuid(courseId)) {
      return res.status(400).json({ error: 'Invalid courseId UUID format' });
    }

    const stripe = getStripeClient();
    if (!stripe) {
      return res.status(500).json({
        error: 'Stripe no está configurado en el servidor (falta STRIPE_SECRET_KEY)',
      });
    }

    const course = await Course.findByPk(courseId);
    if (!course) {
      return res.status(404).json({ error: 'Curso no encontrado' });
    }

    const price = Number(course.price) || 0;
    if (price <= 0) {
      return res.status(400).json({
        error: 'Este curso es gratuito y no requiere pago',
      });
    }

    if (course.authorId && course.authorId === userId) {
      return res.status(400).json({
        error: 'No puedes comprar un curso del que eres autor',
      });
    }

    const existingPurchase = await CoursePurchase.findOne({
      where: {
        userId,
        courseId,
        status: 'succeeded',
      },
    });
    if (existingPurchase) {
      return res.status(409).json({
        error: 'Ya has adquirido este curso anteriormente',
      });
    }

    const amountInCents = Math.round(price * 100);
    const currency = 'mxn';

    const paymentIntent = await stripe.paymentIntents.create({
      amount: amountInCents,
      currency,
      automatic_payment_methods: { enabled: true },
      metadata: {
        userId,
        courseId,
      },
    });

    return res.status(200).json({
      clientSecret: paymentIntent.client_secret,
      paymentIntentId: paymentIntent.id,
      amount: paymentIntent.amount,
      currency: paymentIntent.currency,
    });
  } catch (err) {
    return next(err);
  }
}

/**
 * POST /api/payments/confirm
 * Verifies payment status directly with Stripe and persists the purchase in course_purchases.
 */
async function confirmPayment(req, res, next) {
  try {
    const userId = req.user?.id;
    const { paymentIntentId, courseId } = req.body || {};

    if (!isValidUuid(userId)) {
      return res.status(400).json({
        error: 'Se requiere una cuenta registrada válida para confirmar compras',
      });
    }

    if (!isValidUuid(courseId)) {
      return res.status(400).json({ error: 'Invalid courseId UUID format' });
    }

    if (
      typeof paymentIntentId !== 'string' ||
      paymentIntentId.trim().length === 0
    ) {
      return res.status(400).json({ error: 'paymentIntentId es obligatorio' });
    }

    const stripe = getStripeClient();
    if (!stripe) {
      return res.status(500).json({
        error: 'Stripe no está configurado en el servidor (falta STRIPE_SECRET_KEY)',
      });
    }

    const paymentIntent = await stripe.paymentIntents.retrieve(
      paymentIntentId.trim()
    );

    if (!paymentIntent || paymentIntent.status !== 'succeeded') {
      return res.status(402).json({
        error: 'El pago aún no ha sido completado exitosamente en Stripe',
      });
    }

    if (
      paymentIntent.metadata?.userId !== userId ||
      paymentIntent.metadata?.courseId !== courseId
    ) {
      return res.status(403).json({
        error: 'Los metadatos del pago no corresponden al usuario o curso',
      });
    }

    const existing = await CoursePurchase.findOne({
      where: { userId, courseId },
    });

    if (existing) {
      existing.stripePaymentIntentId = paymentIntent.id;
      existing.amount = Number((paymentIntent.amount / 100).toFixed(2));
      existing.currency = paymentIntent.currency || 'mxn';
      existing.status = 'succeeded';
      await existing.save();

      return res.status(200).json({
        message: 'Compra confirmada exitosamente',
        purchase: existing,
      });
    }

    const purchase = await CoursePurchase.create({
      userId,
      courseId,
      stripePaymentIntentId: paymentIntent.id,
      amount: Number((paymentIntent.amount / 100).toFixed(2)),
      currency: paymentIntent.currency || 'mxn',
      status: 'succeeded',
    });

    return res.status(200).json({
      message: 'Compra confirmada exitosamente',
      purchase,
    });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  createPaymentIntent,
  confirmPayment,
  setStripeClientForTesting,
};
