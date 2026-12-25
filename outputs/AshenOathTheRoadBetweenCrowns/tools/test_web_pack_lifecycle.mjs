// Run with node tools/test_web_pack_lifecycle.mjs.
import assert from 'node:assert/strict';
import { createHash, webcrypto } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { setTimeout as delay } from 'node:timers/promises';
import vm from 'node:vm';

const shell = readFileSync(new URL('../web_boot_shell.html', import.meta.url), 'utf8');
const packStart = shell.indexOf('      async function sha256Hex(');
const priorityStart = shell.indexOf('      let engineOwnsQueue = false;');
const packOperations = shell.slice(packStart, priorityStart);
const priorities = shell.slice(priorityStart,
  shell.indexOf('      const fresh = freshBrowser();', priorityStart));
assert(packOperations && priorities);

const origin = 'https://ashenoath.invalid';
const payload = Buffer.alloc(700 * 1024, 27);
const sha256 = value => createHash('sha256').update(value).digest('hex');
const digest = sha256(payload);
const manifest = { release_id: 'test', packs: {} };
for (const id of ['discard', 'promote', 'foreground']) {
  manifest.packs[id] = { url: `packs/${id}.pck?sha256=${digest}`, bytes: payload.length, sha256: digest, version: 'v' };
}
const artifacts = Object.values(manifest.packs).map(pack => ({
  path: pack.url.split('?')[0], bytes: pack.bytes, sha256: pack.sha256,
}));
const serializedManifest = JSON.stringify(manifest);
const release = { build_id: 'test', artifacts, runtime_pack_manifest: { sha256: sha256(serializedManifest) } };
const writes = [];
const mounts = [];
const window = {
  __ashenOathPreloadedPacks: {},
  location: { href: origin + '/', origin },
  crypto: webcrypto,
  setTimeout: (callback, ms) => setTimeout(callback, ms === 15000 ? 500 : ms),
  clearTimeout, setInterval, clearInterval, dispatchEvent() {},
};
const cache = {
  match: async () => undefined,
  keys: async () => [],
  put: (url, response) => new Promise((resolve, reject) => writes.push({ url, response, resolve, reject })),
};
window.caches = { open: async () => cache };
const context = vm.createContext({
  window, location: window.location, crypto: webcrypto, caches: window.caches, bootMetrics: {},
  SHELL_BUILD_ID: 'test', AbortController, ReadableStream, Response, URL, TextDecoder, performance, console,
  failed: false, touchBrowser: false, rootPackReceipt: null, watchingStartup: false, startupProgressAt: 0,
  visibleNow: () => performance.now(), foregroundSince: 0, STARTUP_IDLE_MS: 120000,
  document: { hidden: false }, CustomEvent: class {},
  ReleaseIdentityError: class extends Error {},
  engine: { supportsOwnedPackBuffers: true, copyToFS(path, bytes, own) { mounts.push({ path, bytes, own }); } },
  async fetch(url) {
    const path = new URL(url, origin).pathname;
    if (path === '/runtime_pack_manifest.json') return new Response(serializedManifest);
    if (path === '/release_manifest.json') return Response.json(release);
    return new Response(payload);
  },
});
vm.runInContext(`${packOperations}\n${priorities}\n
  window.testOperations = packOperations;
  window.testRequestBootstrap = id => requestPack(id, null, false, true);
  window.testFilesystemReady = () => filesystemReadyResolve(true);
`, context);

const state = id => window.__ashenOathPreloadedPacks[id]?.state;
async function waitFor(condition) {
  const end = performance.now() + 4000;
  while (!condition()) {
    assert(performance.now() < end, 'Pack lifecycle condition did not settle');
    await delay(5);
  }
}

assert(window.testRequestBootstrap('discard'));
await waitFor(() => state('discard') === 'verified');
const discard = window.testOperations.get('discard').promise;
assert.deepEqual(JSON.parse(window.__ashenOathPrioritizePacks(['opening'])), []);
assert.equal(await discard, null);
assert.equal(state('discard'), 'cancelled');
assert.equal(window.testOperations.size, 0);
assert.equal(mounts.length, 0);

