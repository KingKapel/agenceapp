const { HttpError } = require('../utils/http-error');

const validate = (schema, target = 'body') => (req, res, next) => {
  const result = schema.safeParse(req[target]);

  if (!result.success) {
    return next(new HttpError(422, 'Donnees invalides', result.error.flatten()));
  }

  req[target] = result.data;
  return next();
};

module.exports = { validate };