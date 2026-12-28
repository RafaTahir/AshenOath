import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { gzipSync } from 'node:zlib';
import { runInNewContext } from 'node:vm';

const cache = readFileSync(new URL('./web_opening_programs.js', import.meta.url), 'utf8');
const data = gzipSync(JSON.stringify([['frag', 'vert'], [[0], [1]], [[0, 1], [0, 1]]])).toString('base64');

async function load({ available = true, valid = true, touch = false, count = 2, stages, memory, cores, clock } = {}) {
  const programs = [], shaders = [];
  const gl = {
    FRAGMENT_SHADER: 1, VERTEX_SHADER: 2, LINK_STATUS: 3,
    isContextLost() { return false; },
    getExtension(name) { return available && name === 'KHR_parallel_shader_compile' ? {} : null; },
    createShader(type) { const s = { type }; shaders.push(s); return s; },
    shaderSource(s, text) { s.text = text; },
    compileShader(s) { s.compiled = true; },
    createProgram() { const p = { attached: [] }; programs.push(p); return p; },
    attachShader(p, s) { p.attached.push(s); },
    linkProgram(p) { p.linked = p.attached.map(s => s.text); },
    detachShader(p, s) { p.attached.splice(p.attached.indexOf(s), 1); },
    deleteShader(s) { s.deleted = true; },
    deleteProgram(p) { p.deleted = true; },
    getProgramParameter(p, key) { return key === this.LINK_STATUS && valid; },
    flush() {},
  };
  const events = {};
  const window = { __ashenOathBoot: {}, __ashenOathTouchBrowser: touch,
    addEventListener(type, cb) { events[type] = cb; },
    removeEventListener(type, cb) { if (events[type] === cb) delete events[type]; } };
  const world = {
    window, navigator: { deviceMemory: memory, hardwareConcurrency: cores }, DecompressionStream, Blob, Response, atob, performance, setTimeout() {}, clearTimeout() {}, ...clock,
  };
  const seed = stages ? gzipSync(JSON.stringify(stages)).toString('base64') : count === 2 ? data : gzipSync(JSON.stringify([
    ['frag', 'vert'], [[0], [1]], Array.from({ length: count }, () => [0, 1]),
  ])).toString('base64');
  runInNewContext(cache.replace('ASHEN_PROGRAM_DATA', seed), world);
  const q = world.__ashenOpeningPrograms;
  await q.begin({ getContext: () => gl, addEventListener() {} }, gl.shaderSource);
  function use(f = 'frag', v = 'vert', ready = true) {
    const p = {}, a = {}, b = {};
    q.source(gl, a, f);
    q.source(gl, b, v);
    q.compiled(a);
    if (ready) q.compiled(b);
    q.attach(p, a);
    q.attach(p, b);
    return { p, a, b };
  }
  return { q, programs, shaders, use, gl, world, events };
}

test('exact pairs transfer one executable at a time, with the engine shaders attached', async () => {
  const { q, programs, shaders, use, gl } = await load();
  assert.ok(shaders.every(s => s.deleted && s.compiled));
  assert.equal(shaders.length, 2);
  const { p, a, b } = use();
  const first = q.take(gl, p);
  assert.deepEqual(first.linked, ['frag', 'vert']);
  assert.deepEqual(first.attached, [a, b]);
  assert.equal(q.take(gl, p), undefined);
  const second = q.take(gl, use().p);
  assert.ok(second && second !== first);
  assert.equal(q.take(gl, use().p), undefined);
  q.clear();
  assert.ok(programs.every(p => !p.deleted));
});

