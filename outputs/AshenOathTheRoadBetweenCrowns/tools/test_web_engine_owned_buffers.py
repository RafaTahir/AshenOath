"""Check the opt-in adapter against the actual committed engine glue."""

import base64
import gzip
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

from web_program_cache import enable_opening_programs
from web_engine_owned_buffers import (
    BUFFER_REPLACEMENTS, MAIN_PACK_MARKER, MAIN_PACK_REPLACEMENTS, MARKER,
    PACK_PATH_REPLACEMENTS, REPLACEMENTS, enable_owned_pack_buffers, enable_packed_resource_probes,
    _BOUNDED_GROW, _GROW, _PREVIOUS_GROW, _FIXED_GROW, limit_heap_slack, SAVE_REPLACEMENTS, _SAVE_V1, overlap_save_open,
)

ROOT = Path(__file__).resolve().parents[3]
WEB = Path(os.environ.get("ASHENOATH_TEST_WEB_ROOT", ROOT / "web"))
RELEASE = json.loads((WEB / "release_manifest.json").read_text())


def engine_source():
    payload = (WEB / RELEASE["engine"]["script"]).read_bytes()
    if RELEASE["engine"].get("script_encoding") == "br":
        import brotli
        return brotli.decompress(payload)
    return gzip.decompress(payload)


STOCK = engine_source().replace(_BOUNDED_GROW.encode(), _GROW.encode(), 1)
STOCK = STOCK.replace(_PREVIOUS_GROW.encode(), _GROW.encode(), 1)
STOCK = STOCK.replace(_FIXED_GROW.encode(), _GROW.encode(), 1)
if b"const discovery=Module['ashenSaveDiscovery']" in STOCK:
    STOCK = overlap_save_open(STOCK)
    for original, replacement in reversed(SAVE_REPLACEMENTS):
        STOCK = STOCK.replace(replacement.encode(), original.encode(), 1)
if b"missingPackPath(path){" in STOCK:
    for original, replacement in reversed(PACK_PATH_REPLACEMENTS):
        STOCK = STOCK.replace(replacement.encode(), original.encode(), 1)
if MARKER.encode() in STOCK:
    for original, replacement in reversed(REPLACEMENTS):
        STOCK = STOCK.replace(replacement.encode(), original.encode(), 1)


