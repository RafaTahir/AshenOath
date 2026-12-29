import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

// Exercise the authoritative export shell, not a copy of its implementation or
// a generated web/index.html. Network, timers and the engine filesystem are fake.
const shell = readFileSync(new URL('../web_boot_shell.html', import.meta.url), 'utf8');
function sourceBetween(start, end) {
  const first = shell.indexOf(start);
  const last = shell.indexOf(end, first);
  assert.ok(first >= 0 && last > first, `Missing shell test boundary: ${start}`);
  return shell.slice(first, last);
}
const metadataSource = sourceBetween('      async function sha256Hex(payload)', '      function mountOpeningPackAfterReady()');
const shutdownSource = sourceBetween('      function showStartupError(', '      window.__ashenOathBootstrapFailure');
const startupSource = sourceBetween('      window.__ashenOathStart = async () => {', '    })();');
const digest = bytes => createHash('sha256').update(new Uint8Array(bytes)).digest('hex');
const digestBuffer = bytes => Uint8Array.from(createHash('sha256').update(new Uint8Array(bytes)).digest()).buffer;
const encode = value => new TextEncoder().encode(JSON.stringify(value));
const deferred = () => {
  let resolve, reject;
  const promise = new Promise((yes, no) => { resolve = yes; reject = no; });
  return { promise, resolve, reject };
};
const observe = promise => {
  const result = { state: 'pending' };
  promise.then(value => Object.assign(result, { state: 'fulfilled', value }),
    error => Object.assign(result, { state: 'rejected', error }));
  return result;
};
async function flush() {
  for (let index = 0; index < 40; index += 1) await Promise.resolve();
}

class Clock {
  now = 0;
  next = 1;
  timers = new Map();
  setTimeout = (callback, delay) => {
    const id = this.next++;
    this.timers.set(id, { callback, at: this.now + delay });
    return id;
  };
  clearTimeout = id => this.timers.delete(id);
  setInterval = (callback, delay) => {
    const id = this.next++;
    this.timers.set(id, { callback, at: this.now + delay, interval: delay });
    return id;
  };
  async advance(milliseconds) {
    const target = this.now + milliseconds;
    for (;;) {
      const due = [...this.timers].filter(([, timer]) => timer.at <= target)
        .sort((a, b) => a[1].at - b[1].at || a[0] - b[0])[0];
      if (!due) break;
      this.now = due[1].at;
      if (due[1].interval) due[1].at += due[1].interval;
      else this.timers.delete(due[0]);
      due[1].callback();
      await flush();
    }
    this.now = target;
    await flush();
  }
}

function openingHarness(manifest) {
  const started = [], receipts = new Map(), preloaded = {};
  for (const id of Object.keys(manifest.packs)) receipts.set(id, { delivery: 'AOZ1' });
  const priorities = sourceBetween('      let engineOwnsQueue = false;', '      const fresh = freshBrowser();');
  const context = vm.createContext({
    window: { __ashenOathPreloadedPacks: preloaded }, Worker: class {},
    packOperations: new Map(), delivery: {}, failed: false, receipts,
    requestPack(id) { started.push(id); },
  });
  vm.runInContext(priorities + '\nglobalThis.begin = fresh => preparePacks(data, fresh);', context);
  context.data = manifest;
  return { started, begin: context.begin, priority: context.window.__ashenOathPrioritizePacks };
}

function destinations() {
  const asset = (...dependencies) => ({ url: '/content', bytes: 42, dependencies });
  return {
    packs: { base: {}, opening: asset('base'), player: asset('rig'), rig: asset(),
      villager: asset('rig'), woodland: asset('rig'), court: asset('rig') },
    startup_dependencies: ['base', 'opening', 'villager', 'player'],
    zone_dependencies: { greyfen: ['opening', 'player', 'villager'],
      wychwood: ['opening', 'player', 'woodland'], castle: ['opening', 'player', 'court'] },
  };
}

test('only the intersection including transitive dependencies starts before save selection', async () => {
  const h = openingHarness(destinations());
  const db = deferred();
  const job = h.begin(db.promise);
  assert.deepEqual(h.started, ['opening', 'rig', 'player']);
  db.resolve(false);
  await job;
  assert.deepEqual(h.started, ['opening', 'rig', 'player']);
});

test('a fresh browser adds exactly the opening cast, without fetching other regions', async () => {
  const h = openingHarness(destinations());
  await h.begin(true);
  assert.deepEqual(h.started, ['opening', 'rig', 'player', 'villager']);
});

test('a late database check cannot take over the selected journey', async () => {
  const h = openingHarness(destinations());
  const db = deferred();
  const job = h.begin(db.promise);
  h.priority(['opening', 'rig', 'player', 'court']);
  db.resolve(true);
  await job;
  assert.deepEqual(h.started, ['opening', 'rig', 'player']);
});

test('missing or incomplete route declarations never imply an opening cast', async () => {
  for (const routes of [undefined, {}, { elsewhere: [] }, { elsewhere: null }]) {
    const h = openingHarness({ ...destinations(), zone_dependencies: routes });
    await h.begin(false);
    assert.deepEqual(h.started, []);
  }
});

function fixture(change = () => {}) {
  const bodies = new Map(['campaign', 'opening_materials'].map(id => [id, new TextEncoder().encode(`GDPCfixture:${id}`)]));
  const manifest = {
    release_id: 'metadata-fixture',
    packs: Object.fromEntries([...bodies].map(([id, bytes]) => [id, {
      status: 'streamed_web_candidate', version: 'metadata-fixture', bytes: bytes.byteLength,
      sha256: digest(bytes), url: `packs/${id}.pck?sha256=${digest(bytes)}`,
    }])),
  };
  const root = new TextEncoder().encode('GDPCfixture:boot');
  const release = {
    build_id: 'metadata-fixture',
    root_pck: { path: 'index.pck', decoded_bytes: root.byteLength, decoded_sha256: digest(root) },
    artifacts: [...bodies].map(([id, bytes]) => ({
      path: `packs/${id}.pck`, decoded_bytes: bytes.byteLength, decoded_sha256: digest(bytes),
    })),
  };
  change(manifest, release);
  const bytes = encode(manifest);
  release.runtime_pack_manifest = { sha256: digest(bytes) };
  return { manifest, release, bytes, bodies, root };
}

