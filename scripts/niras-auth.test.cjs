const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const read = (file) => fs.readFileSync(path.join(__dirname, '..', file), 'utf8');

test('NIRAS auth remains isolated and all auth requests are bounded', () => {
  const service = read('lib/services/niras_service.dart');
  assert.match(service, /bvwudwvikijmzbutpdtw\.supabase\.co/);
  assert.match(service, /Duration\(seconds: 20\)/);
  assert.match(service, /niras_recovery=1/);
  assert.match(service, /initializePasswordRecovery/);
  assert.match(service, /completePasswordRecovery/);
  assert.match(service, /auth\/v1\/user/);
  assert.doesNotMatch(service, /niron.*supabase/i);
});

test('NIRAS sign-up validates fields and confirms the password', () => {
  const screen = read('lib/features/niras/niras_screen.dart');
  const gate = read('lib/core/module_login_gate.dart');
  assert.match(screen, /NirasAuthValidation\.email/);
  assert.match(screen, /NirasAuthValidation\.fullName/);
  assert.match(screen, /requirePasswordConfirmation: true/);
  assert.match(gate, /Passwords do not match/);
  assert.match(gate, /Confirm password/);
});

test('recovery routes to NIRAS and removes tokens from browser URL', () => {
  const main = read('lib/main.dart');
  const web = read('lib/core/recovery_url_web.dart');
  const screen = read('lib/features/niras/niras_screen.dart');
  assert.match(main, /initializePasswordRecovery\(Uri\.base\)/);
  assert.match(main, /state\.setSection\(Section\.niras\)/);
  assert.match(web, /replaceState/);
  assert.match(screen, /NirasPasswordRecoveryGate/);
});
