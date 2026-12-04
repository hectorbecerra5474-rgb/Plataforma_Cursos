const crypto = require('node:crypto');
const {
  User,
  Course,
  Module,
  UserModuleProgress,
  Certificate,
} = require('../models');
const { isValidUuid } = require('../utils/validators');

const JWT_SECRET = process.env.JWT_SECRET || 'dev-lms-secret-key';

function formatCertificate(cert, studentName, courseTitle) {
  return {
    id: cert.id,
    certificateHash: cert.certificateHash,
    issuedAt: cert.issuedAt,
    studentName,
    courseTitle,
    networkStatus: 'Simulated Ethereum SHA-256 Registry',
  };
}

/**
 * POST /api/courses/:courseId/certificate
 * Verifies 100% completion of published modules and issues or returns an existing SHA-256 certificate.
 */
async function issueOrGetCertificate(req, res, next) {
  try {
    const { courseId } = req.params;
    const userId = req.user?.id;

    if (!isValidUuid(courseId)) {
      return res.status(400).json({ error: 'Invalid courseId UUID format' });
    }

    if (!isValidUuid(userId)) {
      return res.status(400).json({
        error: 'Se requiere un usuario registrado válido para emitir certificados',
      });
    }

    const course = await Course.findByPk(courseId);
    if (!course) {
      return res.status(404).json({ error: 'Curso no encontrado' });
    }

    const publishedModules = await Module.findAll({
      where: { courseId, isPublished: true },
      attributes: ['id'],
    });

    if (publishedModules.length === 0) {
      return res.status(400).json({
        error: 'El curso aún no tiene módulos publicados',
      });
    }

    const moduleIds = publishedModules.map((m) => m.id);
    const completedRows = await UserModuleProgress.findAll({
      where: {
        userId,
        moduleId: moduleIds,
        isCompleted: true,
      },
      attributes: ['moduleId'],
    });

    const completedSet = new Set(completedRows.map((r) => r.moduleId));
    if (completedSet.size < moduleIds.length) {
      return res.status(403).json({
        error:
          'Debes completar el 100% de los módulos y exámenes del curso para emitir tu certificado',
      });
    }

    const user = await User.findByPk(userId, {
      attributes: ['id', 'username'],
    });
    if (!user) {
      return res.status(404).json({ error: 'Usuario no encontrado' });
    }

    const existing = await Certificate.findOne({
      where: { userId, courseId },
    });
    if (existing) {
      return res.status(200).json({
        certificate: formatCertificate(existing, user.username, course.title),
      });
    }

    const issuedAt = new Date();
    const certificateHash =
      '0x' +
      crypto
        .createHash('sha256')
        .update(`${user.id}:${course.id}:${issuedAt.toISOString()}:${JWT_SECRET}`)
        .digest('hex');

    const created = await Certificate.create({
      userId,
      courseId,
      certificateHash,
      issuedAt,
    });

    return res.status(201).json({
      certificate: formatCertificate(created, user.username, course.title),
    });
  } catch (err) {
    return next(err);
  }
}

/**
 * GET /api/certificates/verify/:hash
 * Public endpoint to verify authenticity of a SHA-256 certificate hash in Neon.
 */
async function verifyCertificateByHash(req, res, next) {
  try {
    const rawHash = req.params.hash;
    const normalizedHash =
      typeof rawHash === 'string' ? rawHash.trim().toLowerCase() : '';

    if (!normalizedHash) {
      return res.status(404).json({
        verified: false,
        message: 'Certificado no encontrado o código inválido',
      });
    }

    const cert = await Certificate.findOne({
      where: { certificateHash: normalizedHash },
      include: [
        { model: User, as: 'user', attributes: ['username'] },
        { model: Course, as: 'course', attributes: ['title'] },
      ],
    });

    if (!cert) {
      return res.status(404).json({
        verified: false,
        message: 'Certificado no encontrado o código inválido',
      });
    }

    const studentName = cert.user?.username ?? cert.User?.username ?? '';
    const courseTitle = cert.course?.title ?? cert.Course?.title ?? '';

    return res.status(200).json({
      verified: true,
      certificateHash: cert.certificateHash,
      studentName,
      courseTitle,
      issuedAt: cert.issuedAt,
      registry: 'Neon Ledger (Ethereum-ready SHA-256)',
    });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  issueOrGetCertificate,
  verifyCertificateByHash,
};
