const express = require('express');
const { authenticateJWT } = require('../middlewares/authMiddleware');
const {
  createPaymentIntent,
  confirmPayment,
} = require('../controllers/paymentController');

const router = express.Router();

router.use(authenticateJWT);

router.post('/create-intent', createPaymentIntent);
router.post('/confirm', confirmPayment);

module.exports = router;