test('stage text retires once its last queued or submitted executable is taken', async () => {
  const ids = new Set();
  class Tracked extends Map {
    set(code, id) {
      if (typeof id === 'number') ids.add(code);
      return super.set(code, id);
    }
    delete(code) {
      ids.delete(code);
      return super.delete(code);
    }
  }
  // A shared vertex crosses the seven-program boundary. A later duplicate
  // of the pair must still match, even after every early program is used.
  const stages = [
    ['frag', 'vert', 'early', 'late'], [[0], [1], [2], [3]],
    [[2, 1], ...Array.from({ length: 6 }, () => [0, 1]), [0, 1], [3, 1]],
  ];
  const { q, use, gl } = await load({ stages, cores: 4, clock: { Map: Tracked } });
  assert.equal(ids.size, 3);
  assert.equal(q.take(gl, use('early ').p), undefined);
  assert.ok(q.take(gl, use('early').p));
  assert.deepEqual([...ids].sort(), ['frag', 'vert']);
  for (let i = 0; i < 6; i++) assert.ok(q.take(gl, use().p));
  assert.deepEqual([...ids].sort(), ['frag', 'vert']);
  q.scene();
  assert.ok(q.take(gl, use().p));
  assert.deepEqual([...ids].sort(), ['late', 'vert']);
  assert.ok(q.take(gl, use('late').p));
  assert.equal(ids.size, 0);
  assert.equal(q.take(gl, use('late').p), undefined);
  q.clear();
});

test('other contexts, different text, transform feedback, relink and uncompiled shaders miss', async () => {
  const { q, programs, use, gl } = await load();
  assert.equal(q.take({}, use().p), undefined);
  assert.equal(q.take(gl, use('frag ').p), undefined);
  assert.equal(q.take(gl, use('vert', 'frag').p), undefined);
  assert.equal(q.take(gl, use('frag', 'vert', false).p), undefined);
  const { p, a } = use();
  q.source(gl, a, 'changed');
  assert.equal(q.take(gl, p), undefined);
  const other = use();
  q.exclude(other.p);
  assert.equal(q.take(gl, other.p), undefined);
  q.clear();
  assert.ok(programs.every(p => p.deleted));
});

test('GL work is split across startup boundaries and cancellation discards unused programs', async () => {
  const { q, programs, events } = await load({ count: 134 });
  assert.equal(programs.length, 18);
  q.engine();
  q.scene();
  q.scene();
  assert.equal(programs.length, 89);
  const advance = state => events['ashen-oath-opening-progress']({ detail: { state } });
  advance('preparing');
  assert.equal(programs.length, 91);
  advance('services');
  advance('services');
  assert.equal(programs.length, 101);
  advance('resources');
  assert.equal(programs.length, 126);
  advance('building');
  assert.equal(programs.length, 134);
  events.pagehide();
  assert.ok(programs.every(p => p.deleted));
  assert.equal(events['ashen-oath-opening-progress'], undefined);
  const other = await load({ count: 134 });
  other.q.scene();
  const progress = other.events['ashen-oath-opening-progress'];
  progress({ detail: { state: 'failed' } });
  progress({ detail: { state: 'building' } });
  assert.equal(other.programs.length, 89);
  assert.ok(other.programs.every(p => p.deleted));
});

test('menu without a selection stops advancing and can release without a world request', async () => {
  const { q, programs, events, world } = await load({ count: 134 });
  q.engine();
  q.scene();
  let onIdle;
  world.setTimeout = callback => { onIdle = callback; };
  events['ashen-oath-menu-ready']();
  assert.equal(programs.length, 89);
  onIdle();
  assert.equal(world.__ashenOpeningPrograms, null);
  assert.ok(programs.every(p => p.deleted));
});

function fakeClock() {
  let now = 0;
  const scheduled = new Map();
  return {
    performance: { now: () => now },
    setTimeout(callback, delay) {
      const token = {};
      scheduled.set(token, { callback, due: now + delay });
      return token;
    },
    clearTimeout(token) { scheduled.delete(token); },
    advanceTo(ms) {
      now = ms;
      for (const [token, timer] of scheduled) {
        if (timer.due > now) continue;
        scheduled.delete(token);
        timer.callback();
      }
    },
  };
}

test('late construction keeps exact shaders through first view once, without a rolling deadline', async () => {
  const clock = fakeClock();
  const { q, use, programs, events, gl, world } = await load({ count: 141, clock });
  q.engine();
  q.scene();
  const building = () => events['ashen-oath-opening-progress']({ detail: { state: 'building' } });
  clock.advanceTo(88000);
  building();
  clock.advanceTo(90001);
  assert.equal(world.__ashenOpeningPrograms, q);
  assert.equal(programs.length, 141);
  clock.advanceTo(107000);
  building();
  const taken = q.take(gl, use().p);
  assert.ok(taken);
  clock.advanceTo(108000);
  assert.equal(world.__ashenOpeningPrograms, null);
  assert.equal(programs.filter(p => p.deleted).length, 140);
  assert.ok(!taken.deleted);
});

