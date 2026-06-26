const { HttpError } = require('../utils/http-error');

const notFound = (req, res, next) => {
  next(new HttpError(404, `Route introuvable: ${req.method} ${req.originalUrl}`));
};

const errorHandler = (error, req, res, next) => {
  const status = error.status || 500;
  const response = {
    message: status === 500 ? 'Erreur interne du serveur' : error.message
  };

  if (error.details) response.details = error.details;
  if (process.env.NODE_ENV !== 'production' && status === 500) {
    response.debug = error.message;
  }

  res.status(status).json(response);
};

module.exports = { errorHandler, notFound };