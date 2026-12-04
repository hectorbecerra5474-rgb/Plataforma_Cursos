const express = require('express');
const { verifyCertificateByHash } = require('../controllers/certificateController');

const router = express.Router();

router.get('/verify/:hash', verifyCertificateByHash);

module.exports = router;
