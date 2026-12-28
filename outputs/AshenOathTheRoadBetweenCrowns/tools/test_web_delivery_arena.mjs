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
