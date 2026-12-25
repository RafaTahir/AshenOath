"""Opt-in ownership transfer for verified, immutable Godot Web pack buffers.

This changes only the exported JavaScript glue, not the engine WASM. Normal
copyToFS callers retain copy semantics. Unknown glue must fail packaging rather
than silently advertise an ownership capability that it cannot provide.
"""

from __future__ import annotations

MARKER = "Engine.prototype['supportsOwnedPackBuffers'] = true;"
MAIN_PACK_MARKER = "Engine.prototype['supportsOwnedMainPackBuffer'] = true;"
BUFFER_REPLACEMENTS = (
    ("copy_to_fs:function(path,buffer){", "copy_to_fs:function(path,buffer,takeOwnership){"),
    ("FS.writeFile(path,new Uint8Array(buffer))",
     "FS.writeFile(path,new Uint8Array(buffer),{canOwn:takeOwnership===true})"),
    ("copyToFS: function (path, buffer) {", "copyToFS: function (path, buffer, takeOwnership) {"),
    ("this.rtenv['copyToFS'](path, buffer);",
     "this.rtenv['copyToFS'](path, buffer, takeOwnership === true);"),
    ("Engine.prototype['copyToFS'] = Engine.prototype.copyToFS;",
     "Engine.prototype['copyToFS'] = Engine.prototype.copyToFS;\n\t\t" + MARKER),
)
MAIN_PACK_REPLACEMENTS = (
    ("me.preloadedFiles.push({\n\t\t\t\t\tpath: destPath || pathOrBuffer,\n\t\t\t\t\tbuffer: buf,\n\t\t\t\t});",
     "me.preloadedFiles.push({\n\t\t\t\t\tpath: destPath || pathOrBuffer,\n\t\t\t\t\tbuffer: buf,\n\t\t\t\t\tashenPrivateNetworkBuffer: true,\n\t\t\t\t});"),
    ("me.rtenv['copyToFS'](file.path, file.buffer);",
     "me.rtenv['copyToFS'](file.path, file.buffer, file.ashenPrivateNetworkBuffer === true && "
     "file.path === (me.config.mainPack || `${me.config.executable}.pck`));"),
    (MARKER, MARKER + "\n\t\t" + MAIN_PACK_MARKER),
)
REPLACEMENTS = BUFFER_REPLACEMENTS + MAIN_PACK_REPLACEMENTS


def _apply_boundary(source, marker, replacements):
    if marker in source:
        if all(source.count(replacement) == 1 for _, replacement in replacements):
            return source
        raise ValueError("Incomplete verified-pack ownership glue")
    for expected, _ in replacements:
        if source.count(expected) != 1:
            raise ValueError(f"Unsupported Godot Web ownership boundary: {expected}")
    for expected, replacement in replacements:
        source = source.replace(expected, replacement, 1)
    return source


def enable_owned_pack_buffers(payload: bytes) -> bytes:
    source = payload.decode("utf-8")
    source = _apply_boundary(source, MARKER, BUFFER_REPLACEMENTS)
    # Only URL-fetched buffers are private to the preloader. Caller-provided
    # ArrayBuffers/views remain untagged, even when their path is the main PCK.
    # Transferring that one game-owned PCK avoids a transient full MEMFS copy;
    # start() still clears every preload record before callMain as stock does.
    source = _apply_boundary(source, MAIN_PACK_MARKER, MAIN_PACK_REPLACEMENTS)
    return source.encode("utf-8")


# Godot checks for a loose override while resolving each resource in a PCK.
# FileAccess still probes the real filesystem. If its first directory doesn't
# exist, Emscripten's MEMFS.lookup would create and throw an ENOENT at every
# probe (including its full wasm stack). Return that exact syscall result.
# Check the live root every time. Never cache misses or intercept user files,
# actual directories, symlinks, other mounts, permissions or creations.
_PACK_ROOT = "var SYSCALLS={DEFAULT_POLLMASK:5,"
_PACK_PROBE = r"""missingPackPath(path){
 if((path[0]!=="/"&&FS.cwd()!=="/")||path.includes("/.."))return false;
 var dir=/^\/*(scripts|assets|assets_external|data|shaders|\.godot)\/[^/]/.exec(path);
 var root=FS.root;
 return !!(dir&&root?.mount.type===MEMFS&&root.node_ops.lookup===MEMFS.node_ops.lookup&&
   !FS.mayLookup(root)&&!Object.prototype.hasOwnProperty.call(root.contents,dir[1]));
},"""
_STAT = "return SYSCALLS.writeStat(buf,FS.stat(path))"
_OPEN = "return FS.open(path,flags,mode).fd"
PACK_PATH_REPLACEMENTS = (
    (_PACK_ROOT, _PACK_ROOT + _PACK_PROBE),
    (_STAT, "if(SYSCALLS.missingPackPath(path))return-44;" + _STAT),
    (_OPEN, "if(!(flags&64)&&SYSCALLS.missingPackPath(path))return-44;" + _OPEN),
)


