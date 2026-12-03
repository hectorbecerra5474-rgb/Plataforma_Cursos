const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { User } = require('../models');

const JWT_SECRET = process.env.JWT_SECRET || 'dev-lms-secret-key';
const SALT_ROUNDS = 10;

function signAuthToken(user) {
  return jwt.sign(
    {
      id: user.id,
      username: user.username,
      role: user.role,
    },
    JWT_SECRET,
    {
      algorithm: 'HS256',
      expiresIn: '7d',
    }
  );
}

function normalizeUsername(raw) {
  return typeof raw === 'string' ? raw.trim().toLowerCase() : '';
}

function formatUserResponse(user) {
  return {
    id: user.id,
    username: user.username,
    role: user.role,
  };
}

/**
 * POST /api/auth/register
 */
async function register(req, res, next) {
  try {
    const username = normalizeUsername(req.body?.username);
    const password = req.body?.password;

    if (username.length < 3 || /\s/.test(username)) {
      return res.status(400).json({
        error:
          'El nombre de usuario debe tener al menos 3 caracteres y no contener espacios',
      });
    }

    if (typeof password !== 'string' || password.length < 6) {
      return res.status(400).json({
        error: 'La contraseña debe tener al menos 6 caracteres',
      });
    }

    const existingUser = await User.findOne({ where: { username } });
    if (existingUser) {
      return res.status(409).json({
        error: 'El nombre de usuario ya está en uso',
      });
    }

    const passwordHash = await bcrypt.hash(password, SALT_ROUNDS);

    const user = await User.create({
      username,
      passwordHash,
      authProvider: 'local',
      role: 'student',
    });

    const token = signAuthToken(user);

    return res.status(201).json({
      user: formatUserResponse(user),
      token,
    });
  } catch (err) {
    return next(err);
  }
}

/**
 * POST /api/auth/login
 */
async function login(req, res, next) {
  try {
    const username = normalizeUsername(req.body?.username);
    const password = req.body?.password;

    if (!username || typeof password !== 'string' || !password) {
      return res.status(401).json({ error: 'Credenciales inválidas' });
    }

    const user = await User.findOne({ where: { username } });
    if (!user || !user.passwordHash) {
      return res.status(401).json({ error: 'Credenciales inválidas' });
    }

    const isMatch = await bcrypt.compare(password, user.passwordHash);
    if (!isMatch) {
      return res.status(401).json({ error: 'Credenciales inválidas' });
    }

    const token = signAuthToken(user);

    return res.status(200).json({
      user: formatUserResponse(user),
      token,
    });
  } catch (err) {
    return next(err);
  }
}

/**
 * GET /api/auth/me
 */
async function me(req, res, next) {
  try {
    const userId = req.user?.id;
    if (!userId) {
      return res.status(401).json({ error: 'Token inválido' });
    }

    const user = await User.findByPk(userId, {
      attributes: ['id', 'username', 'role', 'email', 'authProvider'],
    });

    if (!user) {
      return res.status(404).json({ error: 'Usuario no encontrado' });
    }

    return res.status(200).json({ user });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  register,
  login,
  me,
};
