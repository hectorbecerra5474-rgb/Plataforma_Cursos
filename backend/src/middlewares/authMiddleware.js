const jwt = require('jsonwebtoken');

const JWT_SECRET = process.env.JWT_SECRET || 'dev-lms-secret-key';

// Hardcoded token for quick local testing (disabled automatically in production)
const LOCAL_TEST_TOKEN = 'lms-local-dev-token';

/**
 * Verifies a Bearer JWT token from the Authorization header.
 * Allows a hardcoded test token only outside production for local testing.
 */
function authenticateJWT(req, res, next) {
  const authHeader = req.headers.authorization;

  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return res.status(401).json({
      error: 'Unauthorized: Missing or malformed Authorization header',
    });
  }

  const token = authHeader.slice('Bearer '.length).trim();
  if (!token) {
    return res.status(401).json({ error: 'Unauthorized: Token is required' });
  }

  if (process.env.NODE_ENV !== 'production' && token === LOCAL_TEST_TOKEN) {
    req.user = { id: 'local-dev-user', role: 'instructor' };
    return next();
  }

  try {
    const decoded = jwt.verify(token, JWT_SECRET, { algorithms: ['HS256'] });
    req.user = decoded;
    return next();
  } catch (err) {
    return res.status(401).json({
      error: 'Unauthorized: Invalid or expired token',
    });
  }
}

module.exports = {
  authenticateJWT,
  LOCAL_TEST_TOKEN,
};