function harness(options = {}) {
  const data = options.data || fixture();
  const clock = new Clock();
  const requests = [], copied = [], errors = [];
  let route = options.route;
  const defaultResponse = path => {
    if (path === '/release_manifest.json') return { ok: true, json: async () => data.release };
    if (path === '/runtime_pack_manifest.json') return { ok: true, arrayBuffer: async () => data.bytes.buffer };
    if (path === '/index.pck') return { ok: true, arrayBuffer: async () => data.root.buffer };
    const id = /^\/packs\/([a-z0-9_]+)\.pck$/.exec(path)?.[1];
    assert.ok(data.bodies.has(id), `Unexpected fake fetch: ${path}`);
    return { ok: true, arrayBuffer: async () => data.bodies.get(id).buffer };
  };
  const crypto = { subtle: { digest: (_algorithm, bytes) => options.hash ? options.hash(bytes) : Promise.resolve(digestBuffer(bytes)) } };
  const window = {
    crypto, location: { href: 'https://game.invalid/', origin: 'https://game.invalid' },
    __ashenOathPreloadedPacks: {}, setTimeout: clock.setTimeout, clearTimeout: clock.clearTimeout,
    setInterval: clock.setInterval, clearInterval: clock.clearTimeout, dispatchEvent() {},
  };
  if (options.cache) window.caches = options.cache;
  const context = vm.createContext({
    AbortController, ReadableStream, Response, URL, TextDecoder, Uint8Array, crypto, window, location: window.location,
    caches: options.cache, touchBrowser: false, startupBytes: 0,
    SHELL_BUILD_ID: 'metadata-fixture', failed: false, bootMetrics: {}, startupDeadline: 0,
    rootRequest: null, rootPackReceipt: null, ReleaseIdentityError: class extends Error {},
    visibleNow: () => clock.now, foregroundSince: 0, startupProgressAt: 0, watchingStartup: false, STARTUP_IDLE_MS: 120000,
    document: { hidden: false, getElementById: () => ({}) }, errorPanel: {}, loading: {},
    updateAudioNotice() {}, setBootState() {}, reload: { focus() {} },
    CustomEvent: class { constructor(type, init) { this.type = type; this.detail = init.detail; } },
    engine: { supportsOwnedPackBuffers: options.ownedBuffers === true,
      copyToFS: (path, bytes, owned) => copied.push({ path, bytes: new Uint8Array(bytes), owned }), requestQuit() {} },
    console: { error: (...values) => errors.push(values) },
    fetch: (url, init) => {
      const request = { url: String(url), path: new URL(url, window.location.href).pathname, ...init };
      requests.push(request);
      const response = () => defaultResponse(request.path);
      return Promise.resolve(route ? route(request, response) : response());
    },
  });
  vm.runInContext(metadataSource + shutdownSource + `
    globalThis.api = {
      manifest: getPackManifest, wait: awaitWithAbort,
      operation: id => packOperations.get(id),
      bootstrap: id => requestPack(id, null, false, true),
      drainBootWrites, scheduleBootWrites, bootMetrics,
      loading: state => { watchingStartup = state; },
      metadataSignal: () => manifestAttempt?.controller.signal,
      filesystemReady: () => filesystemReadyResolve(true),
      shutdown: () => showStartupError('Fixture shutdown'),
    };
  `, context, { filename: 'web_boot_shell.html:metadata' });
  if (options.remote) Object.assign(context, { Worker: class {}, engineBooted: true });
  if (options.decode) {
    context.mockDecoder = options.decode;
    vm.runInContext('decodeAsset = mockDecoder', context);
  }
  if (options.filesystemReady !== false) context.api.filesystemReady();
  return {
    data, clock, requests, copied, errors, api: context.api,
    fill: id => window.__ashenOathRequestPack(id, null, 0, '', true),
    request: id => window.__ashenOathRequestPack(id), cancel: id => window.__ashenOathCancelPack(id),
    state: id => window.__ashenOathPreloadedPacks[id],
    setRoute: replacement => { route = replacement; },
    count: path => requests.filter(request => request.path === path).length,
    startEngine: Engine => {
      Object.assign(context, { Engine, fresh: Promise.resolve(false), GODOT_CONFIG: {
        executable: 'engine', mainPack: 'index.pck', fileSizes: { 'index.pck': data.root.byteLength, 'engine.wasm': 128 }, args: [],
      }, started: false,
        engineBooted: false, startupResourceError: '', performance: { now: () => clock.now, mark() {} },
        captureEngineAudioContext: () => () => {}, updateLoading() {}, mountOpeningPackAfterReady() {}, recoverReleaseIdentity() {} });
      vm.runInContext(startupSource, context);
      return window.__ashenOathStart();
    },
  };
}

test('a fresh boot probes once and creates its cache after the opening mounts', async () => {
  const names = [], writes = [];
  let probes = 0;
  const h = harness({ ownedBuffers: true, cache: {
    has: async () => { probes++; return false; },
    open: async name => {
      names.push(name);
      return {
        keys: async () => [],
        put: async (url, response) => { writes.push(digest(await response.arrayBuffer())); },
      };
    },
  } });
  const ids = ['campaign', 'opening_materials'];
  for (const id of ids) h.api.bootstrap(id);
  await Promise.all(ids.map(id => h.api.operation(id).promise));
  assert.equal(probes, 1);
  assert.equal(h.copied.length, 2);
  assert.deepEqual(names, []);
  await h.api.drainBootWrites();
  assert.deepEqual(names, ['ashenoath-runtime-packs-content-v2']);
  assert.deepEqual(writes.sort(), ids.map(id => h.data.manifest.packs[id].sha256).sort());
});

test('an existing boot cache opens once and returns individually verified packs', async () => {
  const data = fixture();
  let opens = 0;
  const h = harness({ data, ownedBuffers: true, cache: {
    has: async () => true,
    open: async () => {
      opens++;
      return { match: async url => new Response(data.bodies.get(new URL(url).pathname.split('/').pop().split('.')[0])) };
    },
  } });
  const ids = ['campaign', 'opening_materials'];
  for (const id of ids) h.api.bootstrap(id);
  await Promise.all(ids.map(id => h.api.operation(id).promise));
  assert.equal(opens, 1);
  assert.equal(h.copied.length, 2);
  assert.equal(h.requests.filter(r => r.path.startsWith('/packs/')).length, 0);
  for (const id of ids) assert.equal(h.state(id).state, 'preloaded');
});

test('concurrent background downloads share one open without sharing cancellation', async () => {
  const store = deferred();
  let opens = 0;
  const h = harness({ cache: { open: () => { opens++; return store.promise; } } });
  h.request('campaign');
  h.request('opening_materials');
  const a = h.api.operation('campaign').promise, b = h.api.operation('opening_materials').promise;
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(opens, 1);
  h.cancel('campaign');
  store.resolve({ match: async () => undefined, put: async () => {}, keys: async () => [] });
  await Promise.all([a, b]);
  assert.equal(h.copied.length, 1);
  assert.equal(h.state('opening_materials').state, 'preloaded');
});

test('one stalled cache open cannot poison later streaming slots', async () => {
  let opens = 0;
  const stuck = deferred();
  const h = harness({ cache: { open: async () => {
    opens++;
    if (opens === 1) return stuck.promise;
    return { match: async () => undefined, put: async () => {}, keys: async () => [] };
  } } });
  h.request('campaign');
  const first = h.api.operation('campaign').promise;
  await new Promise(resolve => setImmediate(resolve));
  await h.clock.advance(501);
  await first;
  h.request('opening_materials');
  await h.api.operation('opening_materials').promise;
  assert.equal(opens, 2);
  assert.equal(h.copied.length, 2);
  stuck.reject(new Error('first cache was not available'));
  await flush();
  assert.equal(h.errors.length, 0);
});

test('owned startup buffers reach the engine before cache I/O and persist serially', async () => {
  const writes = [];
  const h = harness({ ownedBuffers: true, cache: { open: async () => ({
    match: async () => undefined, keys: async () => [],
    put: (url, body) => {
      const completion = deferred();
      writes.push({ url, body, completion });
      return completion.promise;
    },
  }) } });
  for (const id of ['campaign', 'opening_materials']) {
    assert.ok(h.api.bootstrap(id));
    assert.equal((await h.api.operation(id).promise).state, 'preloaded');
  }
  assert.equal(h.copied.length, 2);
  assert.equal(writes.length, 0);
  // The real engine holds the original ArrayBuffer in MEMFS.
  const draining = h.api.drainBootWrites();
  await h.api.drainBootWrites();
  assert.equal(writes.length, 1);
  assert.equal(digest(await writes[0].body.arrayBuffer()), h.data.manifest.packs.campaign.sha256);
  writes[0].completion.resolve();
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(writes.length, 2);
  assert.equal(digest(await writes[1].body.arrayBuffer()), h.data.manifest.packs.opening_materials.sha256);
  writes[1].completion.resolve();
  await draining;
  assert.equal(h.copied.length, 2);
});

test('new packs persist verified bytes without waiting for optional cache I/O', async () => {
  let writes = 0;
  const pending = deferred();
  let cachedResponse;
  const h = harness({ cache: { open: async () => ({
    match: async () => undefined,
    put: (_url, response) => { writes++; cachedResponse = response; return pending.promise; },
    keys: async () => [], delete: async () => true,
  }) } });
  h.request('campaign');
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.requests.find(request => request.path === '/packs/campaign.pck').cache, 'force-cache');
  assert.equal(writes, 1);
  assert.equal(digest(await cachedResponse.arrayBuffer()), h.data.manifest.packs.campaign.sha256);
  pending.resolve();
  await flush();
});