def enable_packed_resource_probes(payload: bytes) -> bytes:
    source = payload.decode("utf-8")
    if source.count("lookup(parent,name){throw new FS.ErrnoError(44)}") != 1:
        raise ValueError("Unknown MEMFS lookup contract")
    return _apply_boundary(source, "missingPackPath(path){", PACK_PATH_REPLACEMENTS).encode("utf-8")


# Emscripten rounds growth up to 20%. After loading a region this can
# leave tens of MiB that cannot be returned to the browser. Bound only
# speculative growth. Large requests, alignment, retries and the original
# 2 GiB address-space limit remain under Emscripten's control.
_GROW = "var overGrownHeapSize=oldSize*(1+.2/cutDown);"
_PREVIOUS_GROW = "var overGrownHeapSize=oldSize+Math.min(oldSize*.2,16777216)/cutDown;"
_FIXED_GROW = "var overGrownHeapSize=oldSize+Math.min(oldSize*.2,4194304)/cutDown;"
# The engine starts at 32 MiB and even the first UI pass uses over 120 MiB.
# A flat 4 MiB step recreates the typed views on every small startup growth.
# Let the engine ramp up normally below 96 MiB. Even a 16 MiB step there
# stays inside that working set. Keep the tighter cap for the resident world.
_BOUNDED_GROW = "var overGrownHeapSize=oldSize+Math.min(oldSize*.2,oldSize<100663296?16777216:4194304)/cutDown;"
_HEAP_END = "var newSize=Math.min(maxHeapSize,alignMemory(Math.max(requestedSize,overGrownHeapSize),65536));"


def limit_heap_slack(payload: bytes) -> bytes:
    source = payload.decode("utf-8")
    retry = "for(var cutDown=1;cutDown<=4;cutDown*=2){"
    tail = "overGrownHeapSize=Math.min(overGrownHeapSize,requestedSize+100663296);" + _HEAP_END
    # Normalize only known, intact loops. A mixed or partial upgrade cannot ship.
    versions = (_GROW, _PREVIOUS_GROW, _FIXED_GROW, _BOUNDED_GROW)
    if sum(source.count(rule) for rule in versions) != 1:
        raise ValueError("Unknown or duplicated Web heap policy")
    rule = next(rule for rule in versions if rule in source)
    return _apply_boundary(
        source, _BOUNDED_GROW, ((retry + rule + tail, retry + _BOUNDED_GROW + tail),)
    ).encode("utf-8")