class OwnedPackBuffers(unittest.TestCase):
    def test_actual_engine_and_idempotence(self):
        patched = enable_owned_pack_buffers(STOCK)
        self.assertIn(MARKER.encode(), patched)
        self.assertIn(MAIN_PACK_MARKER.encode(), patched)
        self.assertEqual(enable_owned_pack_buffers(patched), patched)
        restored = patched.decode()
        for original, replacement in reversed(REPLACEMENTS):
            restored = restored.replace(replacement, original, 1)
        self.assertEqual(restored.encode(), STOCK)

    def test_unknown_glue_fails_closed(self):
        for original, _ in REPLACEMENTS:
            with self.subTest(boundary=original):
                candidate = STOCK
                if original.encode() not in candidate:
                    for old, replacement in BUFFER_REPLACEMENTS:
                        candidate = candidate.replace(old.encode(), replacement.encode(), 1)
                with self.assertRaisesRegex(ValueError, "Unsupported Godot"):
                    enable_owned_pack_buffers(candidate.replace(original.encode(), b"unknown", 1))

    def test_previous_owned_adapter_upgrades_without_changing_default_semantics(self):
        legacy = STOCK
        for original, replacement in BUFFER_REPLACEMENTS:
            legacy = legacy.replace(original.encode(), replacement.encode(), 1)
        self.assertEqual(enable_owned_pack_buffers(STOCK), enable_owned_pack_buffers(legacy))

    def test_partial_patch_fails_closed(self):
        patched = enable_owned_pack_buffers(STOCK)
        broken = patched.replace(REPLACEMENTS[1][1].encode(), REPLACEMENTS[1][0].encode())
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            enable_owned_pack_buffers(broken)
        broken_main = patched.replace(MAIN_PACK_REPLACEMENTS[0][1].encode(), MAIN_PACK_REPLACEMENTS[0][0].encode())
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            enable_owned_pack_buffers(broken_main)

    def test_packaging_round_trip_and_repeated_build(self):
        from build_web_runtime_manifest import compress_engine_script
        with tempfile.TemporaryDirectory(prefix="owned-pack-build-", dir=ROOT.parent) as scratch:
            script = Path(scratch) / "index.js"
            script.write_bytes(STOCK)
            compress_engine_script(script)
            first = script.read_bytes()
            pack_glue = enable_packed_resource_probes(enable_owned_pack_buffers(STOCK))
            self.assertEqual(gzip.decompress(first), enable_opening_programs(overlap_save_open(limit_heap_slack(pack_glue))))
            compress_engine_script(script)
            self.assertEqual(script.read_bytes(), first)


    def test_parallel_save_open_keeps_stock_mount_and_error_paths(self):
        tuned = overlap_save_open(STOCK)
        self.assertEqual(tuned, overlap_save_open(tuned))
        with self.assertRaisesRegex(ValueError, "IDBFS"):
            overlap_save_open(STOCK.replace(b"IDBFS.dbs[name]=db", b"unknown", 1))
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            overlap_save_open(tuned.replace(b"if(opening)await opening;", b"", 1))
        # Exercise the actual glue boundaries, including Godot's connection
        # cache, without touching a real browser profile or any journey data.
        script = r"""
const assert = require('node:assert/strict');
const src = require('node:fs').readFileSync(0, 'utf8');
new (require('node:vm').Script)(src);
function section(a, b) {
  const i = src.indexOf(a), j = src.indexOf(b, i);
  assert.ok(i > 0 && j > i);
  return src.slice(i, j);
}
const boot = new Function('Module','IDBFS','createWasm',
  'return (async()=>{' + section('var wasmExports;\n{\n const discovery=', 'var calledRun;') +
  'return wasmExports;})()');
const init = new Function('me','Godot','loadPath','response',
  section('function doInit(promise)', 'preloader.setProgressFunc(this.config.onProgress)') +
  'return doInit(response)');
const getDB = new Function('IDBFS', 'return ({' + section('getDB:(name,callback)=>', ',getLocalSet:') + '}).getDB');
const instantiate = new Function('WebAssembly','r',
  'return ({' + section("'instantiateWasm': function (imports", "'locateFile':") + '}).instantiateWasm');
const tick = () => new Promise(r => setImmediate(r));
const gate = () => {
  let resolve, reject;
  const promise = new Promise((yes, no) => { resolve = yes; reject = no; });
  return {resolve, reject, promise};
};
async function check(mode) {
  const wasm = gate(), listed = gate(), calls = [];
  let closed = 0, mounts = 0;
  const db = {close(){ closed++; }};
  const fs = {dbs:{}, indexedDB:()=>({open(name){
    assert.equal(name, '/userfs');
    const req = {result: db};
    calls.push(req);
    return req;
  }})};
  fs.getDB = getDB(fs);
  const me = {config:{persistentPaths:mode === 'custom' ? [] : ['/userfs'], getModuleConfig:()=>({})}};
  if (mode !== 'off') me.ashenSaveDiscovery = listed.promise;
  const godot = opts => boot(opts,fs,()=>wasm.promise);
  const module = {initFS:async paths=>{
    mounts++;
    if (paths.length) await new Promise(resolve => fs.getDB('/userfs',resolve));
  }};
  const ready = init(me,godot,'index',Promise.resolve(new Response('test')));
  await tick();
  assert.equal(calls.length,0);
  if (mode !== 'late') listed.resolve(mode === 'new');
  await tick();
  const early = !['late','off','custom'].includes(mode);
  assert.equal(calls.length,Number(early));
  if (mode === 'failed') {
    const error = assert.rejects(ready,/assembly/);
    wasm.reject(Error('assembly'));
    await error;
    calls[0].onsuccess();
    await tick();
    assert.equal(closed,1);
    assert.equal(mounts,0);
    assert.deepEqual(fs.dbs,{});
    return;
  }
  if (mode === 'denied') calls[0].onerror({target:{error:Error('denied')},preventDefault(){}});
  if (mode === 'new') calls[0].onsuccess();
  wasm.resolve(module);
  await tick();
  if (mode === 'late') listed.resolve(true);
  if (mode === 'existing') assert.equal(mounts,0);
  if (!['new','custom'].includes(mode)) calls.at(-1).onsuccess();
  await ready;
  assert.equal(me.rtenv,module);
  assert.equal(mounts,1);
  assert.equal(closed,0);
  assert.equal(calls.length,mode === 'denied' ? 2 : mode === 'custom' ? 0 : 1);
}
(async()=>{
  for (const mode of ['new','existing','late','off','custom','denied','failed']) await check(mode);
  for (const api of ['instantiateStreaming','instantiate']) {
    const bad = {[api]:async () => { throw Error(api); }};
    const run = instantiate(bad,new Response('test'));
    await assert.rejects(new Promise((yes,no)=>run({},yes,no)),new RegExp(api));
  }
  await assert.rejects(init({},null,'index',Promise.reject(Error('network'))),/network/);
  console.log('complete');
})().catch(e=>{console.error(e); process.exitCode=1;});
"""
        result = subprocess.run(["node", "-e", script], input=tuned, stdout=subprocess.PIPE, check=True, timeout=15)
        self.assertEqual(result.stdout.strip(), b"complete")


    def test_network_and_compile_precede_linking_without_hiding_errors(self):
        # Run the actual patched startup with a controllable streaming compiler.
        # Link a real empty module only after its complete body is available.
        tuned = overlap_save_open(STOCK)
        v1 = tuned.decode()
        for old, (_, new) in zip(_SAVE_V1, SAVE_REPLACEMENTS):
            v1 = v1.replace(new, old, 1)
        self.assertEqual(overlap_save_open(v1.encode()), tuned)
        self.assertIn(b'err("still waiting on run dependencies:")', tuned)
        script = r"""
const assert = require('node:assert/strict');
const src = require('node:fs').readFileSync(0, 'utf8');
const body = src.slice(src.indexOf('var wasmExports;\n{\n const discovery='), src.indexOf('var calledRun;'));
const start = new Function('Module','IDBFS','WebAssembly','createWasm',
  'return (async()=>{' + body + 'return wasmExports;})()');
const tick = () => new Promise(resolve => setImmediate(resolve));
const empty = new Uint8Array([0,97,115,109,1,0,0,0]);
async function trial(streaming, problem) {
  let release, linked = 0, closed = 0;
  const response = new Response(new ReadableStream({start(s){ release = () => {
    if(problem==='network') return s.error(Error('wire failed'));
    s.enqueue(problem==='compile' ? empty.slice(0,2) : empty);
    s.close();
  }; }}), {headers:{'Content-Type':'application/wasm'}});
  const opts = {ashenWasmResponse:response, ashenSaveDiscovery:Promise.resolve(true)};
  const fs = {dbs:{},getDB(path,done){this.dbs[path]={close(){closed++;}}; done();}};
  const api = {
    compileStreaming:streaming ? WebAssembly.compileStreaming : undefined,
    compile: WebAssembly.compile,
    instantiate:problem==='link' ? async()=>{throw Error('link failed');} : WebAssembly.instantiate,
  };
  const pending = start(opts,fs,api,()=>{
    linked++;
    return new Promise((resolve,reject)=>opts.instantiateWasm({},(instance,module)=>{
      assert.ok(module instanceof WebAssembly.Module);
      resolve(instance);
    },reject));
  });
  await tick();
  assert.equal(linked,0);
  assert.ok(fs.dbs['/userfs']);
  release();
  if (problem) {
    await assert.rejects(pending, problem==='compile' ? WebAssembly.CompileError : /failed/);
    await tick();
    assert.equal(closed,1);
    assert.equal(linked,Number(problem==='link'));
  } else {
    assert.ok((await pending) instanceof WebAssembly.Instance);
    assert.equal(linked,1);
    assert.equal(closed,0);
  }
  assert.equal(opts.ashenWasmResponse,undefined);
  assert.equal(opts.instantiateWasm,undefined);
}
(async()=>{
  for(const stream of [true,false]) for(const mode of ['', 'network','compile','link']) await trial(stream,mode);
})().catch(e=>{console.error(e);process.exitCode=1;});
"""
        subprocess.run(["node", "-e", script], input=tuned, check=True, timeout=20)

    def test_opening_shader_blocks_round_trip_godots_sources(self):
        source = Path(__file__).with_name("opening_programs.json.gz")
        lines, stages, pairs = json.loads(gzip.decompress(source.read_bytes()))
        bundle = enable_opening_programs(STOCK)
        blob = bundle.rsplit(b"const bytes = Uint8Array.from(atob('", 1)[1].split(b"')", 1)[0]
        blocks, grouped, links = json.loads(gzip.decompress(base64.b64decode(blob)))
        self.assertEqual(links, pairs)
        self.assertEqual(len(grouped), len(stages))
        for index, (before, after) in enumerate(zip(stages, grouped)):
            self.assertEqual(
                "\n".join(blocks[i] for i in after),
                "\n".join(lines[i] for i in before),
                f"stage {index}",
            )
        self.assertLess(sum(map(len, grouped)), sum(map(len, stages)) // 4)

    def test_opening_links_are_version_locked_and_refreshable(self):
        first = enable_opening_programs(STOCK)
        self.assertEqual(first, enable_opening_programs(first))
        self.assertEqual(first.count(b"var prepared=globalThis.__ashenOpeningPrograms"), 1)
        self.assertEqual(first.count(b"GLctx.linkProgram(program)"), 1)
        self.assertNotIn(b"ASHEN_PROGRAM_DATA", first)
        for mutation in (
            STOCK.replace(b"GLctx.linkProgram(", b"other(", 1),
            STOCK + b"GLctx.bindAttribLocation(",
            first.replace(b"?.compiled(GL.shaders[shader])", b"", 1),
            first[:-1],
        ):
            with self.assertRaises(ValueError):
                enable_opening_programs(mutation)

    def test_heap_slack_keeps_request_alignment_retry_and_limit(self):
        tuned = limit_heap_slack(STOCK)
        self.assertEqual(tuned, limit_heap_slack(tuned))
        previous = STOCK.replace(_GROW.encode(), _PREVIOUS_GROW.encode(), 1)
        self.assertEqual(tuned, limit_heap_slack(previous))
        fixed = STOCK.replace(_GROW.encode(), _FIXED_GROW.encode(), 1)
        self.assertEqual(tuned, limit_heap_slack(fixed))
        with self.assertRaises(ValueError):
            limit_heap_slack(tuned + _FIXED_GROW.encode())
        self.assertEqual(STOCK, tuned.replace(_BOUNDED_GROW.encode(), _GROW.encode()))
        for src in (STOCK, tuned):
            with self.assertRaises(ValueError):
                limit_heap_slack(src.replace(b"Math.max(requestedSize,overGrownHeapSize)", b"unknown"))
        test = r"""
const text = require('fs').readFileSync(0,'utf8');
const assert = require('assert/strict');
const start = text.indexOf('var _emscripten_resize_heap=');
const end = text.indexOf(';var maybeCStringToJsString=', start);
assert(start > 0 && end > start);
const resize = eval(text.slice(start,end)+';_emscripten_resize_heap');
const mb=1024**2, limit=2048*mb;
const HEAPU8={length:32*mb}, getHeapMax=()=>limit, err=()=>{};
const alignMemory=(v,n)=>Math.ceil(v/n)*n;
let calls=[], allow=1;
function growMemory(n) { calls.push(n); return calls.length>=allow; }
assert(resize(HEAPU8.length+1));
assert.deepEqual(calls,[alignMemory(32*mb*1.2,65536)]);
while (calls.at(-1)<120*mb) {
  HEAPU8.length=calls.at(-1);
  assert(resize(HEAPU8.length+1));
}
assert(calls.length<14); // was 22 reallocations
assert(calls.at(-1)<124*mb);
HEAPU8.length=96*mb; calls=[];
assert(resize(96*mb+1));
assert.deepEqual(calls,[100*mb]);
HEAPU8.length=160*mb; calls=[]; allow=3;
assert(resize(160*mb+1));
assert.deepEqual(calls,[164*mb,162*mb,161*mb]);
calls=[]; allow=1;
assert(resize(220*mb+1)); // A real allocation is never limited to the spare capacity.
assert.deepEqual(calls,[220*mb+65536]);
HEAPU8.length=2044*mb; calls=[];
assert(resize(2045*mb));
assert(!resize(limit+1));
assert.deepEqual(calls,[limit]);
"""
        result = subprocess.run(["node", "-e", test], input=tuned, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr.decode())

    def test_pack_probe_is_limited_to_currently_absent_directories(self):
        patched = enable_packed_resource_probes(STOCK)
        self.assertEqual(patched, enable_packed_resource_probes(patched))
        with self.assertRaises(ValueError):
            enable_packed_resource_probes(patched.replace(b"if(SYSCALLS.missingPackPath(path))", b""))
        with self.assertRaises(ValueError):
            enable_packed_resource_probes(STOCK.replace(b"lookup(parent,name){throw new FS.ErrnoError(44)}", b""))
        script = r"""
const fs = require('fs'), assert = require('assert/strict');
const text = fs.readFileSync(0,'utf8');
const code = text.slice(text.indexOf('var SYSCALLS='),text.indexOf('calculateAt(dirfd,path,allowEmpty){'));
const MEMFS = { node_ops: { lookup(){} } };
const root = { mount: { type: MEMFS }, node_ops: MEMFS.node_ops, contents: Object.create(null) };
const FS = { root, mayLookup: () => 0, cwd: () => '/' };
const miss = eval(code + "};SYSCALLS.missingPackPath.bind(SYSCALLS)");
for (const directory of ['scripts','assets','assets_external','data','shaders','.godot']) {
  assert(miss(directory+'/path'));
  assert(miss('/'+directory+'/path'));
  assert(!miss('/'+directory+'/../userfs/save'));
  assert(!miss(directory+'/nested/../../index.pck'));
  // The same path can become real or point into another mount later.
  root.contents[directory] = {mode: 16895};
  assert(!miss('/'+directory+'/path'));
  delete root.contents[directory];
}
for(const path of ['/userfs/game.save','userfs/scripts/example','/index.pck','/scripts','/assets2/id','/data/']) assert(!miss(path));
FS.cwd=()=>'/userfs';
assert(!miss('scripts/example'));
FS.mayLookup=()=>2;
assert(!miss('/scripts/example'));
FS.mayLookup=()=>0;
root.mount.type={};
assert(!miss('/scripts/example'));
"""
        result = subprocess.run(["node", "-e", script], input=patched, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr.decode())

    def test_real_glue_parses_and_transfers_only_when_explicit(self):
        script = r"""
const assert = require('node:assert/strict'), vm = require('node:vm'), fs = require('node:fs');
const source = fs.readFileSync(0, 'utf8');
new vm.Script(source);
const start = source.indexOf('copy_to_fs:function(path,buffer,takeOwnership){');
const end = source.indexOf('}};var GodotOS=', start);
assert(start >= 0 && end > start);
let stored, options;
const FS = { stat() {}, mkdirTree() {}, writeFile(path, bytes, flags) {
  options = flags;
  stored = flags.canOwn ? bytes : bytes.slice();
} };
const fn = vm.runInNewContext('({' + source.slice(start, end + 1) + '}).copy_to_fs',
  { FS, Uint8Array, GodotFS: { ENOENT: 44 }, GodotRuntime: { error: assert.fail } });
for (const owned of [undefined, false, true, 1]) {
  const bytes = new Uint8Array([71, 68, 80, 67, 9]);
  fn('/verified.pck', bytes.buffer, owned);
  assert.equal(options.canOwn, owned === true);
  assert.deepEqual([...stored], [...bytes]);
  assert.equal(stored.buffer === bytes.buffer, owned === true);
  if (owned !== true) { bytes[0] = 0; assert.equal(stored[0], 71); }
}
const publicStart = source.indexOf('copyToFS: function (path, buffer, takeOwnership) {');
const publicEnd = source.indexOf('\n\t\t\t},', publicStart);
assert(publicStart >= 0 && publicEnd > publicStart);
const method = vm.runInNewContext('({' + source.slice(publicStart, publicEnd + 5) + '}).copyToFS');
let forwarded;
for (const value of [undefined, false, true, 1]) {
  method.call({ rtenv: { copyToFS: (...args) => forwarded = args } }, '/p', new ArrayBuffer(4), value);
  assert.equal(forwarded[2], value === true);
}
assert.throws(() => method.call({ rtenv: null }, '/p', new ArrayBuffer(4)), /inited/);
console.log('OWNED PACK GLUE: PASS (default copies, explicit ownership, full engine syntax)');
"""
        result = subprocess.run(["node", "-e", script], input=enable_owned_pack_buffers(STOCK),
                                capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr.decode())

    def test_actual_preloader_only_transfers_private_network_main_pack(self):
        script = r"""
const assert = require('node:assert/strict'), vm = require('node:vm'), fs = require('node:fs');
const source = fs.readFileSync(0, 'utf8');
const preloadStart = source.indexOf('const Preloader =');
const preloadEnd = source.indexOf('\n/**', preloadStart);
assert(preloadStart >= 0 && preloadEnd > preloadStart);
const Preloader = vm.runInNewContext(source.slice(preloadStart, preloadEnd) + '; Preloader;', { ArrayBuffer, Uint8Array });
const start = source.indexOf('\t\t\tstart: function (override) {');
const end = source.indexOf('\n\t\t\t},', start);
assert(start >= 0 && end > start);
(async () => {
  for (const mainPack of ['', 'custom-main.pck']) {
    const preloader = new Preloader();
    const root = mainPack || 'index.pck';
    const network = new Uint8Array([71,68,80,67,9]).buffer;
    preloader.loadPromise = () => Promise.resolve(network);
    await preloader.preload('/download-root', root);
    await preloader.preload('/other-url', 'other.bin');
    const caller = new Uint8Array([71,68,80,67,1]).buffer;
    const view = new Uint8Array([3,4,5,6]).subarray(1,3);
    await preloader.preload(caller, root);
    await preloader.preload(view, root);
    assert.equal(preloader.preloadedFiles[0].ashenPrivateNetworkBuffer, true);
    assert.equal(preloader.preloadedFiles[2].ashenPrivateNetworkBuffer, undefined);
    assert.equal(preloader.preloadedFiles[3].ashenPrivateNetworkBuffer, undefined);
    const calls = [];
    let ran = false;
    const method = vm.runInNewContext('({' + source.slice(start, end + 5) + '}).start', { preloader, initPromise: null });
    await method.call({
      config: { update() {}, getGodotConfig() { return {}; }, mainPack, executable: 'index', gdextensionLibs: [], args: [] },
      init() { return Promise.resolve(); }, installServiceWorker() {},
      rtenv: { initConfig() {}, copyToFS(path, buffer, owned) { calls.push({path, buffer, owned}); },
        callMain() { assert.equal(preloader.preloadedFiles.length, 0); ran = true; } },
    });
    assert.equal(ran, true);
    assert.equal(calls.length, 4);
    assert.equal(calls[0].owned, true);
    assert.equal(calls[0].buffer, network);
    assert.equal(calls[1].owned, false); // Network data outside the main pack keeps copying.
    assert.equal(calls[2].owned, false); // Caller data at the same root path keeps copying.
    assert.equal(calls[3].owned, false); // Caller views also keep copying.
    assert.equal(calls[2].buffer, caller);
    assert.equal(calls[3].buffer, view);
  }
  console.log('OWNED MAIN PACK: PASS (actual network preloader, caller isolation, record cleanup)');
})().catch(error => { console.error(error); process.exitCode = 1; });
"""
        result = subprocess.run(["node", "-e", script], input=enable_owned_pack_buffers(STOCK), capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr.decode())


if __name__ == "__main__":
    unittest.main()