test('valid decoded caches remain readable and hash verified without another write', async () => {
  const data = fixture();
  let writes = 0;
  const h = harness({ data, cache: { open: async () => ({
    match: async () => ({ ok: true, arrayBuffer: async () => data.bodies.get('campaign').buffer }),
    put: async () => { writes++; },
    delete: async () => true,
  }) } });
  h.request('campaign');
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.count('/packs/campaign.pck'), 0);
  assert.deepEqual(h.copied[0].bytes, data.bodies.get('campaign'));
  await flush();
  assert.equal(writes, 0, 'A cache hit must not be rewritten');
});

test('corrupt cache is removed and Retry persists only verified network bytes', async () => {
  const data = fixture();
  let stale = true, deletions = 0, writes = 0;
  const bad = new Uint8Array(data.bodies.get('campaign'));
  bad[0] ^= 1;
  const h = harness({ data, cache: { open: async () => ({
    match: async () => stale ? { ok: true, arrayBuffer: async () => bad.buffer } : undefined,
    delete: async () => { stale = false; deletions++; return true; },
    put: async () => { writes++; }, keys: async () => [],
  }) } });
  h.request('campaign');
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'failed');
  assert.equal(h.copied.length, 0);
  assert.equal(deletions, 1);
  assert.equal(writes, 0);
  h.request('campaign');
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(writes, 1);
  assert.equal(h.requests.find(request => request.path === '/packs/campaign.pck').cache, 'reload');
});

test('unavailable persistent cache does not prevent HTTP-cached pack loading', async () => {
  const h = harness({ cache: { open: async () => { throw new Error('Storage unavailable'); } } });
  h.request('campaign');
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.count('/packs/campaign.pck'), 1);
});

test('fresh cache creation gives the first interactive menu a turn and still fills while idle', async () => {
  for (const playing of [true, false]) {
    let opened = 0;
    const writes = [];
    const h = harness({ ownedBuffers: true, cache: {
      has: async () => false,
      open: async () => {
        opened++;
        return { keys: async () => [], put: async (url, response) => {
          writes.push(digest(await response.arrayBuffer()));
        } };
      },
    } });
    h.api.bootstrap('campaign');
    await h.api.operation('campaign').promise;
    assert.equal(h.state('campaign').state, 'preloaded');
    h.api.bootMetrics.menu_ready_ms = 1;
    h.api.scheduleBootWrites();
    await h.clock.advance(playing ? 6000 : 29999);
    assert.equal(opened, 0);
    if (playing) {
      h.api.bootMetrics.first_control_ms = 6000;
      h.api.scheduleBootWrites(1000);
      await h.clock.advance(999);
      assert.equal(opened, 0);
    }
    await h.clock.advance(1);
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(opened, 1);
    assert.deepEqual(writes, [h.data.manifest.packs.campaign.sha256]);
    await h.clock.advance(35000);
    assert.equal(opened, 1);
  }
});

test('an immediate Continue defers both bootstrap and selected packs past first input', async () => {
  const writes = [];
  const h = harness({ ownedBuffers: true, cache: { open: async () => ({
    match: async () => undefined, keys: async () => [],
    put: async url => { writes.push(url); },
  }) } });
  h.api.bootstrap('campaign');
  await h.api.operation('campaign').promise;
  h.api.bootMetrics.menu_ready_ms = 1;
  h.api.scheduleBootWrites();
  h.api.loading(true);
  h.request('opening_materials');
  await h.api.operation('opening_materials').promise;
  await h.clock.advance(6500);
  assert.equal(h.copied.length, 2);
  assert.equal(writes.length, 0);
  h.api.loading(false);
  h.api.bootMetrics.first_control_ms = 6500;
  h.api.scheduleBootWrites(1000);
  await h.clock.advance(999);
  assert.equal(writes.length, 0);
  await h.clock.advance(1);
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(writes.length, 2);
  assert.equal(h.copied.length, 2);
});

test('cache quota failures do not invalidate a verified mounted pack', async () => {
  let body;
  const h = harness({ cache: { open: async () => ({
    match: async () => undefined, put: async (_url, response) => {
      body = response.body;
      throw new Error('Quota exceeded');
    },
    delete: async () => true,
  }) } });
  h.request('campaign');
  await h.api.operation('campaign').promise;
  await flush();
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.copied.length, 1);
  assert.equal(h.errors.length, 0);
  assert.equal((await body.getReader().read()).done, true);
});

test('verified packs enter the initialized filesystem before project startup finishes', async () => {
  const h = harness({ filesystemReady: false });
  const initialized = deferred(), running = deferred();
  let loads = 0;
  class Engine {
    static getMissingFeatures() { return []; }
    init() {
      assert.equal(typeof this.ashenSaveDiscovery.then, 'function');
      return initialized.promise;
    }
    start({ args }) {
      assert.equal(args[0], '--main-pack');
      assert.equal(args[1], '/index.pck');
      assert.equal(digest(h.copied[0].bytes), h.data.release.root_pck.decoded_sha256);
      loads += 1;
      return running.promise;
    }
    copyToFS(path, bytes) { h.copied.push({ path, bytes }); }
  }
  h.request('campaign');
  const started = observe(h.startEngine(Engine));
  await flush();
  assert.equal(h.state('campaign').state, 'verified');
  assert.equal(h.copied.length, 0);
  initialized.resolve();
  await flush();
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.copied.length, 2);
  assert.equal(h.count('/index.pck'), 1);
  assert.equal(started.state, 'pending');
  running.resolve();
  await flush();
  assert.equal(started.state, 'fulfilled');
  assert.equal(loads, 1);
});

test('failed engine initialization never copies verified packs into an unavailable filesystem', async () => {
  const h = harness({ filesystemReady: false });
  const initialized = deferred();
  class Engine {
    static getMissingFeatures() { return []; }
    init() { return initialized.promise; }
    start() { assert.fail('start after failed initialization'); }
    copyToFS() { assert.fail('copy after failed initialization'); }
    requestQuit() {}
  }
  h.request('campaign');
  const starting = h.startEngine(Engine);
  await flush();
  initialized.reject(new Error('Engine initialization failed'));
  await starting;
  await flush();
  assert.equal(h.copied.length, 0);
  assert.equal(h.request('campaign'), false);
});

function touchBridge() {
  const listeners = new Map();
  const rect = { left: 8, top: 4, width: 812, height: 375 };
  const canvas = { getBoundingClientRect: () => ({ ...rect }) };
  const window = { addEventListener(type, handler) { listeners.set(type, handler); } };
  vm.runInNewContext(sourceBetween('      const gameTouches = new Map();', '      let startupDeadline ='),
    { window, canvas, document: { addEventListener() {} } });
  const calls = [];
  window.__ashenOathBindTouch((...args) => calls.push(args));
  function send(type, pointerType = 'touch', identifier = 17, y = 280, target = canvas) {
    let stopped = false;
    listeners.get(type)({
      type, target, pointerType, changedTouches: [{ identifier, clientX: 152, clientY: y }],
      stopImmediatePropagation() { stopped = true; },
    });
    return stopped;
  }
  return { window, send, calls, rect };
}

test('a gameplay drag reaches the stick without the duplicate Web mouse motion', () => {
  const { window, send, calls } = touchBridge();
  assert.equal(send('touchstart'), false, 'menu belongs to Godot');
  assert.equal(send('pointermove'), false);
  window.__ashenOathTouchGameplay = true;
  assert.equal(send('pointermove'), false, 'no active finger');
  assert.equal(send('touchstart'), true);
  assert.equal(send('pointermove'), true);
  assert.equal(send('touchmove', 'touch', 17, 160), true);
  assert.deepEqual(calls, [
    ['start', 17, 144, 276, 0, 0, 812, 375],
    ['move', 17, 144, 156, 0, -120, 812, 375],
  ]);
  for (const pointer of ['mouse', 'pen']) assert.equal(send('pointermove', pointer), false);
  assert.equal(send('pointermove', 'touch', 17, 160, {}), false, 'non-canvas surface');
  assert.equal(send('touchend'), true);
  assert.equal(send('pointermove'), false);
});

