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
