"""Compare carried equipment to Kael's actual moving, morphing surfaces.

From the art folder in Blender, pass the district kit/steps label after --.
A second label can add a separate dialogue pass in exactly the same mount.
No engine timings can be inferred from the instrumented viewer.
"""
import json
from pathlib import Path
import os
import sys

import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit_clearance import carried

OUT = Path(os.environ['AO_STUDIO']) / 'out'


def tree(points, triangles):
    return BVHTree.FromPolygons(points.tolist(), triangles.tolist(), all_triangles=True)


class Cloth:
    def __init__(self, prefix, part, entry):
        count, width = entry['count'], entry['unit']
        self.relative = entry['relative']
        self.labels = entry['labels']
        self.name = part
        with (OUT / (prefix + '-' + part + '.verts')).open('rb') as f:
            def read(dtype, amount, cols):
                raw = np.fromfile(f, dtype=dtype, count=amount)
                if raw.size != amount:
                    raise ValueError(part)
                return raw.reshape((-1, cols))
            self.verts = read('<f4', count * 3, 3)
            self.joints = read('<i4', count * width, width)
            self.weights = read('<f4', count * width, width)
            self.faces = read('<i4', entry['indices'], 3)
            self.morphs = [read('<f4', count * 3, 3) for _ in range(entry['morphs'])]
            if f.read(1):
                raise ValueError('Unexpected trailing data for '+part)
        self.joint = self.joints[np.arange(count),self.weights.argmax(1)]
        if self.faces.max() >= count or self.faces.min() < 0:
            raise ValueError('Triangle out of range in '+part)

    def pose(self, prefix, gains):
        file = OUT / (prefix + '-' + self.name + '.joint')
        frames = np.fromfile(file, '<f4').reshape((len(self.labels),4,3))
        shape = self.verts.copy()
        for weight, delta in zip(gains, self.morphs, strict=True):
            if weight:
                shape += weight * (delta if self.relative else delta - self.verts)
        blend = np.einsum('ij,ijkl->ikl', self.weights, frames[self.joints])
        result = np.einsum('ij,ijk->ik', shape, blend[:,:3,:]) + blend[:,3,:]
        if not np.isfinite(result).all():
            raise ValueError('Nonfinite skin '+self.name)
        return result


def capture(label):
    prefix = label + '-rig'
    doc = json.loads((OUT / (prefix+'.json')).read_bytes())
    parts = {k: Cloth(prefix,k,v) for k,v in doc['bind'].items()}
    for key, snap in doc['poses'].items():
        if not snap['quiver']:
            continue
        posed = {}
        for k, gains in snap['parts'].items():
            piece = parts[k]
            posed[k] = (piece, piece.pose(prefix+'-'+key,gains))
        if not posed:
            raise ValueError('No surfaces in '+key)
        yield key,snap,posed


def inspect(rigid, label):
    equipment = {}
    for k,(p,t) in rigid.items():
        if not k.startswith(('KaelStowedBow-', 'KaelQuiverBackEquipment-')):
            continue
        key = 'bow' if 'Bow-' in k else 'quiver'
        equipment[key] = (tree(p,t), p.min(0), p.max(0))
    if set(equipment) != {'bow','quiver'}:
        raise ValueError('Missing equipment capture')
    results = {}
    for name, detail, skins in capture(label):
        contact = []
        for prop,(bvh,low,high) in equipment.items():
            if not detail[prop]:
                continue
            for part,(surface,v) in skins.items():
                if np.any(v.min(0)>high) or np.any(v.max(0)<low):
                    continue
                mesh = tree(v,surface.faces)
                hits = mesh.overlap(bvh)
                if not hits:
                    continue
                rows = np.unique(surface.faces[[tri for tri,_ in hits]].ravel())
                bones = {surface.labels[i] for i in surface.joint[rows]}
                contact.append(dict(prop=prop, part=part, bones=sorted(bones), intersections=len(hits)))
        results[name] = dict(surfaces=sorted(skins), bow=detail['bow'], contacts=contact)
    if not results:
        raise ValueError('No visible quiver in '+label)
    return results


def main(tags):
    rigid = carried(tags[0])
    results = {key:inspect(rigid,key) for key in tags}
    for key, poses in results.items():
        print(key,len(poses),'visible poses')
        for prop in ('bow','quiver'):
            hits = [h for pose in poses.values() for h in pose['contacts'] if h['prop']==prop]
            print(prop, sum(p['bow'] if prop=='bow' else 1 for p in poses.values()),
                  'instances,', len(hits),'contact groups', sorted({h['part'] for h in hits}))
    path = OUT / (tags[0]+'-wear.json')
    path.write_text(json.dumps(results,indent=2)+'\n',encoding='utf8')


if __name__ == '__main__':
    main(sys.argv[sys.argv.index('--')+1:])