test('multi-touch, cancellation and menu handoff release duplicate-motion protection', () => {
  const { window, send, calls } = touchBridge();
  window.__ashenOathTouchGameplay = true;
  send('touchstart');
  send('touchstart', 'touch', 21);
  send('touchcancel');
  assert.equal(send('pointermove'), true, 'second contact still held');
  send('pagehide');
  assert.equal(send('pointermove'), false);
  assert.deepEqual(calls.map(a => a.slice(0, 2)), [['start', 17], ['start', 21], ['cancel', 17], ['cancel', 21]]);
  send('touchstart');
  window.__ashenOathTouchGameplay = false;
  assert.equal(send('pointermove'), false, 'dialogue controls restored');
  send('touchend');
  window.__ashenOathTouchGameplay = true;
  assert.equal(send('pointermove'), false);
  send('touchstart');
  window.__ashenOathBindTouch(null);
  assert.equal(send('pointermove'), false, 'shutdown');
});

test('losing focus or rotating through a hidden canvas cancels each finger just once', () => {
  for (const hidden of [true, false]) {
    const { window, send, calls, rect } = touchBridge();
    window.__ashenOathTouchGameplay = true;
    send('touchstart');
    send('touchstart', 'touch', 22);
    if (hidden) rect.width = 0;
    send(hidden ? 'touchend' : 'blur');
    send('pagehide');
    assert.deepEqual(calls.slice(2), [
      ['cancel', 17, 144, 276, 0, 0, 812, 375],
      ['cancel', 22, 144, 276, 0, 0, 812, 375],
    ]);
    rect.width = 812;
    assert.equal(send('pointermove'), false);
    assert.equal(send('touchstart'), true);
  }
});

test('the complete source shell scripts parse', () => {
  const scripts = [...shell.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script>/g)];
  assert.ok(scripts.length > 0);
  for (const [, source] of scripts) new vm.Script(source, { filename: 'web_boot_shell.html' });
});

for (const ownedBuffers of [false, true]) {
  test(`verified pack ownership requires explicit engine capability: ${ownedBuffers}`, async () => {
    const h = harness({ ownedBuffers });
    h.request('campaign');
    await flush();
    assert.equal(h.state('campaign').state, 'preloaded');
    assert.equal(h.copied[0].owned, ownedBuffers);
    assert.equal(digest(h.copied[0].bytes), h.data.manifest.packs.campaign.sha256);
  });
}

test('concurrent packs share one validated manifest and retain successful metadata', async () => {
  const h = harness();
  h.request('campaign');
  h.request('opening_materials');
  const shared = h.api.manifest();
  await flush();
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.state('opening_materials').state, 'preloaded');
  assert.equal(h.copied.length, 2);
  assert.equal(h.count('/release_manifest.json'), 1);
  assert.equal(h.count('/runtime_pack_manifest.json'), 1);
  assert.equal(h.api.manifest(), shared);
  assert.equal(h.clock.timers.size, 0);
  assert.equal(h.requests[0].signal, h.requests[1].signal);
});

for (const path of ['/release_manifest.json', '/runtime_pack_manifest.json']) {
  for (const phase of ['headers', 'body']) {
    test(`metadata deadline bounds stalled ${path} ${phase}, then explicit Retry recovers`, async () => {
      const stalled = deferred();
      const h = harness({ route: (request, next) => {
        if (request.path !== path) return next();
        if (phase === 'headers') return stalled.promise; // Deliberately ignores abort.
        return { ok: true, json: () => stalled.promise, arrayBuffer: () => stalled.promise };
      } });
      h.request('campaign');
      await flush();
      const metadataSignal = h.api.metadataSignal();
      await h.clock.advance(14999);
      assert.equal(h.state('campaign').state, 'loading');
      await h.clock.advance(1);
      assert.equal(metadataSignal.aborted, true);
      assert.equal(h.state('campaign').state, 'failed');
      assert.match(h.state('campaign').error, /metadata request timed out/i);
      await h.clock.advance(30000);
      assert.equal(h.count('/release_manifest.json'), 1, 'failure must not create automatic retry loops');
      h.setRoute(null);
      h.request('campaign');
      await flush();
      assert.equal(h.state('campaign').state, 'preloaded');
      assert.equal(h.count('/release_manifest.json'), 2);
      assert.equal(h.requests.find(request => request.path === '/packs/campaign.pck').cache, 'reload');
      assert.equal(h.clock.timers.size, 0);
    });
  }
}

test('the 15-second budget covers both requests rather than restarting per response', async () => {
  const releaseHeaders = deferred(), runtimeBody = deferred();
  const h = harness({ route: (request, next) => {
    if (request.path === '/release_manifest.json') return releaseHeaders.promise;
    if (request.path === '/runtime_pack_manifest.json') return { ok: true, arrayBuffer: () => runtimeBody.promise };
    return next();
  } });
  h.request('campaign');
  await h.clock.advance(8000);
  releaseHeaders.resolve({ ok: true, json: async () => h.data.release });
  await flush();
  await h.clock.advance(6999);
  assert.equal(h.state('campaign').state, 'loading');
  await h.clock.advance(1);
  assert.equal(h.state('campaign').state, 'failed');
});

for (const oldOutcome of ['resolve', 'reject']) {
  test(`timeout covers validation and a late old ${oldOutcome} cannot replace new metadata`, async () => {
    const oldHash = deferred();
    let calls = 0;
    const h = harness({ hash: bytes => ++calls === 1 ? oldHash.promise : Promise.resolve(digestBuffer(bytes)) });
    h.request('campaign');
    await flush();
    const old = h.api.manifest();
    const result = observe(old);
    await h.clock.advance(15000);
    assert.equal(result.state, 'rejected');
    h.request('campaign');
    const replacement = h.api.manifest();
    await flush();
    assert.notEqual(replacement, old);
    assert.equal(h.state('campaign').state, 'preloaded');
    if (oldOutcome === 'resolve') oldHash.resolve(digestBuffer(h.data.bytes));
    else oldHash.reject(new Error('Late old digest failure'));
    await flush();
    assert.equal(h.api.manifest(), replacement);
    assert.equal(h.state('campaign').state, 'preloaded');
    assert.equal(h.copied.length, 1);
    assert.equal(h.count('/release_manifest.json'), 2);
  });
}

test('cancelling one of two metadata consumers settles it without aborting its sibling', async () => {
  const headers = deferred();
  const h = harness({ route: (request, next) => request.path === '/release_manifest.json' ? headers.promise : next() });
  h.request('campaign');
  h.request('opening_materials');
  const cancelled = observe(h.api.operation('campaign').promise);
  const sharedSignal = h.api.metadataSignal();
  h.cancel('campaign');
  await flush();
  assert.equal(cancelled.state, 'fulfilled');
  assert.equal(cancelled.value, null);
  assert.equal(h.state('campaign').state, 'cancelled');
  assert.equal(sharedSignal.aborted, false);
  assert.equal(h.state('opening_materials').state, 'loading');
  headers.resolve({ ok: true, json: async () => h.data.release });
  await flush();
  assert.equal(h.state('opening_materials').state, 'preloaded');
  assert.equal(h.copied.length, 1);
  h.request('campaign');
  await flush();
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.count('/release_manifest.json'), 1);
  assert.equal(h.copied.length, 2);
});

test('immediate cancel and restart cannot let the old operation overwrite its replacement', async () => {
  const headers = deferred();
  const h = harness({ route: (request, next) => request.path === '/release_manifest.json' ? headers.promise : next() });
  h.request('campaign');
  const old = h.api.operation('campaign');
  h.cancel('campaign');
  h.request('campaign');
  const replacement = h.api.operation('campaign');
  await flush();
  assert.notEqual(old, replacement);
  assert.equal(h.state('campaign').state, 'loading');
  headers.resolve({ ok: true, json: async () => h.data.release });
  await flush();
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.copied.length, 1);
  assert.equal(h.count('/release_manifest.json'), 1);
});

test('an already-aborted consumer rejects promptly and still handles late underlying rejection', async () => {
  const h = harness(), underlying = deferred(), controller = new AbortController();
  controller.abort(new Error('Consumer left'));
  const result = observe(h.api.wait(underlying.promise, controller.signal));
  await flush();
  assert.equal(result.state, 'rejected');
  assert.match(result.error.message, /Consumer left/);
  underlying.reject(new Error('Late ignored work'));
  await flush();
});