# Use Emscripten's own connection and upgrade handler. Only the connection
# overlaps compilation. Godot still mounts, reads, syncs and closes the store.
# Wait for the shell to classify this browser before creating a new database.
# If enumeration loses the race, leave everything to the normal initFS call.
_SAVE_HANDOFF = """const options = me.config.getModuleConfig(loadPath, wasm);
\t\t\t\t\t\t\tconst persistent = me.config.persistentPaths;
\t\t\t\t\t\t\tif (me['ashenSaveDiscovery'] && Array.isArray(persistent) &&
\t\t\t\t\t\t\t\tpersistent.length === 1 && persistent[0] === '/userfs') {
\t\t\t\t\t\t\t\toptions['ashenSaveDiscovery'] = me['ashenSaveDiscovery'];
\t\t\t\t\t\t\t}
\t\t\t\t\t\t\treturn Godot(options).then(function (module) {"""
_SAVE_BOOT = """var wasmExports;
{
 const discovery=Module['ashenSaveDiscovery'];
 let compiling=true,opening;
 if(discovery)Promise.resolve(discovery).then(()=>{
   if(!compiling)return;
   opening=new Promise(done=>IDBFS.getDB('/userfs',()=>done())).catch(()=>{});
 },()=>{});
 try{wasmExports=await createWasm();}
 catch(error){
   if(opening)opening.then(()=>{
     const db=IDBFS.dbs['/userfs'];
     if(db){delete IDBFS.dbs['/userfs'];db.close();}
   });
   throw error;
 }finally{compiling=false;}
 if(opening)await opening;
}
"""
# Propagate asynchronous failures through both the streaming and array-buffer
# adapters. A dropped rejection would leave init waiting with a live handle.
_INSTANTIATE = 'Module["instantiateWasm"](info,(mod,inst)=>{resolve(receiveInstance(mod,inst))})'
_INIT_END = "\t\t\t\t\t\t});\n\t\t\t\t\t});\n\t\t\t\t}\n\t\t\t\tpreloader.setProgressFunc"
# Only the release shell opts into owning this response. Separate the network
# and compilation phases from Emscripten's run dependency for linking imports.
# Keep the real dependency watchdog, progress stream and rejection path intact.
_COMPILE_REQUEST = """if (me['ownsWasmDownload'] === true && me.config.unloadAfterInit) {
\t\t\t\t\t\t\t\toptions['ashenWasmResponse'] = wasm;
\t\t\t\t\t\t\t}
\t\t\t\t\t\t\tconst persistent = me.config.persistentPaths;"""
_COMPILE_BOOT = """try{
   const response=Module['ashenWasmResponse'];
   if(response){
     delete Module['ashenWasmResponse'];
     const compiled=typeof WebAssembly.compileStreaming==='function'
       ?await WebAssembly.compileStreaming(response)
       :await WebAssembly.compile(await response.arrayBuffer());
     Module['instantiateWasm']=function(imports,done,fail){
       delete Module['instantiateWasm'];
       WebAssembly.instantiate(compiled,imports).then(instance=>done(instance,compiled)).catch(fail);
       return {};
     };
   }
   wasmExports=await createWasm();
 }"""

_SAVE_V1 = (_SAVE_HANDOFF, _SAVE_BOOT)
_SAVE_HANDOFF = _SAVE_HANDOFF.replace("const persistent = me.config.persistentPaths;", _COMPILE_REQUEST)
_SAVE_BOOT = _SAVE_BOOT.replace("try{wasmExports=await createWasm();}", _COMPILE_BOOT)
SAVE_REPLACEMENTS = (
    ("Godot(me.config.getModuleConfig(loadPath, wasm)).then(function (module) {", _SAVE_HANDOFF),
    ("var wasmExports=await createWasm();", _SAVE_BOOT),
    (_INSTANTIATE, _INSTANTIATE[:-1] + ",reject)"),
    ("'instantiateWasm': function (imports, onSuccess) {",
     "'instantiateWasm': function (imports, onSuccess, onFailure) {"),
    ("WebAssembly.instantiateStreaming(Promise.resolve(r), imports).then(done);",
     "WebAssembly.instantiateStreaming(Promise.resolve(r), imports).then(done).catch(onFailure);"),
    ("WebAssembly.instantiate(buffer, imports).then(done);\n\t\t\t\t\t});",
     "return WebAssembly.instantiate(buffer, imports);\n\t\t\t\t\t}).then(done).catch(onFailure);"),
    ("module['initFS'](paths).then(function (err) {", "return module['initFS'](paths).then(function (err) {"),
    (_INIT_END, _INIT_END.replace("});", "}).catch(reject);", 1)),
)


def overlap_save_open(payload: bytes) -> bytes:
    source = payload.decode("utf-8")
    for boundary in (
        "var IDBFS={dbs:{},",
        "getDB:(name,callback)=>{var db=IDBFS.dbs[name];if(db){return callback(null,db)}",
        "IDBFS.dbs[name]=db;callback(null,db)",
        "FS.syncfs(true,function(err){",
        "IDBFS.dbs[path].close();delete IDBFS.dbs[path]",
    ):
        if source.count(boundary) != 1:
            raise ValueError("Unsupported IDBFS save connection contract")
    # Previously published builds already have the discovery and rejection
    # adapters. Upgrade only an intact pair of handoff/boot fragments.
    if all(source.count(v) == 1 for v in _SAVE_V1):
        for old, (_, new) in zip(_SAVE_V1, SAVE_REPLACEMENTS):
            source = source.replace(old, new, 1)
    return _apply_boundary(source, "const discovery=Module['ashenSaveDiscovery']", SAVE_REPLACEMENTS).encode("utf-8")
