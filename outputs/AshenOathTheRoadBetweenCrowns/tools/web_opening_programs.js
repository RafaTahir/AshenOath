// Single-use WebGL programs from an isolated Greyfen first view. Use the live
// canvas and its original shaders. Source and context equality are mandatory.
// The renderer retains its usual path for every miss and for all later scenes.
(() => {
  if (typeof window === 'undefined' || typeof DecompressionStream !== 'function') return;
  let gl, extension, queue, timer, timeout, pending;
  let sourceIds, codes;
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
    clearTimeout(timer);
    if (gl && !gl.isContextLost()) {
      for (const bucket of submitted.values()) for (const p of bucket) gl.deleteProgram(p);
    }
    submitted.clear();
    queue = sourceIds = codes = pending = extension = gl = rawSource = null;
    globalThis.__ashenOpeningPrograms = null;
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
      rawSource.call(gl, shader, codes[id]);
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
    if (gl.getProgramParameter(pending, extension.COMPLETION_STATUS_KHR)) batch(4);
    if (gl && queue.length) timer = setTimeout(advance, 350);
  }
  // Use a single WebGL 2 context for the shell, Godot feature probes, and
  // rendering. Disposing scratch contexts can serialize GPU and script work.
  function context(canvas) {
    return canvas.getContext('webgl2', { alpha: false, depth: true, stencil: false, antialias: false,
      premultipliedAlpha: true, preserveDrawingBuffer: true, powerPreference: 'default',
      failIfMajorPerformanceCaveat: false });
  }
  function constrained() { return window.__ashenOathTouchBrowser || navigator.deviceMemory < 4; }

  let rawSource;
  async function begin(canvas, submitSource) {
    if (stopped || gl || !submitSource) return;
    // These are the attributes of this Web export's Emscripten context.
    // Preserve the engine's choice on constrained and touch devices.
    if (constrained()) return clear();
    try {
      const bytes = Uint8Array.from(atob('ASHEN_PROGRAM_DATA'), c => c.charCodeAt(0));
      const decoded = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));
      const [lines, recipes, pairs] = await new Response(decoded).json();
      if (stopped || window.__ashenOathBoot?.filesystem_ready_ms) return clear();
      gl = context(canvas);
      extension = gl?.getExtension('KHR_parallel_shader_compile');
      if (!extension || gl.isContextLost()) return clear();
      rawSource = submitSource;
      codes = recipes.map(indices => indices.map(i => lines[i]).join('\n'));
      sourceIds = new Map(codes.map((code, i) => [code, i]));
      queue = pairs;
      canvas.addEventListener('webglcontextlost', clear, { once: true });
      window.addEventListener('pagehide', clear, { once: true });
      window.addEventListener('ashen-oath-first-control', () => {
        requestAnimationFrame(() => requestAnimationFrame(clear));
      }, { once: true });
      timeout = setTimeout(clear, 90000);
      if (window.__ashenOathBoot) window.__ashenOathBoot.programs = metrics;
      batch(12);
      if (gl) timer = setTimeout(advance, 450);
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
    scene() {
      // Cover the common lighting and first-play passes while Godot parses
      // the game scene. Let the previous download work count toward the cap.
      // Do not submit a new batch during geometry uploads / GPU readbacks.
      batch(Math.max(0, 84 - metrics.submitted));
      // Avoid making the last two menu programs wait behind the entire
      // depth pass. After the UI has drawn, overlap its remaining shaders
      // with the service setup and the start of resource loading.
      window.addEventListener('ashen-oath-ui-ready', () => {
        if (gl && !stopped) batch(queue.length);
      }, { once: true });
    },
    source(ctx, shader, text) {
      if (ctx !== gl) return;
      source.set(shader, sourceIds.get(text));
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
      const key = compiled.get(pair[0]) + '/' + compiled.get(pair[1]);
      const hit = submitted.get(key)?.pop();
      if (!hit) return;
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