test('early construction, idle downloads and failed openings retain their original bounds', async () => {
  for (const state of ['building', 'downloading', 'failed', 'pagehide']) {
    const clock = fakeClock();
    const { q, events, programs, world } = await load({ count: 141, clock });
    q.engine();
    q.scene();
    const progress = value => events['ashen-oath-opening-progress']({ detail: { state: value } });
    if (state === 'building') progress(state);
    clock.advanceTo(88000);
    if (state === 'failed' || state === 'pagehide') {
      progress('building');
      if (state === 'failed') progress(state);
      else events.pagehide();
    } else {
      progress(state);
      clock.advanceTo(89999);
      assert.equal(world.__ashenOpeningPrograms, q);
      clock.advanceTo(90000);
    }
    assert.equal(world.__ashenOpeningPrograms, null);
    assert.ok(programs.every(p => p.deleted));
  }
});

test('construction resuming across the cutoff gets one bounded first view', async () => {
  const clock = fakeClock();
  const { q, use, gl, world, events } = await load({ count: 141, clock });
  q.engine();
  q.scene();
  const progress = value => events['ashen-oath-opening-progress']({ detail: { state: 'building', progress: value } });
  clock.advanceTo(54773);
  progress(0);
  clock.advanceTo(88889);
  progress(0.18);
  clock.advanceTo(90472);
  progress(0.20);
  clock.advanceTo(93623);
  progress(0.95);
  assert.equal(world.__ashenOpeningPrograms, q);
  assert.ok(q.take(gl, use().p));
  clock.advanceTo(108889);
  assert.equal(world.__ashenOpeningPrograms, null);
});

test('an unchanged or decreasing fraction cannot renew a stale construction', async () => {
  const clock = fakeClock();
  const { q, world, events } = await load({ count: 141, clock });
  q.engine();
  q.scene();
  const progress = value => events['ashen-oath-opening-progress']({ detail: { state: 'building', progress: value } });
  progress(0.5);
  clock.advanceTo(89000);
  progress(0.5);
  progress(0.4);
  clock.advanceTo(90000);
  assert.equal(world.__ashenOpeningPrograms, null);
});

test('resource setup near expiry protects the first view across a blocked Godot frame', async () => {
  const clock = fakeClock();
  const { q, use, gl, programs, world, events } = await load({ count: 141, clock });
  q.engine();
  q.scene();
  const report = events['ashen-oath-opening-progress'];
  const progress = state => report({ detail: { state } });
  // From the desktop trace, relative to shader startup. Resource setup
  // consumed an entire frame across the cutoff before building could report.
  clock.advanceTo(84268);
  progress('resources');
  clock.advanceTo(93000);
  progress('building');
  clock.advanceTo(100260);
  progress('first_view');
  const taken = q.take(gl, use().p);
  assert.ok(taken);
  clock.advanceTo(104268);
  assert.equal(world.__ashenOpeningPrograms, null);
  assert.equal(programs.filter(p => p.deleted).length, 140);
  assert.ok(!taken.deleted);
});

test('stale resource events cannot refresh the shader reservation', async () => {
  for (const first of ['resources', 'building']) {
    const clock = fakeClock();
    const { q, world, events, programs } = await load({ count: 141, clock });
    q.engine();
    q.scene();
    const progress = state => events['ashen-oath-opening-progress']({ detail: { state } });
    progress(first);
    clock.advanceTo(89000);
    progress('resources');
    clock.advanceTo(90000);
    assert.equal(world.__ashenOpeningPrograms, null);
    assert.ok(programs.every(p => p.deleted));
  }
});

test('a verified village handoff keeps the touch menu ready while the last actors arrive', async () => {
  const clock = fakeClock();
  const { q, use, gl, world, events } = await load({ count: 141, clock, touch: true });
  const packs = world.window.__ashenOathPreloadedPacks = { opening: { state: 'loading' }, actor_c12: { state: 'loading' } };
  q.engine();
  assert.ok(q.take(gl, use().p));
  assert.ok(q.take(gl, use().p));
  q.scene();
  clock.advanceTo(27600);
  events['ashen-oath-menu-ready']();
  clock.advanceTo(35100);
  packs.opening.state = 'preloaded';
  clock.advanceTo(55000);
  assert.equal(world.__ashenOpeningPrograms, q);
  events['ashen-oath-opening-progress']({ detail: { state: 'preparing' } });
  clock.advanceTo(68000);
  assert.ok(q.take(gl, use().p));
  q.clear();
});