test('a delayed timer during synchronous engine startup lets a completed transfer run', async () => {
  const transfer = deferred();
  const h = harness({ route: (request, next) => request.path.startsWith('/packs/') ? transfer.promise : next() });
  h.request('campaign');
  await flush();
  // No JS turns during engine.start(). Its first queued timer runs before fetch resolves.
  const interval = [...h.clock.timers.values()].find(timer => timer.interval);
  h.clock.now += 35000;
  interval.at = h.clock.now + interval.interval;
  interval.callback();
  assert.equal(h.state('campaign').state, 'loading');
  transfer.resolve({ ok: true, arrayBuffer: async () => h.data.bodies.get('campaign').buffer });
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.copied.length, 1);
});

test('thirty responsive seconds without progress fail a stalled transfer and explicit Retry works', async () => {
  const transfer = deferred();
  const h = harness({ route: (request, next) => request.path.startsWith('/packs/') ? transfer.promise : next() });
  h.request('campaign');
  await flush();
  const transferSignal = h.requests.find(request => request.path.startsWith('/packs/')).signal;
  // A real Fetch rejects when aborted. Keep that behavior while its headers stall.
  transferSignal.addEventListener('abort', () => transfer.reject(transferSignal.reason), { once: true });
  await h.clock.advance(29999);
  assert.equal(h.state('campaign').state, 'loading');
  await h.clock.advance(1);
  assert.equal(transferSignal.aborted, true);
  assert.equal(h.state('campaign').state, 'failed');
  assert.match(h.state('campaign').error, /stopped making progress/);
  h.setRoute(null);
  h.request('campaign');
  await flush();
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.count('/release_manifest.json'), 1);
});

test('the pack deadline also bounds waiting for the engine filesystem', async () => {
  const h = harness({ filesystemReady: false });
  h.request('campaign');
  await flush();
  assert.equal(h.state('campaign').state, 'verified');
  await h.clock.advance(119999);
  assert.equal(h.state('campaign').state, 'verified');
  await h.clock.advance(1);
  assert.equal(h.state('campaign').state, 'failed');
  assert.match(h.state('campaign').error, /filesystem/);
  h.api.filesystemReady();
  await flush();
  assert.equal(h.copied.length, 0);
});

for (const [label, data, error] of [
  ['page/release identity', fixture((_manifest, release) => { release.build_id = 'other-release'; }), /Page\/release identity mismatch/],
  ['runtime release identity', fixture(manifest => { manifest.release_id = 'other-release'; }), /Runtime manifest release mismatch/],
  ['pack inventory', fixture((_manifest, release) => { release.artifacts[0].decoded_bytes += 1; }), /Pack release-inventory mismatch/],
  ['external origin', fixture(manifest => { manifest.packs.campaign.url = 'https://elsewhere.invalid/packs/campaign.pck'; }), /External pack origin rejected/],
]) {
  test(`${label} validation still rejects unsafe metadata before any pack fetch`, async () => {
    const h = harness({ data });
    h.request('campaign');
    await flush();
    assert.equal(h.state('campaign').state, 'failed');
    assert.match(h.state('campaign').error, error);
    assert.equal(h.requests.filter(request => request.path.startsWith('/packs/')).length, 0);
    assert.equal(h.copied.length, 0);
    assert.equal(h.clock.timers.size, 0);
  });
}

test('runtime metadata hash mismatch fails, and corrected metadata can be retried', async () => {
  const data = fixture();
  data.release.runtime_pack_manifest.sha256 = '0'.repeat(64);
  const h = harness({ data });
  h.request('campaign');
  await flush();
  assert.equal(h.state('campaign').state, 'failed');
  assert.match(h.state('campaign').error, /Runtime manifest hash mismatch/);
  assert.equal(h.copied.length, 0);
  data.release.runtime_pack_manifest.sha256 = digest(data.bytes);
  h.request('campaign');
  await flush();
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.count('/release_manifest.json'), 3);
});

test('HTTP metadata failure is immediate and does not poison a subsequent attempt', async () => {
  const h = harness({ route: (request, next) => request.path === '/runtime_pack_manifest.json' ? { ok: false, status: 503 } : next() });
  h.request('campaign');
  await flush();
  assert.equal(h.state('campaign').state, 'failed');
  assert.match(h.state('campaign').error, /runtime pack manifest HTTP 503/);
  h.setRoute(null);
  h.request('campaign');
  await flush();
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.count('/release_manifest.json'), 2);
});

test('global bootstrap shutdown aborts shared metadata and blocks new pack requests', async () => {
  const headers = deferred();
  const h = harness({ route: () => headers.promise });
  h.request('campaign');
  const signal = h.api.metadataSignal();
  h.api.shutdown();
  await flush();
  assert.equal(signal.aborted, true);
  assert.equal(h.state('campaign').state, 'failed');
  assert.match(h.state('campaign').error, /Game startup stopped/);
  assert.equal(h.request('opening_materials'), false);
  assert.equal(h.copied.length, 0);
  assert.equal(h.clock.timers.size, 0);
});

async function queuedOpening() {
  const wire = encode('AOZ1:delayed_pack');
  const data = fixture((_, release) => {
    Object.assign(release.artifacts[0], { delivery: 'AOZ1', wire_bytes: wire.length, wire_sha256: digest(wire) });
    const helper = { path: 'helper.bin', bytes: 1, sha256: digest([1]) };
    release.artifacts.push(helper);
    release.delivery = { format: 'AOZ1', decoder: helper, basis: helper, poster: helper };
  });
  const native = data.bodies.get('campaign').buffer;
  const restore = deferred();
  let record;
  const h = harness({ data, remote: true, decode(_wire, size, root, signal, blocks, remote, progress) {
    if (!remote) return native; // Retry uses the ordinary authenticated transfer path.
    assert.equal(remote.bytes, wire.length);
    record = progress;
    signal.addEventListener('abort', () => restore.reject(signal.reason), { once: true });
    progress(0);
    return restore.promise;
  }, route: (req, next) => req.path === '/packs/campaign.pck' ? new Response(wire) : next() });
  h.api.bootstrap('campaign');
  await flush();
  assert.equal(typeof record, 'function');
  return { h, record, wire, native, restore };
}

test('a complete wire can queue for expansion and restore intervals without a false transfer timeout', async () => {
  const { h, record, wire, native, restore } = await queuedOpening();
  record(wire.length);
  await h.clock.advance(70000);
  assert.equal(h.state('campaign').progress, 0.9);
  record(wire.length, 1);
  await h.clock.advance(70000);
  assert.equal(h.state('campaign').received_bytes, wire.length);
  assert.equal(h.state('campaign').restored_bytes, 1);
  assert.ok(h.state('campaign').progress > 0.9);
  record(wire.length, native.byteLength);
  assert.ok(h.state('campaign').progress < 0.95);
  assert.equal(h.state('campaign').state, 'loading');
  assert.equal(h.copied.length, 0);
  restore.resolve(native);
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.copied.length, 1);
});

for (const [stage, timeout, message] of [
  ['transfer', 30000, /stopped making progress/],
  ['expansion', 120000, /stopped unpacking/],
]) {
  test('a stalled worker ' + stage + ' still times out and allows Retry', async () => {
    const { h, record, wire } = await queuedOpening();
    const size = stage === 'transfer' ? wire.length - 1 : wire.length;
    record(size);
    await h.clock.advance(timeout / 2);
    record(size); // An identical notification is not new work.
    await h.clock.advance(timeout / 2 - 1);
    assert.equal(h.state('campaign').state, 'loading');
    await h.clock.advance(1);
    assert.equal(h.state('campaign').state, 'failed');
    assert.match(h.state('campaign').error, message);
    h.request('campaign');
    record(wire.length, 1); // Old worker message after cancellation.
    await h.api.operation('campaign').promise;
    assert.equal(h.state('campaign').state, 'preloaded');
    assert.equal(h.copied.length, 1);
  });
}

