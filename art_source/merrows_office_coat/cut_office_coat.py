"""Tailor the C10 office wool on its two existing fronts and short back skirt.

Run in Mint's art Python. The Godot cook consumes only a temporary pattern and
weave; the finished mesh uses the very same named binds as the prepared C10.
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl

CHART_W, CHART_H, MARGIN = 176, 400, 5
BOTTOM, HEIGHT, WIDTH = .75, .80, .46


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def selections(doc, binary, prim):
    attr = {key: np.asarray(gl._accessor(doc, binary, index))
            for key, index in prim["attributes"].items()}
    triangles = np.asarray(gl._accessor(doc, binary, prim["indices"])).reshape(-1, 3)
    # The atlas also contains hair, keys, belt and closures. Recover its real
    # connected islands across UV seams before choosing any cloth.
    positions, ids = np.unique(attr["POSITION"].round(5), axis=0, return_inverse=True)
    parents = list(range(len(positions)))

    def root(i):
        while i != parents[i]:
            parents[i] = i = parents[parents[i]]
        return i

    for i, j, k in ids[triangles]:
        parents[root(j)] = parents[root(k)] = root(i)
    island = np.asarray([root(i) for i in ids])
    panels = {}
    for key in np.unique(island):
        faces = triangles[island[triangles[:, 0]] == key]
        vertices, idx = np.unique(faces, return_inverse=True)
        p = attr["POSITION"][vertices]
        low, high = p.min(0), p.max(0)
        if not (.74 < low[1] < .89 and 1.51 < high[1] < 1.56 and high[1]-low[1] > .64):
            continue
        chart = 0 if high[0] < 0 else 1 if low[0] > 0 else 2
        panels[chart] = ({k: v[vertices] for k, v in attr.items()}, idx.reshape(-1, 3))
    if set(panels) != {0, 1, 2}:
        raise ValueError("Expected the two Merrow coat fronts and the broad back skirt")
    return panels


def boundary(ordinate, distance, triangles, samples):
    """Lowest actual position along each section of a panel."""
    corners = triangles[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2)
    a, b = corners.T
    values = []
    for x in samples:
        mask = ((ordinate[a] <= x) != (ordinate[b] <= x))
        if not mask.any():
            values.append(np.nan)
            continue
        i, j = a[mask], b[mask]
        f = (x-ordinate[i])/(ordinate[j]-ordinate[i])
        values.append((distance[i]+f*(distance[j]-distance[i])).min())
    valid = np.isfinite(values)
    return np.interp(samples, samples[valid], np.asarray(values)[valid])


def surface(s, y, hem, chart):
    """Pressed edges, table-height buckling and weight below the waist."""
    back = chart == 2
    dist = abs(s-.5*WIDTH) if back else s
    edge = .018 + .038*smooth(1.17, 1.46, y)
    if back:
        edge = .031 + .012*(1-smooth(.91, 1.12, y))
    facing = 1-smooth(edge-.002, edge+.003, dist)
    ridge = np.exp(-((dist-edge)/.0043)**2)
    turn = np.exp(-((y-hem-.014)/.006)**2)
    key_belt = smooth(1.002, 1.041, y)*(1-smooth(1.152, 1.18, y))
    # The left and right ribs do not wrinkle in parallel. The tucks break up
    # before reaching the front facing, and are shallow under the actual belt.
    skew = 0.0 if chart == 0 else .023
    crescent = y - 1.16 - .28*dist - .47*(dist-.12)**2 - skew
    tuck = (np.exp(-(crescent/.014)**2) +
            .62*np.exp(-((crescent-.057-.04*dist)/.013)**2))
    tuck *= smooth(.028, .066, dist)*(1-smooth(.235, .36, dist))
    below = (1-smooth(.90, 1.065, y))
    fall = (.5+.5*np.cos(38.*dist+.7*np.sin(y*8.)+chart*.5))**1.55
    if back:
        tuck *= .24
        fall = np.exp(-((dist-.048)/.032)**2)+.23*fall
    relief = (.0026 + .0058*tuck + .0031*ridge + .0022*turn
              + below*(.003+.009*fall))*(1-.91*key_belt)
    return facing, ridge, turn, tuck, fall, relief


def cut(attributes, faces, chart):
    p = attributes["POSITION"].copy()
    normals = attributes["NORMAL"].copy()
    x, y, z = p.T
    angle = np.arctan2(x, z+.031)
    y_sample = np.linspace(y.min()+.00002, y.max()-.00002, 260)
    if chart == 2:
        # Separate the two sides of the slit under the broad center-back fold.
        arc = np.arctan2(x, -z-.031)
        s = .5*WIDTH+.136*arc
    else:
        arc = np.abs(angle)
        inner = boundary(y, arc, faces, y_sample)
        s = .225*np.maximum(0., arc-np.interp(y, y_sample, inner))
    samples = np.linspace(s.min()+.00002, s.max()-.00002, 260)
    bottom = boundary(s, y, faces, samples)
    roll = np.interp(s, samples, bottom)
    facing, ridge, turn, tuck, fall, relief = surface(s, y, roll, chart)
    # A working ring and board already lie flat in front of his left hip.
    # Good cloth cannot project through the held iron or lift its leather loops.
    hip = smooth(.16, .235, x)*(1-smooth(1.,1.06,y))*smooth(.845,.885,y)
    relief *= 1.-.90*hip
    outward = np.column_stack((x/.32, .06*np.ones_like(x), (z+.031)/.19))
    outward /= np.maximum(1.e-9, np.linalg.norm(outward,axis=1))[:, None]
    moved = p + relief[:, None]*outward
    moved[:,1] -= .0038*(1-smooth(.89,1.015,y))*fall
    # Recover the altered slope in the same source smoothing groups. Inner
    # cloth remains inner; both sides of the original hem still close.
    def vertex_normals(points):
        a, b, c = points[faces].transpose(1,0,2)
        n = np.cross(b-a,c-a)
        result = np.zeros_like(points)
        for column in faces.T:
            np.add.at(result,column,n)
        return result/np.maximum(np.linalg.norm(result,axis=1)[:,None],1.e-12)
    from_n, to_n = vertex_normals(p), vertex_normals(moved)
    orientation = np.sign((from_n*normals).sum(1))
    normals += (to_n-from_n)*orientation[:,None]
    normals /= np.maximum(np.linalg.norm(normals,axis=1)[:,None],1.e-12)
    u = chart*CHART_W + MARGIN + (CHART_W-2*MARGIN)*np.clip(s/WIDTH,0,1)
    v = MARGIN + (CHART_H-2*MARGIN)*np.clip((y-BOTTOM)/HEIGHT,0,1)
    uv = np.column_stack((u/(3*CHART_W),v/CHART_H))
    return dict(p=moved.round(7).tolist(), n=normals.round(6).tolist(), uv=uv.round(7).tolist(),
                j=attributes["JOINTS_0"].tolist(), w=attributes["WEIGHTS_0"].round(7).tolist(),
                indices=faces[:,[0,2,1]].ravel().tolist()), (samples,bottom)


def textile(chart, hem):
    row,col = np.mgrid[0:CHART_H,0:CHART_W]
    s = WIDTH*np.clip((col+.5-MARGIN)/(CHART_W-2*MARGIN),0,1)
    y = BOTTOM+HEIGHT*np.clip((row+.5-MARGIN)/(CHART_H-2*MARGIN),0,1)
    bottom = np.interp(s,*hem)
    facing,ridge,turn,tuck,fall,_ = surface(s,y,bottom,chart)
    back = chart == 2
    d = abs(s-.5*WIDTH) if back else s
    edge = (.031+.012*(1-smooth(.91,1.12,y)) if back else
            .018+.038*smooth(1.17,1.46,y))
    # The inspector's facing is the same wool turned against the nap. Keep
    # the contrast in its browns; bottle green remains Merrow's cuff lining.
    lifted = smooth(.032,.076,d)*(1-smooth(.235,.34,d))
    sweep = np.exp(-((y-(1.178+.29*d))/.061)**2)*lifted
    if back: sweep *= .20
    thread = (.42*np.sin(1.49*row+.56*col)+.28*np.sin(1.63*col-.44*row)
              +.22*np.sin(.47*row+.91*col)+.08*np.sin(1.54*row+.61*col))
    mill = np.sin(s*94.+y*23.+chart)*np.cos(y*55.-s*17.)
    luster = (.025*mill+.019*thread-.16*facing+.065*ridge-.045*turn
              +.055*tuck+.055*sweep+.039*(fall-.5)*(1-smooth(.99,1.14,y)))
    seam = np.exp(-((d-edge-.006)/.0015)**2)
    thread_run = .24+.76*smooth(-.40,.63,np.sin(811*y+chart*2.))
    hem_thread = np.exp(-((y-bottom-.010)/.0017)**2)*smooth(-.35,.75,np.sin(780*s+chart))
    rgb = np.array([123.,100.,74.])[None,None,:]*(1.+luster[:,:,None])
    rgb += (seam*thread_run+.67*hem_thread)[:,:,None]*np.array([18.,16.,13.])
    rgb += sweep[:,:,None]*np.array([4.,5.,5.])
    return np.uint8(np.clip(rgb,0,255))


def main():
    _,doc,binary=gl._read(GAME/"assets_external/design_pack_v1/humans/C10_Steward_Merrow.glb")
    node=next(n for n in doc["nodes"] if n.get("name")=="C10_MotionFittedAssembly")
    prim=next(p for p in doc["meshes"][node["mesh"]]["primitives"]
              if doc["materials"][p["material"]]["name"].endswith("_AuthoredClothesAtlas"))
    panels=selections(doc,binary,prim)
    pattern={"bones":[doc["nodes"][i]["name"] for i in doc["skins"][node["skin"]]["joints"]],
             "panels":[]}
    textiles=[]
    for i in range(3):
        panel, hem=cut(*panels[i],i)
        pattern["panels"].append(panel)
        textiles.append(textile(i,hem))
    with tempfile.TemporaryDirectory(prefix="merrow-office-wool-") as temp:
        path=Path(temp)/"cut.json"
        path.write_text(json.dumps(pattern,separators=(",",":")))
        image=Path(temp)/"tobacco_wool.png"
        Image.fromarray(np.concatenate(textiles,axis=1)).save(image)
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_office_coat.gd"),
                        "--",str(path),str(image)],check=True)


if __name__=="__main__":
    main()
