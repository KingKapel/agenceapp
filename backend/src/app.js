const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const rateLimit = require('express-rate-limit');
const path = require('path');
const { env } = require('./config/env');
const { authenticate } = require('./middleware/auth');
const { errorHandler, notFound } = require('./middleware/error-handler');

const authRoutes = require('./modules/auth.routes');
const agencyRoutes = require('./modules/agencies.routes');
const criteriaRoutes = require('./modules/criteria.routes');
const dashboardRoutes = require('./modules/dashboard.routes');
const evaluationRoutes = require('./modules/evaluations.routes');
const resolutionRoutes = require('./modules/resolutions.routes');
const userRoutes = require('./modules/users.routes');
const workRoutes = require('./modules/works.routes');

const app = express();

app.use(helmet());
app.use(cors());
app.use(express.json({ limit: '2mb' }));
app.use(express.urlencoded({ extended: true }));
app.use(morgan(env.nodeEnv === 'production' ? 'combined' : 'dev'));
app.use(rateLimit({ windowMs: 60 * 1000, limit: 300 }));
app.use('/uploads', express.static(path.resolve(env.uploadDir)));

app.get('/api/health', (req, res) => {
  res.json({ status: 'ok', service: 'qualite-agence-api' });
});

app.use('/api/auth', authRoutes);
app.use('/api/dashboard', authenticate, dashboardRoutes);
app.use('/api/agences', authenticate, agencyRoutes);
app.use('/api/criteres', authenticate, criteriaRoutes);
app.use('/api/evaluations', authenticate, evaluationRoutes);
app.use('/api/resolutions', authenticate, resolutionRoutes);
app.use('/api/utilisateurs', authenticate, userRoutes);
app.use('/api/travaux', authenticate, workRoutes);

app.use(notFound);
app.use(errorHandler);

module.exports = { app };