function transferWorker(assist, hashBody = digestBuffer, pauseInterval = null) {
  const replies = [], inflight = new Map(), starts = [], policies = [];
  const bytes = new Uint8Array(25), header = new DataView(bytes.buffer);
  for (const [offset, value] of [[0, 0x315a4f41], [4, 1], [12, 1], [16, 1]]) header.setUint32(offset, value, true);
  bytes[24] = 91;
  // The decoder and its basis each have one block. Optionally deliver the
  // remote pack as two independent one-byte intervals.
  const pack = pauseInterval ? new Uint8Array(34) : bytes;
  if (pauseInterval) {
    pack.set(bytes);
    pack.set(bytes.subarray(16), 25);
    const view = new DataView(pack.buffer);
    view.setUint32(4, 2, true);
    view.setUint32(12, 2, true);
  }
  const spec = { bytes: 25, sha256: digest(bytes), decoded_bytes: 1, decoded_sha256: digest([91]) };
  const codec = { decoder: { ...spec, href: 'decoder' }, basis: { ...spec, href: 'basis' } };
  const self = { postMessage: reply => replies.push(reply) };
  const response = () => ({ ok: true, arrayBuffer: async () => bytes.slice().buffer });
  const fetch = async (key, { signal, cache, priority }) => {
    if (key === 'decoder' || key === 'basis') return assist ? assist(key, response, signal) : response();
    starts.push(key);
    policies.push([key, cache, priority]);
    const request = deferred();
    inflight.set(key, request);
    signal.addEventListener('abort', () => request.reject(signal.reason), { once: true });
    await request.promise;
    return { ok: true, arrayBuffer: async () => pack.slice().buffer };
  };
  const memory = { buffer: new ArrayBuffer(65536) };
  // Exercise the real bounds checks and worker queue. Only the codec's
  // one-byte block operation stands in for native decompression here.
  let restoreCount = 0;
  const dictionaryReads = [];
  const api = { memory, heap: () => 32, restore: (out, size, input, span, dictionary, used) => {
    const view = new Uint8Array(memory.buffer);
    if (used) dictionaryReads.push([...view.subarray(dictionary, dictionary + used)]);
    restoreCount++;
    view[out] = view[input + 24];
    return 1;
  } };
  const worker = sourceBetween('      function deliveryWorker() {', '      let delivery = null');
  vm.runInNewContext(worker + '\ndeliveryWorker();', {
    self, AbortController, fetch, clearTimeout,
    setTimeout: (fn, ms) => pauseInterval && ms === 0 ? pauseInterval(fn) : setTimeout(fn, ms),
    crypto: { subtle: { digest: async (_, body) => hashBody(body) } },
    WebAssembly: { instantiate: async () => ({ instance: { exports: api } }) },
  });
  const send = data => self.onmessage({ data });
  const blocks = pauseInterval ? [1, 1] : [1];
  const start = (job, changes = {}) => send({ job, codec, size: blocks.length, root: false, blocks,
    remote: { url: job, limit: 2, bytes: pack.length, sha256: digest(pack),
      nativeHash: digest(blocks.map(() => 91)), ...changes } });
  const finish = async job => { inflight.get(job).resolve(); await flush(); };
  return { starts, policies, start, finish, abort: job => send({ job, cancel: true }),
    filesystem: (ownsBuffers = false) => send({ filesystemReady: true, ownsBuffers }),
    started: () => send({ engineStarted: true }), restores: () => restoreCount,
    dictionaryReads, memory, replies,
    root: (job, value = 91) => {
      const copy = bytes.slice();
      copy[24] = value;
      send({ job, codec, size: 1, root: true, body: copy.buffer });
    },
    results: () => replies.filter(reply => reply.progress === undefined) };
}

test('prefetches the basis once but does not expand it across the engine peak', async () => {
  const helpers = [];
  const w = transferWorker((key, respond) => { helpers.push(key); return respond(); });
  for (const id of [1, 2]) w.start(id, { waitForEngine: true });
  await flush();
  await w.finish(1);
  await w.finish(2);
  assert.deepEqual(helpers, ['decoder', 'basis']);
  assert.equal(w.restores(), 0);
  w.root(3);
  await flush();
  assert.equal(w.restores(), 1);
  assert.deepEqual(w.results().map(r => r.job), [3]);
  w.started();
  await flush();
  assert.equal(w.restores(), 4);
  assert.deepEqual(w.results().map(r => r.job), [3, 1, 2]);
  assert.deepEqual(helpers, ['decoder', 'basis']);
});

test('a cold pack overlaps its verified decoder and basis while yielding to the engine', async () => {
  const helpers = [];
  const w = transferWorker((key, respond) => { helpers.push(key); return respond(); });
  w.start(1, { district: true, yieldToEngine: true, deferWrite: true });
  w.start(2, { yieldToEngine: true });
  await flush();
  assert.deepEqual(helpers, ['decoder', 'basis']);
  assert.deepEqual(w.policies, [[1, 'no-store', 'low']]);
  assert.deepEqual(w.results(), []);
  w.root(3);
  await flush();
  assert.deepEqual(w.policies[1], [2, 'force-cache', 'auto']);
  await w.finish(2);
  await w.finish(1);
  assert.deepEqual(helpers, ['decoder', 'basis']);
  assert.deepEqual(w.results().map(r => r.job), [3, 2, 1]);
});

test('the root can finish during a stalled shared basis download, including cancellation', async () => {
  const hold = deferred(), helpers = [];
  const w = transferWorker(async (key, response) => {
    helpers.push(key);
    if (key === 'basis') await hold.promise;
    return response();
  });
  w.start(1);
  w.start(2);
  await w.finish(1);
  await w.finish(2);
  w.root(3);
  await flush();
  assert.deepEqual(helpers, ['decoder', 'basis']);
  assert.deepEqual(w.results().map(r => r.job), [3]);
  w.abort(1);
  hold.resolve();
  await flush();
  assert.deepEqual(w.results().map(r => r.job), [3, 2]);
  assert.equal(new Uint8Array(w.results()[1].result)[0], 91);
});

test('the basis stays in the decoder across a root read during its digest', async () => {
  const digesting = deferred(), resume = deferred();
  let native = 0;
  const w = transferWorker(null, async body => {
    const snapshot = digestBuffer(body);
    if (body.byteLength === 1 && ++native === 1) {
      digesting.resolve(body);
      await resume.promise;
    }
    return snapshot;
  });
  w.start(1);
  await w.finish(1);
  const bytes = await digesting.promise;
  w.root(2, 68);
  await flush();
  assert.deepEqual(w.results().map(reply => reply.job), [2]);
  assert.equal(new Uint8Array(w.results()[0].result)[0], 68);
  assert.ok(ArrayBuffer.isView(bytes) && bytes.buffer === w.memory.buffer);
  assert.equal(bytes[0], 91);
  // Simulate a grow. No stale view may be used to install the dictionary.
  w.memory.buffer = structuredClone(w.memory.buffer, { transfer: [w.memory.buffer] });
  resume.resolve();
  await flush();
  assert.deepEqual(w.results().map(reply => reply.job), [2, 1]);
  assert.deepEqual(w.dictionaryReads, [[91]]);
});

test('an invalid basis digest frees the reservation without exposing bytes before Retry', async () => {
  let native = 0;
  const w = transferWorker(null, body => {
    if (body.byteLength === 1 && ++native === 1) return digestBuffer([87]);
    return digestBuffer(body);
  });
  w.start(1);
  await w.finish(1);
  assert.match(w.results()[0].error, /Shared array identity mismatch/);
  assert.deepEqual(w.dictionaryReads, []);
  w.start(2);
  await w.finish(2);
  assert.equal(new Uint8Array(w.results()[1].result)[0], 91);
  assert.deepEqual(w.dictionaryReads, [[91]]);
});

