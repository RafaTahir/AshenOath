"""Diffuse hemispherical visibility over each permanent walkable district.

Use the Compatibility survey, never a player save. Trace from just above the
ground into the static part of the scene in Blender. The texture has no sun
direction, live fire, time or colour baked in. Moving actors, quest objects,
doors, work gear and mutable structures do not participate. Later light and
weather are still applied by Godot. The bake fits in one channel per zone.
"""
from pathlib import Path
import math
import os
import sys
import re
import time
import gc

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).parent))
from light_survey import arrays, FOLDER

# Fixed region geometry. Exclude high ceilings and the moving parts of
# otherwise static pieces, both in the stock and rebuilt versions.
BUILDING = re.compile(
    r"^(DressedVillageHouse|Greyfen(AuthoredDetailLayer|Shrine|MarketStall|AuthoredOathstone|Blacksmith|VillageDetail)"
    r"|LivingRiverSection|FirewoodStack|Cemetery(Carved|Fitted|Beveled)|CrowChapel|AnwenCareTable"
    r"|ValleyBeyond|GreyfenHorizonForest|GreyfenAuthoredFrontier|CemeteryDistant|AuthoredTreeBatch"
    r"|Wychwood(Distant|MemoryWitness|RouteBush)|DeadfallBatch|ConnectedRoads|WitnessOak"
    r"|AuthoredDetailBatch|WorldPropBatch|CampaignAuthoredFrontier|AshMillAuthoredShell|MillBay|Granary"
    r"|MillSouthYardDryBench|RoadCheckpoint|Burnt|Burned|Charred|Ruined|Hearth|WatchCrown|WatchLouvre"
    r"|Marsh|Bandit|Vargan(Authored|Gatehouse|Keep|Side|North|RecordHall)|InnerYard|CourtyardAuthored"
    r"|RecordHall(VaultWalls|VaultRibs|AuthoredArchive)|Archives|TombRib|Undercroft(StoneSide|StoneRear|AuthoredVault)|CommunityStore|CrofterRuin|EastFarmstead|WestFarmstead"
    r"|HartAuthoredWoodland|HartAuthoredLandscape|Choir(Wall|Pier|Crossing)|OpenRefuge|LandingKitchenShelter"
    r"|forest_rock|[NSEW]\w+erm|SallyPort|DeepWood|CastleWall|BrokenWall|Woodland)"
)
OMIT = re.compile(
    "Guest|Clue|Story|Lamp|Banner|Veil|CurtainLeaf|Fire|Shadow|Contact|Smoke|Ember|Ashes|BridgeWater|Flame|Ferry|"
    "TravelGate|Hinge|FoliageFX|Late|Seated|Chair|Ground|Ladder|Remnant|CartWheel|Pulley|Chain|Grant|Rope|SprayFX|"
    "Note|Candle|DoorLeaf|GraveEarth|Washed|Catch|Spark|Scatter|Reveal|SignTimber|Notice|RoadPreparation|"
    "CampaignGround|Lantern|Dialogue|Cutscene|Crowd|Boat|YardWater|ChapelBell|Grass|Pool|Falling|Farmyard|Sluice|Moving|Wheel|WindowGlass|Bunting|ThresholdLeaf"
)
ROOM = {"record_hall", "undercroft"}


def stationary(zone):
    batches, rates, ids = [], [], set()
    for name, mesh, material, layer, lo, hi, q, f in arrays(zone, limit=33):
        if not BUILDING.match(name) or OMIT.search(name):
            continue
        if hi[1] < .21 or lo[1] > 10 or (zone in ROOM and lo[1] > 3.7):
            continue
        if layer in ("contact", "ember", "candle", "water", "standard", "reed", "blood"):
            continue
        # Divest an otherwise 50m reception area of all far-distance leaves.
        tri = (q[f] if f is not None else q).reshape(-1, 3, 3)
        lower, upper = tri.min(1), tri.max(1)
        keep = (upper[:, 1] > .168) & (lower[:, 1] < (3.7 if zone in ROOM else 10.))
        keep &= (np.maximum(lower[:, [0, 2]], -upper[:, [0, 2]]) < 33).all(1)
        tri = tri[keep]
        if len(tri):
            names = name.split("#", 1)[0]
            ids.add(names)
            batches.append(tri)
            # Fine leaves are perforated. Let skylight through the crown,
            # preserving the tighter occlusion of the trunk and roots.
            tree = re.search(r"Tree|Forest|Thorn|RavineAsh|Oak", name)
            soft = bool(re.search(r"spray|Leaf|Leaves|frond|fern", layer, re.I))
            rates.append(np.where(tri[:, :, 1].min(1) > 1.38,
                                  .46 if (tree or soft) else 1.,
                                  .55 if soft else 1.).astype(np.float32))
    if not batches:
        raise ValueError("Empty scenery survey " + zone)
    triangles = np.concatenate(batches)
    weights = np.concatenate(rates).tolist()
    del batches, rates
    v = triangles.reshape(-1, 3)
    # Use Blender's native acceleration structure for the visibility query.
    indices = np.arange(len(v), dtype='i4').reshape(-1, 3).tolist()
    tree = BVHTree.FromPolygons(v.tolist(), indices, all_triangles=True)
    (FOLDER / (zone + ".receivers")).write_text("\n".join(sorted(ids))+"\n", "utf8")
    return tree, weights, len(triangles)


def bake(zone, width=224, samples=56):
    start = time.monotonic()
    tree, weights, nt = stationary(zone)
    # Pixel centres cover -28 to +28 metres. Height is the top of the
    # road, pavement and threshold layers, not the bottom of the river.
    cell = 56.0 / width
    directions = []
    for i in range(samples):
        phi = (i + .5) * 2.399963229728653
        r2 = (i + .5) / samples
        r = math.sqrt(r2)
        directions.append(Vector((math.sin(phi) * r, math.sqrt(1. - r2), math.cos(phi) * r)))
    out = np.empty((width, width), dtype=np.float32)
    cast = tree.ray_cast
    for iy in range(width):
        z = cell * (iy + .5) - 28
        for ix in range(width):
            x = cell * (ix + .5) - 28
            base = Vector((x, .109, z))
            stopped = 0.0
            for delta in directions:
                _, _, idx, metres = cast(base, delta, 10.)
                if idx is not None:
                    stopped += weights[idx] * (1. - metres * .084) / (1. + metres * .068)
            out[iy, ix] = stopped / samples
    # Reconstruction filter in the ground plane. Use a tighter kernel near
    # jambs and trunks. Keep soft sky for indented yards and canopies.
    smooth = out.copy()
    for k in range(2):
        for axis in (0, 1):
            smooth = (.23 * np.roll(smooth, 1, axis) + .54 * smooth + .23 * np.roll(smooth, -1, axis))
    out = np.clip(.3*out + .7*smooth, 0., 1.)
    rim = np.linspace(0.,1., 10)
    for side in (out, out.T):
        side[:10] *= rim[:, None]
        side[-10:] *= rim[::-1, None]
    # Quantising only this new field keeps its bandwidth below the precision
    # at which the ambient term can affect the final compatibility buffer.
    assert np.isfinite(out).all() and out.max() > .06
    np.rint(out * 255).astype(np.uint8).tofile(FOLDER / (zone+".sky"))
    print(zone, nt, *(round(float(t), 4) for t in (out.mean(),out.max())), round(time.monotonic()-start,2), 's', flush=True)
    gc.collect()


if __name__ == "__main__":
    todo = sys.argv[sys.argv.index("--")+1:]
    for name in todo or sorted(f.stem for f in FOLDER.glob("*.json")):
        bake(name)
