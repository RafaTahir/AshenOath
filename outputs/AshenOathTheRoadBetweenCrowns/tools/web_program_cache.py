"""Build-time, version-locked hooks for the opening shader queue.

The seed contains Godot's own emitted WebGL sources and the game's materials.
Never cache driver binaries, uniform locations or uniforms between sessions.
"""
from __future__ import annotations

import base64
import gzip
import hashlib
import json
import zlib
from pathlib import Path

from web_engine_owned_buffers import _apply_boundary

HERE = Path(__file__).resolve().parent
HEADER = "\n/* Ashen opening WebGL cache */\n"
END = "\n/* End Ashen opening WebGL cache */\n"
LINK = "GLctx.linkProgram(program);"
# The values copied here are exactly those set in _glCreateProgram. Linking
# still resets the uniform tables and Godot still validates LINK_STATUS.
TRANSFER = """var prepared=globalThis.__ashenOpeningPrograms?.take(GLctx,program);
if(prepared){
 prepared.name=program.name;
 prepared.maxUniformLength=prepared.maxAttributeLength=prepared.maxUniformBlockNameLength=0;
 prepared.uniformIdCounter=1;GL.programs[program.name]=prepared;
 program.name=0;GLctx.deleteProgram(program);program=prepared;
}else GLctx.linkProgram(program);"""
ATTACH = "GLctx.attachShader(GL.programs[program],GL.shaders[shader])"
DETACH = "GLctx.detachShader(GL.programs[program],GL.shaders[shader])"
COMPILE = "GLctx.compileShader(GL.shaders[shader])"
FEEDBACK = "GLctx.transformFeedbackVaryings(program,vars,bufferMode)"
HOOKS = (
    # Avoid two detached WebGL contexts being collected mid-startup. Only
    # this game's WebGL 2 path opts in. Keep WebGL 1 and touch probes intact.
    ("document.createElement('canvas').getContext(['webgl', 'webgl2'][majorVersion - 1])",
     "(globalThis.__ashenOpeningPrograms?.available(majorVersion)??document.createElement('canvas').getContext(['webgl', 'webgl2'][majorVersion - 1]))"),
    ("document.createElement(\"canvas\").getContext(p_version===2?\"webgl2\":\"webgl\")",
     "(globalThis.__ashenOpeningPrograms?.available(p_version)??document.createElement(\"canvas\").getContext(p_version===2?\"webgl2\":\"webgl\"))"),
    (COMPILE, COMPILE + ";globalThis.__ashenOpeningPrograms?.compiled(GL.shaders[shader])"),
    (ATTACH, ATTACH + ";globalThis.__ashenOpeningPrograms?.attach(GL.programs[program],GL.shaders[shader])"),
    (DETACH, DETACH + ";globalThis.__ashenOpeningPrograms?.exclude(GL.programs[program])"),
    (FEEDBACK, FEEDBACK + ";globalThis.__ashenOpeningPrograms?.exclude(program)"),
    (LINK, TRANSFER),
    # 3089 is SCISSOR_TEST, a boolean capability. Query it directly instead of
    # forcing a general state readback before every offscreen framebuffer blit.
    ("var prevScissorTest=gl.getParameter(3089);", "var prevScissorTest=gl.isEnabled(3089);"),
)


def group_stage_lines(seed):
    """Intern common blocks without changing a byte submitted to WebGL."""
    lines, stages, links = seed
    blocks = {}
    recipes = []
    # Anchor on the content, not a line number. A per-material define near
    # the top should not split every shared block at a different offset.
    end = {i for i, text in enumerate(lines)
           if zlib.crc32(text.encode("utf-8")) % 32 == 0 and text.strip()}
    for stage in stages:
        recipe = []
        start = 0
        for pos, line in enumerate(stage, 1):
            if line in end or pos == len(stage):
                block = "\n".join(lines[i] for i in stage[start:pos])
                recipe.append(blocks.setdefault(block, len(blocks)))
                start = pos
        recipes.append(recipe)
    return [list(blocks), recipes, links]


def enable_opening_programs(payload: bytes) -> bytes:
    source = payload.decode()
    if HEADER in source:
        if source.count(HEADER) != 1 or source.count(END) != 1 or not source.endswith(END):
            raise ValueError("Incomplete shader queue in the retained engine")
        source = source.split(HEADER)[0]
    # This adapter is only for Godot 4.6's two-stage, single-context Web export.
    if ("GLctx.bindAttribLocation" in source or "GLctx.programBinary" in source
            or source.count("program.uniformIdCounter=1;GL.programs[id]=program") != 1
            or source.count("GLctx.linkProgram(") != 1):
        raise ValueError("Recheck the WebGL program adapter against this engine")
    source = _apply_boundary(source, "var prepared=globalThis.__ashenOpeningPrograms", HOOKS)
    logic = (HERE / "web_opening_programs.js").read_text(encoding="utf8")
    if logic.count("ASHEN_PROGRAM_DATA") != 1:
        raise ValueError("Invalid opening program queue")
    recipes = (HERE / "opening_programs.json.gz").read_bytes()
    source_data = gzip.decompress(recipes)
    if hashlib.sha256(source_data).hexdigest() != RECIPE_HASH:
        raise ValueError("Unreviewed opening WebGL programs")
    blocks = group_stage_lines(json.loads(source_data))
    recipes = gzip.compress(json.dumps(blocks, separators=(",", ":")).encode(), mtime=0)
    logic = logic.replace("ASHEN_PROGRAM_DATA", base64.b64encode(recipes).decode("ascii"))
    return (source + HEADER + logic + END).encode()


RECIPE_HASH = "1098615944f784e6c439b0df506698fbe71e328804d14cbcc78087833337e341"
