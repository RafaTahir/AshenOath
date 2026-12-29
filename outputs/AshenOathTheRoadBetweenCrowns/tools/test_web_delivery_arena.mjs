// Run against the staged transport artifacts, using the actual shell worker and decoder.
import assert from 'node:assert/strict';
import { createHash, webcrypto } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';
import { gunzipSync } from 'node:zlib';

const web = resolve(process.env.ASHENOATH_TEST_WEB_ROOT ||
  fileURLToPath(new URL('../../../web', import.meta.url)));
const release = JSON.parse(readFileSync(resolve(web, 'release_manifest.json')));
const shell = readFileSync(new URL('../web_boot_shell.html', import.meta.url), 'utf8');
const sha = data => createHash('sha256').update(new Uint8Array(data)).digest('hex');
const artifacts = new Map(release.artifacts.map(record => [record.path, record]));

function response(path) {
  const file = artifacts.get(path);
  assert.ok(file && /^[\w./-]+$/.test(path) && !path.includes('..') && !path.startsWith('/'));
  const stored = readFileSync(resolve(web, path));
  assert.equal(sha(stored), file.sha256, path);
  const body = file.content_encoding === 'gzip' ? gunzipSync(stored) : stored;
  return body.buffer.slice(body.byteOffset, body.byteOffset + body.byteLength);
}

test('every single-interval decoder output reuses the spent compressed payload without changing native bytes', async () => {
  const start = shell.indexOf('function deliveryWorker() {');
  const end = shell.indexOf('let delivery = null', start);
  assert.ok(start >= 0 && end > start);
  const { decoder, basis, poster } = release.delivery;
  const codec = { decoder: { ...decoder, href: decoder.path }, basis: { ...basis, href: basis.path } };
  let deliver, memory, frameCount = 0, separateEnd = 0, sharedStart;
  const self = { postMessage: reply => deliver(reply) };
  // Observe the native call boundary. Use the unmodified Wasm for every restore.
  const wasm = {
    async instantiate(bytes, imports) {
      const { instance } = await WebAssembly.instantiate(bytes, imports);
      const api = instance.exports;
      memory = api.memory;
      function restore(dst, count, src, length, dict, used, work, size) {
        assert.ok(dict + used <= src);
        if (used) {
          assert.equal(used, basis.decoded_bytes);
          assert.equal(dict, sharedStart, 'use the verified dictionary in place');
        } else if (count === basis.decoded_bytes) {
          sharedStart = dst;
        }
        assert.equal(new DataView(memory.buffer).getUint32(src + 12, true), 1);
        assert.equal(dst, src + 24);
        assert.equal(work, Math.max(dst + count, src + length));
        assert.ok(work + size <= memory.buffer.byteLength);
        frameCount++;
        separateEnd = Math.max(separateEnd, src + length + count + size);
        return api.restore(dst, count, src, length, dict, used, work, size);
      }
      return { instance: { exports: { memory, heap: api.heap, restore } } };
    },
  };
  vm.runInNewContext(shell.slice(start, end) + '\ndeliveryWorker()', {
    self, AbortController, setTimeout, clearTimeout, crypto: webcrypto, WebAssembly: wasm,
    fetch: async path => ({ ok: true, arrayBuffer: async () => response(path) }),
  });
  const packs = [...artifacts.values()].filter(item => item.delivery === 'AOZ1');
  assert.ok(packs.length > 1);
  // Measure the real opening before any of the later worlds grow the worker.
  const order = new Map([['index.pck', 0], ['packs/opening.pck', 1]]);
  packs.sort((a, b) => (order.get(a.path) ?? 2) - (order.get(b.path) ?? 2));
  assert.equal(packs[0].path, 'index.pck');
  assert.equal(packs[1].path, 'packs/opening.pck');
  let job = 0;
  for (const pack of packs) {
    const root = pack.path === 'index.pck';
    const body = response(pack.path);
    assert.equal(sha(body), pack.wire_sha256, pack.path);
    const size = pack.decoded_bytes;
    const reply = await new Promise(resolveReply => {
      deliver = resolveReply;
      self.onmessage({ data: { job: ++job, root, codec, body, blocks: pack.blocks, size } });
    });
    assert.equal(reply.job, job);
    assert.equal(reply.error, undefined, pack.path + ' ' + reply.error);
    assert.equal(reply.result.byteLength, size, pack.path);
    if (root) {
      new Uint8Array(reply.result, poster.offset, poster.bytes).set(new Uint8Array(response(poster.path)));
      assert.ok(memory.buffer.byteLength < size, 'boot scratch must fit below the full restored pack');
      console.log('Boot decoder bytes', memory.buffer.byteLength, 'separate buffers', Math.ceil(separateEnd / 65536) * 65536);
    }
    if (pack.path === 'packs/opening.pck') {
      assert.ok(pack.blocks.length > 1);
      assert.ok(memory.buffer.byteLength < size, 'Greyfen must decode in less than one full district of scratch');
      console.log('Greyfen decoder bytes', memory.buffer.byteLength);
    }
    assert.equal(sha(reply.result), pack.decoded_sha256, pack.path);
  }
  assert.ok(frameCount >= packs.length + 1);
  assert.ok(memory.buffer.byteLength < separateEnd);
  console.log('All archives', packs.length, 'intervals', frameCount, 'arena bytes', memory.buffer.byteLength,
    'separate buffers', Math.ceil(separateEnd / 65536) * 65536);
});

