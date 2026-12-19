"""Blender narrow-phase check on the actual Godot shoulder mounts.

Run after district.gd <label> quality kit. All carried props are rigid
children of spine_03. road_kit.gd captures their assembled vertices in
that one frame so a hit here would persist across all spine poses.
The two housings are hollow near their mouths but have a blind interior.
Compare against other props, never a sword against its own lining.
"""
import os
from pathlib import Path
from itertools import combinations
import sys
import numpy as np
from mathutils.bvhtree import BVHTree


def carried(label):
    root = Path(os.environ['AO_STUDIO']) / 'out'
    result = {}
    for file in sorted(root.glob(label + '-*.faces')):
        name = file.stem[len(label)+1:]
        xyz = np.frombuffer(file.with_suffix('.bin').read_bytes(), '<f4').reshape((-1, 3))
        faces = np.frombuffer(file.read_bytes(), '<i4').reshape((-1, 3))
        if not len(xyz) or not len(faces) or faces.max() >= len(xyz) or faces.min() < 0:
            raise ValueError('Incomplete inspection geometry in ' + name)
        result[name] = (xyz, faces)
    if len(result) != 6:
        raise ValueError('Expected a quiver, bow, two housings and two carried blades')
    return result


def inspect(geometry):
    trees = {key: BVHTree.FromPolygons(p.tolist(), f.tolist(), all_triangles=True)
             for key, (p, f) in geometry.items()}
    pairs = 0
    failed = {}
    for a, b in combinations(trees, 2):
        if a.split('-')[0] == b.split('-')[0]:
            continue
        pairs += 1
        hits = trees[a].overlap(trees[b])
        if hits:
            failed[a, b] = len(hits)
    return pairs, failed


if __name__ == '__main__':
    name = sys.argv[sys.argv.index('--')+1]
    count, contacts = inspect(carried(name))
    print(name, count, 'cross-prop comparisons', len(contacts), 'overlaps', contacts)
    if contacts:
        raise ValueError('Adjust the identified shoulder mounts and reinspect')
