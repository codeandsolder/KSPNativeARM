#!/usr/bin/env python3
"""Turn UnityPy's first GLCore shader program into a WebGL2 ANGLE probe."""

import html
import json
import re
import sys
from pathlib import Path


def extract_glcore(text: str) -> tuple[str, str]:
    marker = 'SubProgram "glcore " {'
    start = text.index(marker)
    quoted = text.index('"#ifdef VERTEX', start) + 1
    end = text.index('\n"\n}', quoted)
    combined = text[quoted:end]
    vertex, fragment = combined.split('\n#endif\n#ifdef FRAGMENT\n', 1)
    vertex = vertex.removeprefix('#ifdef VERTEX\n')
    fragment = fragment.rsplit('\n#endif', 1)[0]
    return to_essl(vertex), to_essl(fragment)


def to_essl(source: str) -> str:
    source = re.sub(r'^#extension GL_ARB_.*$', '', source, flags=re.MULTILINE)
    source = re.sub(
        r'^#version \d+$',
        '#version 300 es\n'
        'precision highp float;\n'
        'precision highp int;\n'
        'precision highp sampler2D;\n'
        'precision highp sampler3D;\n'
        'precision highp samplerCube;',
        source,
        count=1,
        flags=re.MULTILINE,
    )
    source = source.replace(
        '#define UNITY_LOCATION(x) layout(location = x)',
        '#define UNITY_LOCATION(x)',
    )
    source = source.replace(
        '#define UNITY_BINDING(x) layout(binding = x, std140)',
        '#define UNITY_BINDING(x) layout(std140)',
    )
    return source


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit(f'usage: {sys.argv[0]} EXPORTED_SHADER OUTPUT_HTML')
    source, output = map(Path, sys.argv[1:])
    vertex, fragment = extract_glcore(source.read_text())
    page = f'''<!doctype html><meta charset="utf-8"><canvas></canvas><pre id="out"></pre>
<script>
const gl = document.querySelector('canvas').getContext('webgl2');
const output = document.querySelector('#out');
const compile = (kind, source) => {{
  const shader = gl.createShader(kind);
  gl.shaderSource(shader, source);
  gl.compileShader(shader);
  if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS))
    throw new Error(gl.getShaderInfoLog(shader));
  return shader;
}};
try {{
  if (!gl) throw new Error('WebGL2/ANGLE unavailable');
  const program = gl.createProgram();
  gl.attachShader(program, compile(gl.VERTEX_SHADER, {json.dumps(vertex)}));
  gl.attachShader(program, compile(gl.FRAGMENT_SHADER, {json.dumps(fragment)}));
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS))
    throw new Error(gl.getProgramInfoLog(program));
  output.textContent = 'ANGLE_OK';
}} catch (error) {{
  output.textContent = 'ANGLE_ERROR: ' + error.message;
}}
</script>'''
    output.write_text(page)
    print(output)


if __name__ == '__main__':
    main()
