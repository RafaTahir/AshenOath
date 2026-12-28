// Single-use WebGL programs from an isolated Greyfen first view. Use the live
// canvas and its original shaders. Source and context equality are mandatory.
// The renderer retains its usual path for every miss and for all later scenes.
(() => {
  if (typeof window === 'undefined' || typeof DecompressionStream !== 'function') return;
  let gl, extension, queue, timer, timeout, pending;
  let sourceIds, codes, uses, lines, recipes, menuTimer;
  const sceneBudget = 89;
  const startupLimit = 90000, firstViewWindow = 20000, restoreGrace = 30000;
  let startupDeadline, lastBuildFraction = -Infinity, firstViewDeadline = 0;
  let reachedResources = false, compactBoot = false;
  const submitted = new Map();
  const source = new WeakMap();
  const compiled = new WeakMap();
  const pairs = new WeakMap();
  const excluded = new WeakSet();
  const metrics = { submitted: 0, reused: 0, failed: 0 };
  let stopped = false;
  function clear() {
    if (stopped) return;
    stopped = true;
    clearTimeout(timeout);
    stopMenuTimer();
    window.removeEventListener('ashen-oath-opening-progress', progress);
    window.removeEventListener('ashen-oath-menu-ready', menu);
    clearTimeout(timer);
    if (gl && !gl.isContextLost()) {
      for (const bucket of submitted.values()) for (const p of bucket) gl.deleteProgram(p);
    }
    submitted.clear();
    queue = sourceIds = codes = uses = lines = recipes = pending = extension = gl = rawSource = null;
    globalThis.__ashenOpeningPrograms = null;
  }
  // Godot repeats the full scene text for each material variant. Keep
  // the shared block dictionary instead of a second multi-megabyte
  // collection of joined strings until the first real draw. A length
  // bucket narrows the search only. Every character must still match.
  const inlineLimit = 4096;
  function stageId(text) {
    if (text.length <= inlineLimit) return sourceIds.get(text);
    const bucket = sourceIds.get(text.length);
    if (!bucket) return;
    candidate: for (const id of bucket) {
      const recipe = recipes[id];
      let offset = 0;
      for (let i = 0; i < recipe.length; i++) {
        if (i && text.charCodeAt(offset++) !== 10) continue candidate;
        const line = lines[recipe[i]];
        if (text.slice(offset, offset + line.length) !== line) continue candidate;
        offset += line.length;
      }
      if (offset === text.length) return id;
    }
  }
  function batch(limit) {
    if (!queue || !queue.length || limit <= 0 || !gl || gl.isContextLost()) return;
    const owner = gl;
    const shaders = new Map();
    const stage = (id, type) => {
      let shader = shaders.get(id);
      if (shader) return shader;
      shader = gl.createShader(type);
      if (!shader) throw Error('Shader unavailable');
      shaders.set(id, shader);
      const code = recipes[id].map(i => lines[i]).join('\n');
      if (codes[id] === undefined) {
        if (code.length <= inlineLimit) {
          codes[id] = code;
          sourceIds.set(code, id);
        } else {
          codes[id] = code.length;
          if (!sourceIds.has(code.length)) sourceIds.set(code.length, new Set());
          sourceIds.get(code.length).add(id);
        }
      }
      rawSource.call(gl, shader, code);
      gl.compileShader(shader);
      return shader;
    };
    try {
      for (const [frag, vert] of queue.splice(0, limit)) {
        const fs = stage(frag, gl.FRAGMENT_SHADER);
        const vs = stage(vert, gl.VERTEX_SHADER);
        const p = gl.createProgram();
        if (!p) throw Error('Program unavailable');
        const key = frag + '/' + vert;
        if (!submitted.has(key)) submitted.set(key, []);
        submitted.get(key).push(p);
        gl.attachShader(p, fs);
        gl.attachShader(p, vs);
        gl.linkProgram(p);
        // The linked executable survives detachment. At consumption, attach
        // the engine's own matching objects for normal detach/delete calls.
        gl.detachShader(p, fs);
        gl.detachShader(p, vs);
        pending = p;
        metrics.submitted++;
      }
      gl.flush();
    } catch (_) { clear(); }
    finally {
      for (const shader of shaders.values()) owner.deleteShader(shader);
    }
  }

  // While the engine is still on the wire, fill idle GPU time only when the
  // previous group reports completion without a synchronous status request.
  function advance() {
    if (!gl || !queue.length || !pending || gl.isContextLost()) return;
    const ceiling = compactBoot ? 31 : sceneBudget;
    const room = ceiling - metrics.submitted;
    if (room > 0 && gl.getProgramParameter(pending, extension.COMPLETION_STATUS_KHR)) {
      if (compactBoot && !gl.getProgramParameter(pending, gl.LINK_STATUS)) return;
      batch(Math.min(room, 4));
    }
    if (gl && queue.length && metrics.submitted < ceiling) timer = setTimeout(advance, 350);
  }
  // The driver serializes some uploads behind pending links. Pace work
  // against actual boot phases so neither the last UI shaders nor the
  // first textures have to wait for one large block of links.
  function reserveFirstView() {
    const now = performance.now();
    if (now < startupDeadline) firstViewDeadline = now + firstViewWindow;
  }
  // A full worker transfer can still be behind the native decoder when
  // startup expires. Only Greyfen's opening and its boot actors report both
  // byte counts and restored intervals here. Never extend for a cache fill.
  function pendingRestore() {
    if (reachedResources || lastBuildFraction !== -Infinity ||
        window.__ashenOathBoot?.opening_phase !== 'downloading' ||
        window.__ashenOathBoot.first_control_ms) return [];
    const packs = window.__ashenOathPreloadedPacks;
    if (!packs?.opening) return [];
    return Object.keys(packs).filter(id => {
      if (id !== 'opening' && !(packs.opening.state === 'preloaded' && id.startsWith('actor_'))) return false;
      const pack = packs[id];
      return pack?.state === 'loading' && Number.isSafeInteger(pack.total_bytes) &&
        pack.total_bytes > 0 && pack.received_bytes === pack.total_bytes &&
        Number.isSafeInteger(pack.restored_bytes) && pack.restored_bytes >= 0;
    });
  }
  function expireStartup(checkRestore = true) {
    const now = performance.now();
    // Check these exact owners once. Anchor both cutoffs to the original
    // deadline so neither callbacks nor repeated byte notices can roll it.
    if (checkRestore && now < startupDeadline + restoreGrace) {
      // When a single Godot frame straddles the cutoff, the timeout itself
      // arrives late. Give that frame one chance to draw, only for a recent,
      // mounted village already under construction when the timer was due.
      // Keep the original cutoff for idle tabs, menus and stalled transfers.
      const boot = window.__ashenOathBoot;
      const started = boot?.opening_phase_started_ms;
      if (now - startupDeadline >= 1000 && reachedResources && lastBuildFraction !== -Infinity &&
          !window.document?.hidden && !boot?.first_control_ms && boot?.opening_phase === 'building' &&
          boot.opening_prefetch_state === 'preloaded' && Number.isFinite(started) &&
          started >= startupDeadline - restoreGrace && started < startupDeadline) {
        metrics.delayedFrame = 1;
        timeout = setTimeout(clear, firstViewWindow);
        return;
      }
      const ids = pendingRestore();
      if (ids.length) {
        const limit = startupDeadline + startupLimit;
        startupDeadline += restoreGrace;
        metrics.restoring = 1;
        timeout = setTimeout(() => {
          if (stopped) return;
          const boot = window.__ashenOathBoot;
          const packs = window.__ashenOathPreloadedPacks;
          const advanced = ids.some(id => ['verified', 'preloaded'].includes(packs?.[id]?.state));
          const active = ['downloading', 'services', 'resources', 'building', 'finalizing', 'first_view'];
          const left = limit - performance.now();
          if (advanced && left > 0 && !boot?.first_control_ms && active.includes(boot?.opening_phase)) {
            startupDeadline = limit;
            metrics.restored = 1;
            timeout = setTimeout(() => expireStartup(false), left);
          } else expireStartup(false);
        }, startupDeadline - now);
        return;
      }
    }
    const remaining = firstViewDeadline - now;
    if (remaining > 0) timeout = setTimeout(clear, remaining);
    else clear();
  }
  function progress(event) {
    if (stopped || !gl) return;
    let target;
    switch (event.detail?.state) {
      case 'preparing': target = 91; break;
      case 'downloading':
        // On a slow connection progress can run for several seconds before
        // service setup. Only spend already idle GPU time on the next batch.
        if (!pending || !queue.length || gl.isContextLost() ||
            !gl.getProgramParameter(pending, extension.COMPLETION_STATUS_KHR)) return;
        target = metrics.submitted + 4;
        break;
      case 'services': target = 101; break;
      case 'resources':
        // The renderer can spend the whole cutoff frame loading textures.
        // The first confirmed handoff to resources earns the same bounded
        // first-view window as construction. Ignore repeats and regressions.
        if (!reachedResources && lastBuildFraction === -Infinity) {
          reachedResources = true;
          reserveFirstView();
        }
        target = 126;
        break;
      case 'building': {
        // A long frame can fall before or inside district construction. A
        // new high-water mark near expiry earns at most one first-view
        // window. Repeated, stale and post-deadline notices earn nothing.
        const value = event.detail.progress;
        const fraction = Number.isFinite(value) && value >= 0 && value <= 1 ? value : -1;
        if (fraction > lastBuildFraction) {
          lastBuildFraction = fraction;
          reserveFirstView();
        }
        target = metrics.submitted + queue.length;
        break;
      }
      case 'failed': return clear();
      default: return;
    }
    stopMenuTimer();
    batch(target - metrics.submitted);
  }
  function releaseSource(id) {
    if (--uses[id] !== 0) return;
    const key = codes[id];
    const entry = sourceIds.get(key);
    if (typeof key === 'number') {
      entry.delete(id);
      if (!entry.size) sourceIds.delete(key);
    } else if (entry === id) sourceIds.delete(key);
    codes[id] = recipes[id] = undefined;
    if (!queue.length && !sourceIds.size) lines = recipes = null;
  }
  function firstSteps() {
    // Keep only unclaimed variants visible on Greyfen's first walk. Other
    // destinations and incomplete matches drop the entire queue as usual.
    if (stopped || !gl || queue.length || gl.isContextLost()) return clear();
    const left = metrics.submitted - metrics.reused - metrics.failed;
    if (left < 1 || left > 8) return clear();
    window.removeEventListener('ashen-oath-opening-progress', progress);
    stopMenuTimer();
    clearTimeout(timeout);
    timeout = setTimeout(clear, 8000);
  }
  function stopMenuTimer() {
    clearTimeout(menuTimer);
    menuTimer = undefined;
  }
  function menu() {
    // No selected journey yet. Bound unused program lifetime on the
    // save picker. After expiry the renderer compiles any misses itself.
    if (stopped || menuTimer !== undefined) return;
    const waiting = window.__ashenOathPreloadedPacks?.opening?.state === 'loading';
    menuTimer = setTimeout(() => {
      const packs = window.__ashenOathPreloadedPacks;
      // A touch menu can appear before the village. Give its verified
      // handoff one more window only while actors are still arriving.
      // The startup cutoff and cancellation continue to apply.
      if (waiting && packs?.opening?.state === 'preloaded' &&
          Object.keys(packs).some(id => id.startsWith('actor_') && packs[id]?.state === 'loading')) {
        menuTimer = setTimeout(clear, 20000);
      } else clear();
    }, 20000);
  }
  // Use a single WebGL 2 context for the shell, Godot feature probes, and
  // rendering. Disposing scratch contexts can serialize GPU and script work.
  function context(canvas) {
    return canvas.getContext('webgl2', { alpha: false, depth: true, stencil: false, antialias: false,
      premultipliedAlpha: true, preserveDrawingBuffer: true, powerPreference: 'default',
      failIfMajorPerformanceCaveat: false });
  }
  function constrained() {
    return navigator.deviceMemory < 4 ||
      (window.__ashenOathTouchBrowser && navigator.hardwareConcurrency <= 2);
  }

  let rawSource;
  async function begin(canvas, submitSource) {
    if (stopped || gl || !submitSource) return;
    // These are the attributes of this Web export's Emscripten context.
    // Preserve the engine's choice on constrained devices.
    if (constrained()) return clear();
    try {
      const bytes = Uint8Array.from(atob('ASHEN_PROGRAM_DATA'), c => c.charCodeAt(0));
      const decoded = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));
      const seed = await new Response(decoded).json();
      if (stopped || window.__ashenOathBoot?.filesystem_ready_ms) return clear();
      gl = context(canvas);
      extension = gl?.getExtension('KHR_parallel_shader_compile');
      if (!extension || gl.isContextLost()) return clear();
      rawSource = submitSource;
      [lines, recipes, queue] = seed;
      codes = [];
      uses = new Uint32Array(recipes.length);
      // A shader can appear in more than one batch, including after a
      // menu pause. Count future consumers before submitting the first.
      for (const [frag, vert] of queue) {
        uses[frag]++;
        uses[vert]++;
      }
      sourceIds = new Map();
      canvas.addEventListener('webglcontextlost', clear, { once: true });
      window.addEventListener('pagehide', clear, { once: true });
      window.addEventListener('ashen-oath-first-control', () => {
        requestAnimationFrame(() => requestAnimationFrame(firstSteps));
      }, { once: true });
      startupDeadline = performance.now() + startupLimit;
      timeout = setTimeout(expireStartup, startupLimit);
      if (window.__ashenOathBoot) window.__ashenOathBoot.programs = metrics;
      window.addEventListener('ashen-oath-menu-ready', menu, { once: true });
      window.addEventListener('ashen-oath-opening-progress', progress);
      // Always submit the seven canvas variants first on small devices.
      // Only advance during a long download and when the driver has finished
      // the previous group. Stop at the filesystem handoff, even on a miss.
      compactBoot = window.__ashenOathTouchBrowser || navigator.hardwareConcurrency <= 4;
      batch(compactBoot ? 7 : 18);
      if (gl) timer = setTimeout(advance, compactBoot ? 900 : 450);
    } catch (_) { clear(); }
  }
  globalThis.__ashenOpeningPrograms = {
    begin,
    clear,
    available(version) {
      if (version !== 2 || constrained()) return undefined;
      const canvas = document.getElementById('canvas');
      return canvas ? !!context(canvas) : undefined;
    },
    engine() { clearTimeout(timer); pending = null; },
    restoreGreyfen() {
      // Continue does not pass through New Game's progress events. The
      // journey owner has now validated a save and chosen this destination.
      if (stopped || !gl) return;
      stopMenuTimer();
      batch(queue.length);
    },
    scene() {
      // Parsing the scene keeps the main thread occupied while these
      // programs link. Count work already submitted during the download.
      if (window.__ashenOathTouchBrowser && (metrics.reused < 2 || metrics.failed)) return clear();
      batch(sceneBudget - metrics.submitted);
    },
    source(ctx, shader, text) {
      if (ctx !== gl) return;
      source.set(shader, stageId(text));
      compiled.delete(shader);
    },
    compiled(shader) {
      if (gl && source.has(shader)) compiled.set(shader, source.get(shader));
    },
    exclude(program) { excluded.add(program); },
    attach(program, shader) {
      if (!gl || excluded.has(program)) return;
      let pair = pairs.get(program);
      if (!pair) pairs.set(program, pair = []);
      pair.push(shader);
    },
    take(ctx, program) {
      if (ctx !== gl || excluded.has(program)) return;
      excluded.add(program);
      const pair = pairs.get(program);
      pairs.delete(program);
      if (pair?.length !== 2 || gl.isContextLost()) return;
      const frag = compiled.get(pair[0]), vert = compiled.get(pair[1]);
      const key = frag + '/' + vert;
      const bucket = submitted.get(key);
      const hit = bucket?.pop();
      if (!hit) return;
      if (!bucket.length) submitted.delete(key);
      releaseSource(frag);
      releaseSource(vert);
      if (pending === hit) pending = null;
      if (!gl.getProgramParameter(hit, gl.LINK_STATUS)) {
        metrics.failed++;
        gl.deleteProgram(hit);
        return;
      }
      gl.attachShader(hit, pair[0]);
      gl.attachShader(hit, pair[1]);
      excluded.add(hit);
      metrics.reused++;
      return hit;
    },
  };
})();
