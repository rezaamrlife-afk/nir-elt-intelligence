const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

test('native NIRAS Groq bridge forwards only to the unchanged standalone API', () => {
  const source = fs.readFileSync(path.join(__dirname, '..', 'api', 'niras-groq.js'), 'utf8');
  assert.match(source, /https:\/\/niras-nir-academy-ai\.vercel\.app\/api\/groq/);
  assert.match(source, /req\.method !== 'POST'/);
  assert.match(source, /JSON\.stringify\(req\.body/);
  assert.match(source, /Cache-Control/);
  assert.doesNotMatch(source, /GROQ_API_KEY|api\.groq\.js|index\.html/);
});

test('NIRAS native module contains no embedded web renderer', () => {
  const tree = fs.readFileSync(path.join(__dirname, '..', 'lib', 'features', 'niras', 'niras_screen.dart'), 'utf8');
  assert.doesNotMatch(tree, /WebView|IFrame|HtmlElementView|NirasEmbeddedWorkspace/);
});