test('a failed basis does not poison retries or download the decoder again', async () => {
  let tries = 0, decoders = 0;
  const w = transferWorker((key, response) => {
    if (key === 'decoder') decoders++;
    if (key === 'basis' && ++tries === 1) return { ok: false, status: 503 };
    return response();
  });
  w.start(1);
  await w.finish(1);
  assert.match(w.results()[0].error, /helper HTTP 503/);
  w.start(2);
  await w.finish(2);
  assert.equal(new Uint8Array(w.results()[1].result)[0], 91);
  assert.deepEqual([decoders, tries], [1, 2]);
});

test('a cold transfer gives the root priority and releases slots even when the district is cancelled', async () => {
  const w = transferWorker();
  for (const id of [1, 2, 3, 4]) w.start(id, { limit: 3, yieldToEngine: true, district: id === 1 });
  assert.deepEqual(w.starts, [1]);
  w.root(9);
  await flush();
  assert.deepEqual(w.starts, [1, 2]);
  assert.deepEqual(w.results().map(r => r.job), [9]);
  w.abort(1);
  await flush();
  assert.deepEqual(w.starts, [1, 2, 3, 4]);
  for (const id of [2, 3, 4]) await w.finish(id);
  assert.deepEqual(w.results().map(r => r.job), [9, 2, 3, 4]);
});

test('the engine peak only reserves one district-sized transfer and releases actors at startup', async () => {
  const w = transferWorker();
  const MiB = 1048576;
  w.start(1, { waitForEngine: true, district: true, bytes: 17 * MiB });
  w.start(2, { waitForEngine: true, bytes: 5 * MiB });
  w.start(3, { waitForEngine: true, bytes: 2 * MiB });
  w.root(9);
  await flush();
  assert.deepEqual(w.results().map(reply => reply.job), [9]);
  assert.deepEqual(w.starts, [1]);
  w.abort(3);
  w.started();
  assert.deepEqual(w.starts, [1, 2]);
  w.abort(1);
  w.abort(2);
  await flush();
  assert.deepEqual(w.results().map(reply => reply.job), [9]);
});

test('filesystem handoff frees one small transfer while all native assets still wait for startup', async () => {
  const w = transferWorker();
  const MiB = 1048576;
  const trial = { limit: 3, waitForEngine: true };
  w.start(1, { ...trial, district: true, bytes: 17 * MiB });
  w.start(2, { ...trial, bytes: 6 * MiB });
  w.start(3, trial);
  w.root(9);
  await flush();
  assert.deepEqual(w.starts, [1]);
  const before = w.restores();
  w.filesystem();
  w.filesystem();
  assert.deepEqual(w.starts, [1, 2]);
  w.abort(2);
  await flush();
  assert.deepEqual(w.starts, [1, 2, 3]);
  await w.finish(3);
  assert.equal(w.restores(), before);
  assert.deepEqual(w.results().map(reply => reply.job), [9]);
  w.started();
  w.abort(1);
  await flush();
  assert.deepEqual(w.results().map(reply => reply.job), [9, 3]);
});

test('filesystem handoff cannot overlap another district or an oversized actor with the reserved transfer', async () => {
  for (const extra of [{ district: true }, { bytes: 6 * 1048576 + 1 }]) {
    const w = transferWorker();
    w.start(1, { waitForEngine: true, district: true });
    w.start(2, { waitForEngine: true, ...extra });
    w.filesystem();
    assert.deepEqual(w.starts, [1]);
    w.started();
    assert.deepEqual(w.starts, [1, 2]);
    w.abort(1);
    w.abort(2);
    await flush();
  }
});

test('a multi-interval opening yields to the next transfer and cancels without a partial result', async () => {
  const paused = deferred();
  const w = transferWorker(null, digestBuffer, resume => paused.resolve(resume));
  w.started();
  w.start(1, { district: true });
  w.start(2);
  await w.finish(1);
  const resume = await paused.promise;
  assert.deepEqual(w.replies.filter(r => r.job === 1).map(r => [r.progress, r.restored]),
    [[0, undefined], [34, undefined], [34, 1]]);
  assert.equal(w.restores(), 2); // Basis and the first interval.
  await w.finish(2);
  w.abort(1);
  assert.deepEqual(w.results(), []);
  resume();
  await flush();
  assert.deepEqual(w.results().map(reply => reply.job), [2]);
  assert.deepEqual([...new Uint8Array(w.results()[0].result)], [91, 91]);
  assert.equal(w.restores(), 4);
});

test('a pending native hash holds the decoder but yields its wire budget', async () => {
  const hold = deferred(), verifying = deferred();
  let native = 0;
  const w = transferWorker(null, async bytes => {
    // The first native digest is the shared basis, the next is the first pack.
    if (bytes.byteLength === 1 && ++native === 2) {
      verifying.resolve();
      await hold.promise;
    }
    return digestBuffer(bytes);
  });
  w.started();
  w.start(1);
  w.start(2, { bytes: 30 * 1048576 });
  w.start(3);
  assert.deepEqual(w.starts, [1]);
  await w.finish(1);
  await verifying.promise;
  assert.deepEqual(w.starts, [1, 2]);
  w.abort(2);
  await flush();
  await w.finish(3);
  assert.equal(w.restores(), 2);
  assert.deepEqual(w.results(), []);
  hold.resolve();
  await flush();
  assert.deepEqual(w.results().map(reply => reply.job), [1, 3]);
  assert.equal(w.restores(), 3);
});

test('an oversized first pack runs alone and cancelling it unblocks the next request', async () => {
  const w = transferWorker();
  w.start(1, { waitForEngine: true, bytes: 21 * 1048576 });
  w.start(2, { waitForEngine: true });
  assert.deepEqual(w.starts, [1]);
  w.abort(1);
  await flush();
  assert.deepEqual(w.starts, [1, 2]);
  await w.finish(2);
  assert.deepEqual(w.results(), []);
  w.started();
  await flush();
  assert.deepEqual(w.results().map(reply => reply.job), [2]);
});

test('a replacement worker without a root message still drains the queue', async () => {
  const w = transferWorker();
  for (const id of [1, 2]) w.start(id, { yieldToEngine: true });
  await w.finish(1);
  await new Promise(resolve => setImmediate(resolve));
  assert.deepEqual(w.starts, [1, 2]);
  await w.finish(2);
  assert.deepEqual(w.results().map(r => r.job), [1, 2]);
});

test('a fresh phone has two opening transfers, never stalls root, and never revives cancelled work', async () => {
  const w = transferWorker();
  [1, 2, 3, 4].forEach(id => w.start(id));
  assert.deepEqual(w.starts, [1, 2]);
  w.abort(3);
  w.root(5);
  await flush();
  assert.deepEqual(w.results().map(r => r.job), [5]);
  w.abort(1);
  await flush();
  assert.deepEqual(w.starts, [1, 2, 4]);
  await w.finish(4);
  await w.finish(2);
  assert.deepEqual(w.results().map(r => [r.job, new Uint8Array(r.result)[0]]), [[5, 91], [4, 91], [2, 91]]);
});

test('the worker rejects corrupt wire or native identity independently and the next job succeeds', async () => {
  const w = transferWorker();
  w.start(1, { sha256: '0'.repeat(64) });
  w.start(2, { nativeHash: '0'.repeat(64) });
  w.start(3);
  for (const job of [1, 2, 3]) await w.finish(job);
  const [wire, native, success] = w.results();
  assert.match(wire.error, /transport identity mismatch/);
  assert.match(native.error, /pack identity mismatch/);
  assert.equal(new Uint8Array(success.result)[0], 91);
});

function libraryCache(write = null) {
  const wire = encode('AOZ1:compressed');
  const data = fixture((_, release) => {
    Object.assign(release.artifacts[0], { delivery: 'AOZ1', wire_bytes: wire.length, wire_sha256: digest(wire) });
    const helper = { path: 'helper.bin', bytes: 1, sha256: digest([1]) };
    release.artifacts.push(helper);
    release.delivery = { format: 'AOZ1', decoder: helper, basis: helper, poster: helper };
  });
  let stored, key, restores = 0;
  const cache = {
    put: async (url, response) => {
      assert.equal(new URL(url).searchParams.get('cache_aoz1'), digest(wire));
      key = url;
      stored = await response.arrayBuffer();
      if (write) await write.promise;
    },
    match: async url => (stored && url === key) ? new Response(stored) : undefined,
    delete: async url => { if (key === url) stored = null; },
  };
  const h = harness({ data, cache: { open: async () => cache },
    decode: async bytes => {
      restores++;
      assert.equal(digest(bytes), digest(wire));
      return data.bodies.get('campaign').buffer;
    },
    route: (req, next) => req.path === '/packs/campaign.pck' ? new Response(wire) : next(),
  });
  return { h, wire, stored: () => stored, restores: () => restores };
}

