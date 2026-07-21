const assert = require('node:assert/strict');
const test = require('node:test');

const { requireRole } = require('../src/middleware/auth');

const runGuard = (roles) => {
  let result;
  requireRole('membre_direction')(
    { security: { roleCodes: new Set(roles) } },
    {},
    (error) => {
      result = error;
    }
  );
  return result;
};

test('allows a direction member through a direction-only guard', () => {
  assert.equal(runGuard(['membre_direction']), undefined);
});

test('does not grant direction-only access to advisory or system roles', () => {
  for (const role of [
    'agent_administration',
    'agent_marketing',
    'admin_systeme'
  ]) {
    const error = runGuard([role]);
    assert.equal(error?.status, 403, role);
  }
});