test('the decoder workspace handles all native levels, exact block boundaries and a short destination', async () => {
  const { decoder } = release.delivery;
  const payload = response(decoder.path);
  assert.equal(sha(payload), decoder.sha256);
  const { instance: { exports: api } } = await WebAssembly.instantiate(payload, {});
  const block = 1 << 20;
  const source = api.heap() + 3; // The real record stream does not guarantee alignment.
  const dest = source + block + 32, room = 2 * block + 8192, restored = dest + room;
  const grow = restored + block - api.memory.buffer.byteLength;
  if (grow > 0) api.memory.grow(Math.ceil(grow / 65536));
  const bytes = new Uint8Array(api.memory.buffer);
  const view = new DataView(api.memory.buffer);
  for (const level of [1, 2, 3, 4]) {
    const tokens = level === 4;
    const header = tokens ? 12 : 4;
    view.setUint32(source, tokens ? 0x43534447 : 0x43525352, true);
    if (tokens) view.setUint32(source + 8, block, true);
    const raw = bytes.subarray(source + header, source + header + block);
    for (let i = 0; i < block; i++) raw[i] = (i * 23 + (i >>> 13)) & 255;
    const size = api.native(dest, room, source, header + block, level);
    assert.ok(size > header);
    // A resource exactly one block long has a second, empty final block.
    const input = dest + (tokens ? 12 : 24);
    const length = tokens ? size - 12 : view.getUint32(dest + 16, true);
    if (!tokens) {
      assert.equal(view.getUint32(dest + 8, true), block);
      assert.equal(size, 24 + length + view.getUint32(dest + 20, true) + 4);
    }
    assert.equal(api.unpack(restored, block, input, length), 1);
    assert.deepEqual(bytes.subarray(restored, restored + block), raw);
    assert.equal(api.native(dest, size, source, header + block, level), size);
    bytes[dest + size - 1] = 0x9a;
    assert.equal(api.native(dest, size - 1, source, header + block, level), 0);
    assert.equal(bytes[dest + size - 1], 0x9a);
  }
  assert.equal(api.native(dest, room, source, block + 12, 5), 0);
});

