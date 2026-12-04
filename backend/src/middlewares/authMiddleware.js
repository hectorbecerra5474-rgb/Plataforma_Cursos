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

const EDITOR_ROLES = ['instructor', 'admin'];

/**
 * Allows write operations for any authenticated user when ALLOW_DEMO_EDITOR !== 'false'.
 * Otherwise restricts writes to instructor or admin roles.
 */
function requireEditorAccess(req, res, next) {
  if (process.env.ALLOW_DEMO_EDITOR !== 'false') {
    return next();
  }

  if (EDITOR_ROLES.includes(req.user?.role)) {
    return next();
  }

  return res.status(403).json({
    error: 'Forbidden: Instructor or admin role required',
  });
}

module.exports = {
  authenticateJWT,
  requireEditorAccess,
  LOCAL_TEST_TOKEN,
};
