require('dotenv').config();
const express = require('express');
const { sequelize } = require('./src/models');
const moduleRoutes = require('./src/routes/moduleRoutes');
const blockRoutes = require('./src/routes/blockRoutes');

const app = express();
const PORT = Number(process.env.PORT) || 3000;

app.use(express.json());

// Healthcheck endpoint (useful for Render deployment)
app.get('/health', (_req, res) => {
  res.status(200).json({ status: 'ok' });
});

// Protected LMS API routes
app.use('/api/modules', moduleRoutes);
app.use('/api/blocks', blockRoutes);

// 404 handler
app.use((_req, res) => {
  res.status(404).json({ error: 'Route not found' });
});

// Global error handler
app.use((err, _req, res, _next) => {
  console.error('Unhandled error:', err);
  res.status(err.status || 500).json({
    error: err.message || 'Internal server error',
  });
});

async function startServer() {
  try {
    await sequelize.authenticate();
    console.log('Database connection established successfully.');

    if (process.env.DB_SYNC !== 'false') {
      await sequelize.sync();
      console.log('Sequelize models synchronized.');
    }

    app.listen(PORT, () => {
      console.log(`LMS backend listening on port ${PORT}`);
    });
  } catch (err) {
    console.error('Failed to start server:', err);
    process.exit(1);
  }
}

if (require.main === module) {
  startServer();
}

module.exports = { app, startServer };