test('the picker cannot keep unused shaders alive on a stalled, failed or completed queue', async () => {
  for (const end of ['loading', 'failed', 'finished', 'actors']) {
    const clock = fakeClock();
    const { q, events, programs, world } = await load({ count: 141, clock });
    const packs = world.window.__ashenOathPreloadedPacks = { opening: { state: 'loading' }, actor_c01: { state: 'loading' } };
    q.engine();
    q.scene();
    events['ashen-oath-menu-ready']();
    packs.opening.state = ['actors', 'finished'].includes(end) ? 'preloaded' : end;
    if (end === 'finished') packs.actor_c01.state = 'preloaded';
    clock.advanceTo(20000);
    if (end === 'actors') {
      assert.equal(world.__ashenOpeningPrograms, q);
      clock.advanceTo(37000);
      events['ashen-oath-menu-ready']();
      clock.advanceTo(40000);
    }
    assert.equal(world.__ashenOpeningPrograms, null);
    assert.ok(programs.every(p => p.deleted));
  }
});

test('a failed link is discarded and returned to the native compiler', async () => {
  const { q, programs, use, gl } = await load({ valid: false });
  assert.equal(q.take(gl, use().p), undefined);
  assert.equal(programs.filter(p => p.deleted).length, 1);
  q.clear();
  assert.ok(programs.every(p => p.deleted));
});

test('a confirmed return to Greyfen covers the rest of the queue exactly once', async () => {
  const { q, programs } = await load({ count: 134 });
  q.engine();
  q.scene();
  assert.equal(programs.length, 89);
  q.restoreGreyfen();
  q.restoreGreyfen();
  assert.equal(programs.length, 134);
  q.clear();
  q.restoreGreyfen();
  assert.ok(programs.every(p => p.deleted));
});

test('a slow download overlaps more work only when the driver reports completion', async () => {
  const { q, programs, events, gl } = await load({ count: 134 });
  q.engine();
  q.scene();
  const progress = state => events['ashen-oath-opening-progress']({ detail: { state } });
  progress('preparing');
  progress('downloading');
  assert.equal(programs.length, 91);
  gl.getProgramParameter = () => true;
  progress('downloading');
  assert.equal(programs.length, 95);
  for (let i = 0; i < 15; i++) progress('downloading');
  assert.equal(programs.length, 134);
  progress('services');
  assert.equal(programs.length, 134);
  q.clear();
});

test('four logical cores link only the seven menu programs before the scene', async () => {
  const { q, programs } = await load({ count: 134, cores: 4 });
  assert.equal(programs.length, 7);
  q.engine();
  q.scene();
  assert.equal(programs.length, 89);
  q.clear();
});

test('touch screens require successful reuse of boot programs before queuing scene work', async () => {
  const opts = { touch: true, count: 134 };
  for (const hits of [0, 1, 2]) {
    const { q, gl, use, programs } = await load(opts);
    assert.equal(programs.length, 7);
    q.engine();
    for (let i = 0; i < hits; i++) assert.ok(q.take(gl, use().p));
    q.scene();
    assert.equal(programs.length, hits >= 2 ? 89 : 7);
    if (hits < 2) assert.equal(programs.filter(p => p.deleted).length, 7 - hits);
    q.clear();
  }
});

test('first steps keep only a bounded set of exact links and release unused ones on timeout', async () => {
  const { q, programs, gl, use, world, events } = await load();
  const first = q.take(gl, use().p);
  world.requestAnimationFrame = cb => cb();
  let timeout;
  world.setTimeout = (callback, ms) => { timeout = { callback, ms }; };
  events['ashen-oath-first-control']();
  assert.equal(timeout.ms, 8000);
  assert.equal(q.take(gl, use('other', 'vert').p), undefined);
  assert.equal(events['ashen-oath-opening-progress'], undefined);
  timeout.callback();
  assert.equal(programs.filter(p => p.deleted).length, 1);
  assert.ok(!first.deleted);
  assert.equal(world.__ashenOpeningPrograms, null);
  const other = await load({ count: 141 });
  other.q.restoreGreyfen();
  other.world.requestAnimationFrame = cb => cb();
  other.events['ashen-oath-first-control']();
  assert.equal(other.world.__ashenOpeningPrograms, null, 'unmatched destination released');
});

