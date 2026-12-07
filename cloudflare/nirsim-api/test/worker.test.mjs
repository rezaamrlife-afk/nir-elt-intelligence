import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

const source = await readFile(new URL('../src/index.js', import.meta.url), 'utf8');
const { default: worker } = await import(
  `data:text/javascript;base64,${Buffer.from(source).toString('base64')}`
);

const origin = 'https://nir-elt-intelligence.vercel.app';

function makeRequest(payload) {
  return new Request('https://nir-sim-api.reza-amrlife.workers.dev/api/nirsim', {
    method: 'POST',
    headers: { Origin: origin, 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });
}

test('NIR CEFR task accepts C2 comparison and builds an evidence-led analysis prompt', async () => {
  const originalFetch = globalThis.fetch;
  let upstream;
  globalThis.fetch = async (_url, init) => {
    upstream = JSON.parse(init.body);
    return new Response(JSON.stringify({
      model: 'mock-cefr-model',
      choices: [{ message: { content: 'Estimated level: A2. Confidence: Moderate.' } }],
    }), { status: 200, headers: { 'Content-Type': 'application/json' } });
  };

  try {
    const response = await worker.fetch(makeRequest({
      task: 'cefr_analysis',
      inputType: 'Text',
      targetLevel: 'C2',
      messages: [{ role: 'user', content: 'My brother work in a hospital and he like his job.' }],
    }), { GROQ_API_KEY: 'test-secret' });

    assert.equal(response.status, 200);
    const body = await response.json();
    assert.match(body.reply, /Estimated level: A2/);
    assert.equal(body.model, 'mock-cefr-model');
    assert.match(upstream.messages[0].content, /NIR CEFR Checker/);
    assert.match(upstream.messages[0].content, /A1–C2/);
    assert.match(upstream.messages[0].content, /C2/);
    assert.match(upstream.messages[0].content, /Do not assign numeric scores/);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('existing NIR SIM scenario task remains on its original validation and prompt path', async () => {
  const originalFetch = globalThis.fetch;
  let upstream;
  globalThis.fetch = async (_url, init) => {
    upstream = JSON.parse(init.body);
    return new Response(JSON.stringify({
      choices: [{ message: { content: 'The learner asks for an example.' } }],
    }), { status: 200, headers: { 'Content-Type': 'application/json' } });
  };

  try {
    const response = await worker.fetch(makeRequest({
      level: 'B1',
      profile: 'Curious Adult',
      messages: [{ role: 'user', content: 'Start the classroom scenario.' }],
    }), { GROQ_API_KEY: 'test-secret' });

    assert.equal(response.status, 200);
    assert.match(upstream.messages[0].content, /You are NIR SIM/);
    assert.match(upstream.messages[0].content, /SELECTED LEARNER CEFR: B1/);
    assert.doesNotMatch(upstream.messages[0].content, /NIR CEFR Checker/);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('NIR SIM still rejects C2 as a simulation learner level', async () => {
  const response = await worker.fetch(makeRequest({
    level: 'C2',
    profile: 'Curious Adult',
    messages: [{ role: 'user', content: 'Start.' }],
  }), { GROQ_API_KEY: 'test-secret' });

  assert.equal(response.status, 400);
  assert.match((await response.json()).error, /Invalid NIR SIM request/);
});

test('NIR CEFR rejects unsupported input types and invalid target levels', async () => {
  const invalidInput = await worker.fetch(makeRequest({
    task: 'cefr_analysis',
    inputType: 'Audio',
    messages: [{ role: 'user', content: 'Sample text.' }],
  }), { GROQ_API_KEY: 'test-secret' });
  assert.equal(invalidInput.status, 400);

  const invalidLevel = await worker.fetch(makeRequest({
    task: 'cefr_analysis',
    inputType: 'Text',
    targetLevel: 'D1',
    messages: [{ role: 'user', content: 'Sample text.' }],
  }), { GROQ_API_KEY: 'test-secret' });
  assert.equal(invalidLevel.status, 400);
});


test('General AI uses its server-owned prompt, configured model and 3000-token response budget', async () => {
  const originalFetch = globalThis.fetch;
  let upstream;
  globalThis.fetch = async (_url, init) => {
    upstream = JSON.parse(init.body);
    return new Response(JSON.stringify({
      model: 'openai/gpt-oss-120b',
      choices: [{ message: { content: 'A clear, reasoned General AI answer.' } }],
    }), { status: 200, headers: { 'Content-Type': 'application/json' } });
  };
  try {
    const limiter = { limit: async ({ key }) => ({ success: key === '203.0.113.7' }) };
    const request = new Request('https://nir-sim-api.reza-amrlife.workers.dev/api/nirsim', {
      method: 'POST',
      headers: { Origin: origin, 'Content-Type': 'application/json', 'CF-Connecting-IP': '203.0.113.7' },
      body: JSON.stringify({
        task: 'general_chat',
        role: 'teacher',
        depth: 'detailed',
        language: 'en',
        messages: [{ role: 'user', content: 'Explain formative assessment with examples.' }],
      }),
    });
    const response = await worker.fetch(request, {
      GROQ_API_KEY: 'test-secret',
      GENERAL_AI_LIMITER: limiter,
    });
    assert.equal(response.status, 200);
    assert.match((await response.json()).reply, /clear, reasoned/);
    assert.match(upstream.messages[0].content, /General AI inside NIR Intelligence/);
    assert.match(upstream.messages[0].content, /preferred language=en/);
    assert.equal(upstream.model, 'openai/gpt-oss-120b');
    assert.equal(upstream.max_completion_tokens, 3000);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('General AI rate limiter rejects requests over the configured allowance', async () => {
  const request = new Request('https://nir-sim-api.reza-amrlife.workers.dev/api/nirsim', {
    method: 'POST',
    headers: { Origin: origin, 'Content-Type': 'application/json', 'CF-Connecting-IP': '203.0.113.8' },
    body: JSON.stringify({
      task: 'general_chat',
      messages: [{ role: 'user', content: 'One more request.' }],
    }),
  });
  const response = await worker.fetch(request, {
    GROQ_API_KEY: 'test-secret',
    GENERAL_AI_LIMITER: { limit: async () => ({ success: false }) },
  });
  assert.equal(response.status, 429);
  assert.match((await response.json()).error, /20 requests per minute/);
});

test('NIR SIM and CEFR retain their independent task paths when General AI is added', async () => {
  const response = await worker.fetch(makeRequest({
    task: 'general_chat',
    level: 'B1',
    messages: [{ role: 'user', content: 'Hello.' }],
  }), { GROQ_API_KEY: 'test-secret' });
  assert.equal(response.status, 400);
});