test('Greyfen gives queued actors space as each verified wire interval is consumed', async () => {
  const start = shell.indexOf('function deliveryWorker() {');
  const end = shell.indexOf('let delivery = null', start);
  assert.ok(start >= 0 && end > start);
  const { decoder, basis } = release.delivery;
  const codec = { decoder: { ...decoder, href: decoder.path }, basis: { ...basis, href: basis.path } };
  const district = artifacts.get('packs/opening.pck');
  const actor = artifacts.get('packs/actor_c11.pck');
  const limit = 30 * 1048576;
  assert.ok(district.blocks.length > 1 && actor);
  const code = shell.slice(start, end).replace('self.onmessage =',
    'self.used = () => retained; self.outstanding = () => requests.size; self.onmessage =');
  const load = (job, pack) => ({
    job, codec, size: pack.decoded_bytes, blocks: pack.blocks,
    remote: { url: pack.path, bytes: pack.wire_bytes, limit: 2, district: pack === district,
      sha256: pack.wire_sha256, nativeHash: pack.decoded_sha256 }
  });
  for (const mode of ['normal', 'cancel', 'no-transfer', 'bad-digest']) {
    const posted = [], restored = [], credits = [];
    let finish, fail, nextStarted = -1, input, initialBytes;
    const done = new Promise((resolve, reject) => { finish = resolve; fail = reject; });
    const send = data => self.onmessage({ data });
    const self = { postMessage(reply) {
      posted.push(reply);
      if (reply.job === 1 && reply.restored) {
        restored.push(reply.restored);
        credits.push(self.used());
        if (mode === 'cancel' && restored.length === 1) queueMicrotask(() => send({ cancel: true, job: 1 }));
      }
      if (reply.error) {
        if (mode === 'bad-digest' && reply.job === 1) finish(reply);
        else fail(Error(reply.error));
      }
      if (reply.result && reply.job === 1 && mode !== 'cancel') finish(reply);
      if (reply.result && reply.job === 3) finish(reply);
    }};
    const fetch = async (path, { signal }) => {
      if (path === 'capacity') {
        nextStarted = restored.length;
        return new Promise((_, reject) => signal.addEventListener('abort', () => reject(signal.reason), { once: true }));
      }
      return { ok: true, arrayBuffer: async () => {
        const bytes = response(path);
        if (path === district.path) {
          input = bytes;
          initialBytes = bytes.byteLength;
          if (mode === 'no-transfer') Object.defineProperty(bytes, 'transfer', { value: undefined });
        }
        return bytes;
      }};
    };
    vm.runInNewContext(code + '\ndeliveryWorker()', {
      self, fetch, crypto: webcrypto, WebAssembly, AbortController, setTimeout, clearTimeout,
    });
    send({ engineStarted: true });
    const job = load(1, district);
    if (mode === 'bad-digest') job.remote.nativeHash = '0'.repeat(64);
    send(job);
    // Exactly one byte over the cap until the first interval is spent.
    const blocker = load(2, actor);
    blocker.remote.url = 'capacity';
    blocker.remote.bytes = limit - district.wire_bytes + 1;
    send(blocker);
    let watchdog, poll;
    const deadline = new Promise((_, reject) => {
      watchdog = setTimeout(() => reject(Error('worker did not drain ' + mode)), 30000);
    });
    try {
      if (mode === 'cancel') {
        await Promise.race([deadline, new Promise(resolve => {
          const check = () => {
            if (restored.length && self.used() === blocker.remote.bytes) resolve();
            else poll = setTimeout(check, 2);
          };
          check();
        })]);
        send(load(3, actor));
      }
      const reply = await Promise.race([done, deadline]);
      assert.equal(initialBytes, district.wire_bytes);
      assert.ok(credits.every(n => n >= 0 && n <= limit));
      const supportsTransfer = mode !== 'no-transfer' && typeof ArrayBuffer.prototype.transfer === 'function';
      assert.equal(nextStarted, supportsTransfer ? 1 : district.blocks.length);
      if (mode === 'cancel') {
        assert.ok(!posted.some(p => p.job === 1 && (p.result || p.error)));
        assert.equal(sha(reply.result), actor.decoded_sha256);
      } else if (mode === 'bad-digest') {
        assert.match(reply.error, /identity mismatch/);
        assert.ok(!posted.some(p => p.result));
      } else {
        assert.equal(sha(reply.result), district.decoded_sha256);
        assert.equal(restored.at(-1), district.decoded_bytes);
      }
      if (supportsTransfer) assert.equal(input.byteLength, 0);
      if (mode === 'no-transfer') assert.equal(input.byteLength, initialBytes);
      assert.equal(self.used(), blocker.remote.bytes);
    } finally {
      clearTimeout(watchdog);
      clearTimeout(poll);
      send({ cancel: true, job: 2 });
    }
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(self.used(), 0);
    assert.equal(self.outstanding(), 0);
  }
});

test('mixed output and wire data must never overwrite the next header or payload', () => {
  const start = shell.indexOf('function fitsOutputTail(');
  const end = shell.indexOf('async function unpack(', start);
  assert.ok(start >= 0 && end > start);
  const fits = vm.runInNewContext(shell.slice(start, end) + '\nfitsOutputTail');
  const header = new DataView(new ArrayBuffer(36));
  header.setUint32(16, 4, true);
  assert.ok(fits(header, [28, 8], 36), 'output can stop exactly at the next frame');
  assert.ok(!fits(header, [29, 7], 36), 'overlap of even one byte needs separate buffers');
  assert.ok(!fits(header, [24, 8], 32));
  assert.ok(!fits(header, [28, 7], 36));
  assert.ok(!fits(header, [28, 8, 1], 37));
  assert.ok(!fits(header, [0, 36], 36));
  assert.ok(!fits(header, [1.5, 34.5], 36));
  header.setUint32(28, 1, true);
  assert.ok(!fits(header, [28, 8], 36));
});