test('the first turn can consume a matching program after the first frame', async () => {
  const { q, gl, use, world, events } = await load();
  world.requestAnimationFrame = cb => cb();
  events['ashen-oath-first-control']();
  const used = q.take(gl, use().p);
  assert.ok(used);
  events.pagehide();
  assert.ok(!used.deleted);
});

test('constrained devices and unsupported contexts retain normal loading', async () => {
  for (const opts of [{ touch: true, cores: 2 }, { memory: 2 }, { available: false }]) {
    const { world, programs } = await load(opts);
    assert.equal(world.__ashenOpeningPrograms, null);
    assert.equal(programs.length, 0);
  }
});

test('long program stages match every line, share length buckets and retire independently', async () => {
  const intro = 'f'.repeat(6400);
  const shaderA = intro + '\n\nA\n';
  const shaderB = intro + '\n\nB\n';
  const stages = [
    [intro, 'v', '', 'A', 'B'], [[0,2,3,2], [1], [0,2,4,2]], [[0,1], [2,1], [0,1]],
  ];
  const held = new Set();
  class Tracked extends Map {
    set(key,value) { held.add(key); return super.set(key,value); }
    delete(key) { held.delete(key); return super.delete(key); }
  }
  const { q, use, gl } = await load({ stages, clock: { Map: Tracked } });
  assert.ok(held.has(shaderA.length));
  assert.ok([...held].every(k => typeof k !== 'string' || k.length < 4096));
  for (const wrong of [shaderA.slice(0,-1), shaderA+' ', intro+' \nA\n', intro+'\n\nA ', intro+'\n\nC\n']) {
    assert.equal(q.take(gl, use(wrong, 'v').p), undefined);
  }
  assert.deepEqual(q.take(gl, use(shaderB, 'v').p).linked, [shaderB, 'v']);
  assert.ok(held.has(shaderA.length));
  assert.equal(q.take(gl, use(shaderB, 'v').p), undefined);
  assert.deepEqual(q.take(gl, use(shaderA, 'v').p).linked, [shaderA, 'v']);
  assert.deepEqual(q.take(gl, use(shaderA, 'v').p).linked, [shaderA, 'v']);
  assert.equal(q.take(gl, use(shaderA, 'v').p), undefined);
  assert.ok(!held.has(shaderA.length));
  q.clear();
});

test('small devices reuse long download gaps only after the previous links finish', async () => {
  for (const options of [{ cores: 4 }, { touch: true, cores: 6 }]) {
    const clock = fakeClock();
    const { q, programs, gl } = await load({ ...options, clock, count: 141 });
    let finished = false;
    let statusChecks = 0;
    gl.getProgramParameter = (_, key) => {
      if (key !== gl.LINK_STATUS) return finished;
      statusChecks++;
      return true;
    };
    clock.advanceTo(900);
    assert.equal(programs.length, 7);
    assert.equal(statusChecks, 0);
    finished = true;
    clock.advanceTo(1250);
    assert.equal(programs.length, 11);
    for (let i = 1; i <= 12; i++) clock.advanceTo(1250 + i * 350);
    assert.equal(programs.length, 31);
    assert.equal(statusChecks, 6);
    q.engine();
    q.scene();
    // Touch still requires actual reuse before the full scene is submitted.
    assert.equal(programs.length, options.touch ? 31 : 89);
    if (options.touch) assert.ok(programs.every(p => p.deleted));
    q.clear();
  }
});

test('an invalid link or engine handoff stops small-device download work', async () => {
  for (const valid of [false, true]) {
    const clock = fakeClock();
    const { q, programs, gl } = await load({ cores: 4, clock, count: 141 });
    gl.getProgramParameter = (_, key) => key !== gl.LINK_STATUS || valid;
    clock.advanceTo(899);
    assert.equal(programs.length, 7);
    if (valid) q.engine();
    clock.advanceTo(900);
    clock.advanceTo(2400);
    assert.equal(programs.length, 7);
    q.clear();
  }
});