test('a library fill stores only the authenticated archive and demand restores without redownloading', async () => {
  const c = libraryCache(), h = c.h;
  h.fill('campaign');
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'cached');
  assert.equal(digest(c.stored()), digest(c.wire));
  assert.equal(h.copied.length, 0);
  assert.equal(c.restores(), 0);
  h.request('campaign');
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.count('/packs/campaign.pck'), 1);
  assert.equal(c.restores(), 1);
  assert.equal(digest(h.copied[0].bytes), h.data.manifest.packs.campaign.sha256);
});

test('a road can promote a library download while the archive write is in flight', async () => {
  const pending = deferred(), c = libraryCache(pending), h = c.h;
  h.fill('campaign');
  const job = h.api.operation('campaign');
  for (let i = 0; i < 8 && !c.stored(); i++) await flush();
  assert.ok(c.stored());
  h.request('campaign');
  assert.equal(h.api.operation('campaign'), job);
  await h.clock.advance(501);
  await job.promise;
  pending.resolve();
  await flush();
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.copied.length, 1);
  assert.equal(h.count('/packs/campaign.pck'), 1);
});

test('a bad archive is evicted before decode and retry obtains fresh network bytes', async () => {
  const c = libraryCache(), h = c.h;
  h.fill('campaign');
  await h.api.operation('campaign').promise;
  new Uint8Array(c.stored())[0] ^= 1;
  h.request('campaign');
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'failed');
  assert.equal(c.restores(), 0);
  assert.equal(c.stored(), null);
  h.request('campaign');
  await h.api.operation('campaign').promise;
  assert.equal(h.state('campaign').state, 'preloaded');
  assert.equal(h.count('/packs/campaign.pck'), 2);
});

test('only a confirmed fresh queued download can skip a redundant HTTP write after engine ownership arrives', async () => {
  for (const [owns, eligible] of [[true, true], [true, false], [false, true]]) {
    const w = transferWorker();
    w.start(1, { district: true, yieldToEngine: true, waitForEngine: true, deferIfOwned: true });
    w.start(2, { yieldToEngine: true, waitForEngine: true, deferIfOwned: eligible });
    w.root(3);
    await flush();
    assert.deepEqual(w.policies, [[1, 'force-cache', 'low']]);
    w.filesystem(owns);
    await flush();
    assert.deepEqual(w.policies[1], [2, owns && eligible ? 'no-store' : 'force-cache', 'auto']);
    await w.finish(1);
    await w.finish(2);
    assert.equal(w.restores(), 1);
    w.started();
    await flush();
    assert.deepEqual(w.results().map(reply => reply.job), [3, 1, 2]);
    assert.ok(w.results().every(reply => !reply.error));
  }
});

function storageProbe() {
  const source = sourceBetween('      let saveConfirmation = 0;', '      function setBootState(');
  const window = {}, due = new Map(), reads = [], messages = [];
  const content = new Uint8Array([7, 9, 3]);
  let now = 0;
  vm.runInNewContext(source, {
    window, performance: { now: () => now },
    setTimeout(fn, ms) { const id = {}; due.set(id, [now + ms, fn]); return id; },
    clearTimeout(id) { due.delete(id); },
    indexedDB: {
      open(path) {
        assert.equal(path, '/userfs');
        const request = {};
        reads.push(request);
        return request;
      },
    },
    crypto: { subtle: { digest: async (algorithm, bytes) => {
      assert.equal(algorithm, 'SHA-256');
      return digestBuffer(bytes);
    } } },
  });
  const flush = () => new Promise(resolve => setImmediate(resolve));
  const advance = async ms => {
    now += ms;
    for (const [id, [when, fn]] of [...due]) {
      if (when <= now && due.delete(id)) fn();
    }
    await flush();
  };
  const respond = async (request, bytes = content) => {
    const lookup = {};
    const tx = { objectStore() { return { get() { return lookup; } }; } };
    request.result = { close() {}, objectStoreNames: { contains: name => name === 'FILE_DATA' }, transaction: () => tx };
    request.onsuccess();
    lookup.onsuccess?.({ target: { result: { contents: bytes } } });
    tx.oncomplete?.();
    await flush();
  };
  const confirm = generation => window.__ashenOathSaveDurability.confirm(
    JSON.stringify({ '/userfs/resume': digest(content) }), generation, text => messages.push(JSON.parse(text)));
  return { confirm, reads, advance, respond, messages, due };
}

test('storage confirmation starts after Godot gives the browser its first turn', async () => {
  const s = storageProbe();
  const first = s.confirm(4), last = s.confirm(5);
  // A long Web frame held the original read and its timeout for 38.66 seconds.
  assert.equal(s.reads.length, 0);
  await s.advance(38660);
  assert.equal(s.reads.length, 1);
  await s.respond(s.reads[0]);
  await Promise.all([first, last]);
  assert.deepEqual(s.messages, [{ generation: 5, ok: true }]);
  assert.equal(s.due.size, 0);
});

test('a save mismatch stays pending until the matching bytes are readable', async () => {
  const s = storageProbe();
  const result = s.confirm(11);
  await s.advance(0);
  await s.respond(s.reads[0], new Uint8Array([0]));
  assert.deepEqual(s.messages, []);
  await s.advance(250);
  await s.respond(s.reads[1]);
  await result;
  assert.deepEqual(s.messages, [{ generation: 11, ok: true }]);
});

test('an unresponsive storage backend still expires and late reads cannot acknowledge a save', async () => {
  const s = storageProbe();
  const result = s.confirm(6);
  await s.advance(0);
  for (let i = 0; i < 8; i++) {
    await s.advance(2500);
    await s.advance(250);
  }
  await result;
  assert.deepEqual(s.messages, [{ generation: 6, ok: false, error: 'Browser storage did not respond.' }]);
  for (const read of s.reads) await s.respond(read);
  assert.equal(s.messages.length, 1);
  assert.equal(s.due.size, 0);
});

for (const unblock of [true, false]) {
  test('WebGL startup cannot consume the metadata deadline, recovery=' + unblock, async () => {
    const meta = deferred();
    const h = harness({ filesystemReady: false, route: (req, next) =>
      req.path === '/release_manifest.json' ? meta.promise : next() });
    let runs = 0;
    class Engine {
      static getMissingFeatures() {
        // The browser cannot dispatch network callbacks in this call.
        h.clock.now += 19108;
        return [];
      }
      init() { return Promise.resolve(); }
      start() { runs++; }
      copyToFS(path, bytes) { h.copied.push({ path, bytes }); }
      requestQuit() {}
    }
    const old = observe(h.api.manifest());
    const signal = h.api.metadataSignal();
    await h.clock.advance(400);
    const starting = h.startEngine(Engine);
    await h.clock.advance(1);
    assert.equal(signal.aborted, false);
    assert.equal(old.state, 'pending');
    if (unblock) {
      meta.resolve({ ok: true, json: async () => h.data.release });
      await starting;
      assert.equal(old.state, 'fulfilled');
      assert.equal(runs, 1);
      assert.equal(h.copied.length, 1);
      assert.equal(h.count('/release_manifest.json'), 1);
      await h.clock.advance(30000);
      assert.equal(signal.aborted, false);
    } else {
      await h.clock.advance(10490);
      assert.equal(signal.aborted, false);
      await h.clock.advance(1);
      assert.equal(signal.aborted, true, 'a slow probe has at most one bounded allowance');
      assert.equal(old.state, 'rejected');
      await starting;
      assert.equal(runs, 0);
      assert.equal(h.copied.length, 0);
    }
  });
}
