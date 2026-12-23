"""Check every runtime GLB without re-exporting geometry. Requires NumPy."""
from collections import Counter
import json
from pathlib import Path
import struct
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
TYPES = {5120: 'i1', 5121: 'u1', 5122: '<i2', 5123: '<u2', 5125: '<u4', 5126: '<f4'}
SIZES = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def audit(file):
    raw = file.read_bytes()
    magic, version, length, size, chunk = struct.unpack_from('<4s4I', raw)
    assert magic == b'glTF' and version == 2 and length == len(raw)
    doc = json.loads(raw[20:20+size])
    nodes = doc['nodes']
    errors = []

    def array(index):
        a = doc['accessors'][index]
        view = doc['bufferViews'][a['bufferView']]
        dtype = np.dtype(TYPES[a['componentType']])
        width = SIZES[a['type']]
        offset = 28 + size + view.get('byteOffset', 0) + a.get('byteOffset', 0)
        stride = view.get('byteStride', width * dtype.itemsize)
        data = np.ndarray((a['count'], width), dtype, raw, offset, (stride, dtype.itemsize))
        return data / np.iinfo(dtype).max if a.get('normalized') else data

    parents = {}
    for i, node in enumerate(nodes):
        for child in node.get('children', []):
            if child in parents or child >= len(nodes):
                errors.append('invalid hierarchy')
            parents[child] = i
    for i in range(len(nodes)):
        seen = set()
        while i in parents:
            if i in seen:
                errors.append('cycle')
                break
            seen.add(i)
            i = parents[i]
    joints = []
    for skin in doc.get('skins', []):
        names = [nodes[i].get('name', str(i)) for i in skin['joints']]
        joints.extend(names)
        if len(set(names)) != len(names):
            errors.append('repeated joint names')
        if 'inverseBindMatrices' in skin:
            bind = array(skin['inverseBindMatrices']).reshape(-1, 4, 4)
            if len(bind) != len(names) or not np.isfinite(bind).all() or (abs(np.linalg.det(bind)) < 1e-12).any():
                errors.append('invalid inverse binds')
    vertices = 0
    for node in nodes:
        if 'skin' not in node or 'mesh' not in node:
            continue
        count = len(doc['skins'][node['skin']]['joints'])
        for part in doc['meshes'][node['mesh']]['primitives']:
            attr = part['attributes']
            weights = np.zeros(len(array(attr['POSITION'])))
            vertices += len(weights)
            for k in attr:
                if k.startswith('JOINTS_'):
                    ids = array(attr[k])
                    w = array(attr[k.replace('JOINTS_', 'WEIGHTS_')])
                    if (ids >= count).any() or (w < 0).any() or not np.isfinite(w).all():
                        errors.append('invalid joint or weight')
                    weights += w.sum(axis=1)
            bad = int((abs(weights - 1) > 0.002).sum())
            if bad:
                errors.append(f'{bad} non-unit weights')
    for animation in doc.get('animations', []):
        for channel in animation['channels']:
            sampler = animation['samplers'][channel['sampler']]
            keys = array(sampler['input']).ravel()
            values = array(sampler['output'])
            if channel['target'].get('node', len(nodes)) >= len(nodes) or not np.isfinite(values).all() or not np.all(np.diff(keys) > 0):
                errors.append('invalid animation channel')
    return dict(model=str(file.relative_to(ROOT).as_posix()), joints=len(joints), weighted_vertices=vertices,
                clips=len(doc.get('animations', [])), issues=errors)


if __name__ == '__main__':
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument('--json', type=Path)
    args = parser.parse_args()
    results = [audit(f) for f in sorted((ROOT / 'assets').rglob('*.glb'))]
    if args.json:
        args.json.write_text(json.dumps(results, indent=2))
    print('GLBs', len(results), 'joint counts', Counter(r['joints'] for r in results))
    print('Weighted vertices', sum(r['weighted_vertices'] for r in results))
    for r in results:
        if r['issues']:
            print(r['model'], r['issues'])
    raise SystemExit(int(any(r['issues'] for r in results)))