test('a full Greyfen wire delivery awaiting unpack protects existing links once, through first draw', async () => {
  const clock = fakeClock();
  const { q, gl, use, programs, events, world } = await load({ count: 141, clock, touch: true });
  q.engine();
  const canvasPrograms = [q.take(gl, use().p), q.take(gl, use().p)];
  assert.ok(canvasPrograms.every(Boolean));
  q.scene();
  const boot = world.window.__ashenOathBoot;
  const opening = { state: 'loading', total_bytes: 2500, received_bytes: 2500, restored_bytes: 0 };
  world.window.__ashenOathPreloadedPacks = { opening };
  const progress = (state, fraction) => {
    boot.opening_phase = state;
    events['ashen-oath-opening-progress']({ detail: { state, progress: fraction } });
  };
  clock.advanceTo(58000);
  events['ashen-oath-menu-ready']();
  progress('preparing', 0);
  progress('downloading', 0.3);
  clock.advanceTo(90000);
  assert.equal(world.__ashenOpeningPrograms, q);
  assert.equal(boot.programs.restoring, 1);
  clock.advanceTo(114000);
  opening.state = 'preloaded';
  progress('services', 0.4);
  clock.advanceTo(139000);
  progress('resources', 0.55);
  clock.advanceTo(147000);
  progress('building', 0.85);
  clock.advanceTo(155000);
  assert.equal(programs.length, 141);
  const match = q.take(gl, use().p);
  assert.ok(match && !match.deleted);
  clock.advanceTo(180000);
  assert.equal(world.__ashenOpeningPrograms, null);
  assert.ok(canvasPrograms.every(p => !p.deleted));
  assert.equal(programs.filter(p => p.deleted).length, 138);
  assert.ok(!match.deleted);
});

test('incomplete, unrelated and stale deliveries earn no extra program lifetime', async () => {
  for (const [phase, state, received, total] of [
    ['downloading', 'loading', 99, 100], ['downloading', 'loading', 0, 0],
    ['downloading', 'loading', 101, 100], ['downloading', 'loading', 1.5, 1.5],
    ['downloading', 'loading'], ['downloading', 'failed', 100, 100],
    ['downloading', 'preloaded', 100, 100], ['ready', 'loading', 100, 100],
    ['idle', 'loading', 100, 100], ['failed', 'loading', 100, 100],
  ]) {
    const clock = fakeClock();
    const { q, programs, world } = await load({ count: 141, clock });
    q.engine();
    q.scene();
    world.window.__ashenOathBoot.opening_phase = phase;
    world.window.__ashenOathPreloadedPacks = {
      opening: { state, received_bytes: received, total_bytes: total, restored_bytes: 0 },
      actor_c01: { state: 'loading', received_bytes: 25, total_bytes: 25 },
    };
    clock.advanceTo(90000);
    assert.equal(world.__ashenOpeningPrograms, null);
    assert.ok(programs.every(p => p.deleted));
  }
});

test('the unpack extension is capped from the original deadline and respects cancellation', async () => {
  for (const end of ['stalled', 'late', 'failed', 'pagehide']) {
    const clock = fakeClock();
    const { q, events, programs, world } = await load({ count: 141, clock });
    q.engine();
    q.scene();
    world.window.__ashenOathBoot.opening_phase = 'downloading';
    world.window.__ashenOathPreloadedPacks = {
      opening: { state: 'loading', received_bytes: 100, total_bytes: 100, restored_bytes: 0 },
    };
    clock.advanceTo(end === 'late' ? 151000 : 110000);
    if (end !== 'late') {
      assert.equal(world.__ashenOpeningPrograms, q);
      if (end === 'stalled') {
        clock.advanceTo(119999);
        events['ashen-oath-opening-progress']({ detail: { state: 'downloading' } });
        clock.advanceTo(120000);
      } else if (end === 'pagehide') events.pagehide();
      else events['ashen-oath-opening-progress']({ detail: { state: 'failed' } });
    }
    assert.equal(world.__ashenOpeningPrograms, null);
    assert.ok(programs.every(p => p.deleted));
  }
});