assert(window.__ashenOathRequestPack('promote', digest, payload.length, 'v', true));
await waitFor(() => writes.length === 1);
const promote = window.testOperations.get('promote').promise;
assert(window.__ashenOathRequestPack('promote', digest, payload.length, 'v'));
const reader = writes[0].response.body.getReader();
const chunks = [];
for (let chunk = await reader.read(); !chunk.done; chunk = await reader.read()) {
  assert(chunk.value.byteLength <= 256 * 1024);
  chunks.push(Buffer.from(chunk.value));
}
assert.deepEqual(Buffer.concat(chunks), payload);
writes[0].resolve();
await waitFor(() => state('promote') === 'verified');
assert.equal(mounts.length, 0);
window.testFilesystemReady();
assert.equal((await promote).state, 'preloaded');
assert.equal(writes.length, 1, 'Promotion must reuse the in-progress Cache Storage write');
assert.equal(window.testOperations.size, 0);
assert.equal(mounts[0].own, true);
assert.equal(sha256(Buffer.from(mounts[0].bytes)), digest);

assert(window.__ashenOathRequestPack('foreground', digest, payload.length, 'v'));
await waitFor(() => state('foreground') === 'preloaded');
assert.equal(window.testOperations.size, 0);
assert.equal(writes.length, 2, 'Mounted packs must stay ready while a best-effort cache write stalls');
await delay(550);
await assert.rejects(writes[1].response.body.getReader().read(), { name: 'AbortError' });
assert.equal(sha256(Buffer.from(mounts[1].bytes)), digest);
console.log('PASS verified-pack streaming, promotion, cancellation and mount readiness');

// Run the worker's real scheduler with in-memory transport and decode functions.
// Fill the compressed-byte budget at the engine barrier. Cancelling a waiter must
// admit the next download, and the root must always bypass the barrier.
{
  const start = shell.indexOf('      function deliveryWorker()');
  const end = shell.indexOf('      let delivery =', start);
  assert(start > 0 && end > start);
  const transfers = [], expanded = [], completed = [];
  const self = {
    postMessage(message) {
      if (message.result) completed.push(message.job);
      if (message.error) throw new Error(message.error);
    },
  };
  const worker = vm.createContext({ self, AbortController, crypto: webcrypto, Uint8Array, transfers, expanded });
  const source = shell.slice(start, end).replace('        self.onmessage =', `
        download = async job => { transfers.push(job); return new Uint8Array([1]).buffer; };
        prepareCodec = async () => {};
        restore = async task => { expanded.push(task.job); return task.body.slice(0); };
        self.onmessage =`);
  vm.runInContext(source + '\ndeliveryWorker();', worker);
  const remote = { bytes: 15 * 1048576, limit: 2, waitForEngine: true, nativeHash: sha256(Buffer.from([1])) };
  const send = data => self.onmessage({ data });
  for (const job of [1, 2, 3]) send({ job, remote, size: 1 });
  await delay(0);
  assert.deepEqual(transfers, [1, 2]);
  assert.deepEqual(expanded, []);
  send({ cancel: true, job: 1 });
  send({ root: true, job: 4, body: new Uint8Array([1]).buffer });
  await waitFor(() => transfers.length === 3 && completed.includes(4));
  assert.deepEqual(expanded, [4]);
  send({ engineStarted: true });
  await waitFor(() => completed.length === 3);
  assert.deepEqual(completed.sort(), [2, 3, 4]);
  send({ job: 5, remote, size: 1 });
  await waitFor(() => completed.includes(5));
  assert.deepEqual(expanded.sort(), [2, 3, 4, 5]);

  // A new worker can be created after startup, without an engineStarted event.
  const later = { ...remote, waitForEngine: false, bytes: 31 * 1048576 };
  vm.runInContext(source + '\ndeliveryWorker();', worker);
  send({ job: 6, remote: later, size: 1 });
  send({ job: 7, remote: later, size: 1 });
  await waitFor(() => completed.includes(7));
  assert.deepEqual(completed.slice(-2), [6, 7]);

  // A transfer slot is reusable before engine startup, independently of decode.
  vm.runInContext(source + '\ndeliveryWorker();', worker);
  for (const job of [8, 9, 10]) send({ job, remote: { ...remote, bytes: 10 * 1048576 }, size: 1 });
  await waitFor(() => transfers.includes(10));
  assert.equal(expanded.includes(8), false);
  send({ engineStarted: true });
  await waitFor(() => completed.includes(10));
  assert.deepEqual(completed.slice(-3), [8, 9, 10]);
}
console.log('PASS bounded transfers, root priority, cancellation and retry through engine startup');