test('only the same boot actor moving into verified delivery earns the bounded handoff', async () => {
  for (const outcome of ['verified', 'preloaded', 'unrelated', 'stalled', 'idle', 'first_control']) {
    const clock = fakeClock();
    const { q, programs, world } = await load({ count: 141, clock });
    const boot = world.window.__ashenOathBoot;
    const actor = { state: 'loading', total_bytes: 500, received_bytes: 500, restored_bytes: 24 };
    const packs = world.window.__ashenOathPreloadedPacks = {
      opening: { state: 'preloaded' }, actor_c01: actor,
      actor_c02: { state: 'loading', total_bytes: 700, received_bytes: 270, restored_bytes: 0 },
    };
    q.engine();
    q.scene();
    boot.opening_phase = 'downloading';
    clock.advanceTo(95000);
    assert.equal(world.__ashenOpeningPrograms, q);
    if (outcome === 'unrelated') packs.actor_c02.state = 'preloaded';
    else if (outcome !== 'stalled') actor.state = outcome === 'verified' ? 'verified' : 'preloaded';
    if (outcome === 'idle') boot.opening_phase = 'idle';
    if (outcome === 'first_control') boot.first_control_ms = 115000;
    clock.advanceTo(120000);
    if (['verified', 'preloaded'].includes(outcome)) {
      assert.equal(boot.programs.restored, 1);
      clock.advanceTo(179999);
      assert.equal(world.__ashenOpeningPrograms, q);
      clock.advanceTo(180000);
    }
    assert.equal(world.__ashenOpeningPrograms, null);
    assert.ok(programs.every(p => p.deleted));
  }
});

test('a blocked construction frame can deliver the cutoff timer late without losing the first draw', async () => {
  const clock = fakeClock();
  const { q, gl, use, events, programs, world } = await load({ count: 141, clock, touch: true });
  q.engine();
  const taken = [q.take(gl, use().p), q.take(gl, use().p)];
  assert.ok(taken.every(Boolean));
  q.scene();
  const boot = world.window.__ashenOathBoot;
  boot.opening_prefetch_state = 'preloaded';
  const show = (state, at) => {
    Object.assign(boot, { opening_phase: state, opening_phase_started_ms: at });
    events['ashen-oath-opening-progress']({ detail: { state, progress: -1 } });
  };
  clock.advanceTo(46000);
  show('resources', 46000);
  clock.advanceTo(71000);
  show('building', 71000);
  // A single observed touch frame ran from resource preparation past the timer.
  // No other timer or GL link could run on the main thread until 110 seconds.
  clock.advanceTo(110000);
  assert.equal(world.__ashenOpeningPrograms, q);
  assert.equal(boot.programs.delayedFrame, 1);
  clock.advanceTo(122000);
  show('first_view', 122000);
  taken.push(q.take(gl, use().p));
  assert.ok(taken[2]);
  clock.advanceTo(130000);
  assert.equal(world.__ashenOpeningPrograms, null);
  assert.equal(programs.filter(p => p.deleted).length, 138);
  assert.ok(taken.every(p => !p.deleted));
});

test('a late timer cannot protect abandoned, unmounted, hidden, finished or stale construction', async () => {
  for (const reason of ['menu', 'failed', 'unmounted', 'hidden', 'playing', 'early', 'late', 'too late', 'on time']) {
    const clock = fakeClock();
    const { q, events, programs, world } = await load({ count: 141, clock });
    q.engine();
    q.scene();
    const boot = world.window.__ashenOathBoot;
    const phase = reason === 'menu' ? 'idle' : reason === 'failed' ? 'failed' : 'building';
    Object.assign(boot, {
      opening_phase: phase, opening_prefetch_state: reason === 'unmounted' ? 'loading' : 'preloaded',
      opening_phase_started_ms: reason === 'early' ? 3000 : reason === 'late' ? 92000 : 65000,
      first_control_ms: reason === 'playing' ? 85000 : 0,
    });
    world.window.document = { hidden: reason === 'hidden' };
    events['ashen-oath-opening-progress']({ detail: { state: 'resources' } });
    clock.advanceTo(65000);
    events['ashen-oath-opening-progress']({ detail: { state: 'building' } });
    clock.advanceTo(reason === 'on time' ? 90000 : reason === 'too late' ? 121000 : 110000);
    assert.equal(world.__ashenOpeningPrograms, null, reason);
    assert.ok(programs.every(p => p.deleted), reason);
  }
});
