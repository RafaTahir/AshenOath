"""Tailor Rook's fitted cart coat from the published C02 bind mesh.

Blender --background --factory-startup --python author_cart_coat.py -- /tmp/rook-coat.json
The editable .blend retains the original joint names. The temporary pattern is
the input to bake_cart_coat.gd, which binds the asset to Rook's native skin.
"""
import json
import math
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"
MODEL = GAME / "assets_external/design_pack_v1/humans/C02_Rook.glb"
# Dried, dyed wool; the carrying shoulder has a visibly darker second layer.
REED = (104, 121, 87)
SUN = (133, 146, 102)
MOSS = (65, 84, 65)
FOLD = (50, 64, 50)
FLAX = (181, 166, 132)
BROWN = (105, 91, 69)
AXIS = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))


def blend(a, b, t):
    return tuple(i + (j - i) * t for i, j in zip(a, b))


class Donor:
    def __init__(self):
        encoded = MODEL.read_bytes()
        size = struct.unpack_from("<I", encoded, 12)[0]
        self.gltf = json.loads(encoded[20:20 + size])
        self.data = encoded[28 + size:]
        skin = self.gltf["skins"][0]
        self.joints = skin["joints"]
        self.names = [self.gltf["nodes"][idx]["name"] for idx in self.joints]
        self.binds = self.read(skin["inverseBindMatrices"])
        self.points, self.bones, self.weights, self.tris = [], [], [], []
        for section in self.gltf["meshes"][0]["primitives"]:
            material = self.gltf["materials"][section["material"]]["name"]
            if "AuthoredClothes" not in material and "MI_Peasant" not in material:
                continue
            attrs = section["attributes"]
            offset = len(self.points)
            self.points.extend(Vector(v) for v in self.read(attrs["POSITION"]))
            self.bones.extend(self.read(attrs["JOINTS_0"]))
            self.weights.extend(self.read(attrs["WEIGHTS_0"]))
            ix = [v[0] + offset for v in self.read(section["indices"])]
            self.tris.extend(tuple(ix[i:i+3]) for i in range(0, len(ix), 3))
        self.tree = BVHTree.FromPolygons(self.points, self.tris, all_triangles=True)

    def read(self, idx):
        a = self.gltf["accessors"][idx]
        view = self.gltf["bufferViews"][a["bufferView"]]
        width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        kind = {5121: "B", 5123: "H", 5125: "I", 5126: "f"}[a["componentType"]]
        fmt = "<" + str(width) + kind
        offset = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = view.get("byteStride", struct.calcsize(fmt))
        return [struct.unpack_from(fmt, self.data, offset + i*stride) for i in range(a["count"])]

    def pick(self, origin, outward, lift):
        at, n, tri, _ = self.tree.ray_cast(origin, -outward, 0.9)
        if at is None:
            # Finger-width edges may land just beyond the sleeve silhouette.
            # The nearest point has the same inherited weights as the garment.
            at, n, tri, _ = self.tree.find_nearest(origin - outward * 0.18)
        if n.dot(outward) < 0:
            n.negate()
        corners = self.tris[tri]
        a, b, c = [self.points[i] for i in corners]
        ab, ac, p = b-a, c-a, at-a
        aa, cc, bc = ab.dot(ab), ac.dot(ac), ab.dot(ac)
        det = aa*cc - bc*bc
        u = (cc*ab.dot(p)-bc*ac.dot(p))/det if abs(det) > 1e-15 else 0
        v = (aa*ac.dot(p)-bc*ab.dot(p))/det if abs(det) > 1e-15 else 0
        weights = {}
        for i, fraction in zip(corners, (1-u-v, u, v)):
            for joint, weight in zip(self.bones[i], self.weights[i]):
                if weight > 0:
                    weights[joint] = weights.get(joint, 0.) + max(0., fraction) * weight
        weights = sorted(weights.items(), key=lambda item: -item[1])[:4]
        total = sum(w for _, w in weights)
        return at + outward * lift, n, [(int(j), w/total) for j, w in weights]

    def plane(self, x, y, facing, lift):
        outward = Vector((0, 0, facing))
        return self.pick(Vector((x, y, facing*.43)), outward, lift)

    def sleeve(self, x, angle, lift):
        radial = Vector((0, math.sin(angle), math.cos(angle)))
        center = Vector((x, 1.448, -.071))
        return self.pick(center + radial*.16, radial, lift)


class Coat:
    def __init__(self):
        self.body = Donor()
        self.pos, self.norm, self.uv, self.skin, self.tris, self.colors = [], [], [], [], [], []
        self.pieces = {}

    def vertex(self, sample, uv):
        p, n, weights = sample
        self.pos.append(tuple(p))
        self.norm.append(tuple(n))
        self.uv.append(uv)
        self.skin.append(weights)
        return len(self.pos)-1

    def face(self, a, b, c, color):
        pa, pb, pc = (Vector(self.pos[i]) for i in (a,b,c))
        cross = (pb-pa).cross(pc-pa)
        if cross.length_squared < 1e-17:
            return
        if cross.dot(Vector(self.norm[a])+Vector(self.norm[b])+Vector(self.norm[c])) < 0:
            b, c = c, b
        self.tris.append((a,b,c))
        self.colors.append(tuple(round(max(0,min(255,i))) for i in color))

    def piece(self, name, nx, ny, sample, dye, width, length):
        start = len(self.pos)
        grid = []
        for row in range(ny+1):
            v = row/ny
            grid.append([self.vertex(sample(col/nx, v), (width*col/nx*9, length*v*9)) for col in range(nx+1)])
        for row in range(ny):
            for col in range(nx):
                a,b = grid[row][col:col+2]
                c,d = grid[row+1][col:col+2]
                tone = dye((col+.5)/nx, (row+.5)/ny)
                self.face(a,b,d,tone)
                self.face(a,d,c,tone)
        self.pieces[name] = (start, len(self.pos))

    def tailored(self):
        def back(u, v, lift=0):
            x = (u-.5) * (.275 + .043*v)
            upper = 1.513 - .021 * (2*u-1)**2
            hem = 1.325 + .047 * abs(2*u-1)
            depth = .005 + .004*math.sin(math.pi*u)**2 + .003*v
            return self.body.plane(x, (1-v)*upper+v*hem, -1, depth+lift)
        def wool(u,v):
            return blend(REED, SUN, .08 + .085*math.sin(5*math.pi*u+.7*v)**2)
        self.piece("Back • reed wool yoke", 18, 11, back, wool, .30,.18)
        self.piece("Back • lapped storm seam", 20, 2, lambda u,v:back(u,.927+.073*v,.002),
                   lambda u,v: blend(MOSS,REED, .12 if v<.5 else .37), .30,.014)
        for side in (-1,1):
            def shoulder(u,v,side=side):
                x=side*(.137+.177*u)
                theta=(-.40+.16*u) + v*(math.pi+.68-.18*u)
                return self.body.sleeve(x,theta,.005+.007*math.sin(math.pi*v)**2+.003*(1-u))
            self.piece("Shoulder cap "+str(side), 12, 20, shoulder, wool,.175,.32)
            self.piece("Shoulder welt "+str(side),2,20,
                       lambda u,v:shoulder(.94+.06*u,v), lambda u,v:blend(MOSS,REED,.28),.01,.32)
            def front(u,v,side=side,lift=0):
                x0=.058-.035*v+.010*math.sin(v*math.pi)
                x1=.145-.016*v+.020*math.sin(v*math.pi)
                x=side*(x0*(1-u)+x1*u)
                top=1.51-.019*u
                bottom=1.168 + .059*u + .018*(1.-u)**2
                y=top*(1-v)+bottom*v
                return self.body.plane(x,y,1,.005+.004*math.sin(math.pi*u)**2+lift)
            self.piece("Cutaway breast "+str(side),9,18,front,wool,.10,.32)
            self.piece("Rolled facing "+str(side),3,18,
                       lambda u,v:front(.12*u,v,lift=.0028),lambda u,v:blend(MOSS, SUN,.46*u),.012,.32)
            def skirt(u,v,side=side,lift=0):
                x=side*((.039+.014*v)+(.100+.012*v)*u)
                upper=1.011-.008*u
                hem=.858+.030*math.cos(u*math.pi)+.016*u
                return self.body.plane(x,upper*(1-v)+hem*v,1,.006+v*.005+lift)
            self.piece("Split coat skirt "+str(side),10,12,skirt,
                       lambda u,v:blend(REED,MOSS,.25+.25*v+.09*math.sin(math.pi*3*u)**2),.11,.14)
            self.piece("Bound skirt hem "+str(side),12,2,lambda u,v:skirt(u,.925+.075*v,lift=.002),
                       lambda u,v:blend(MOSS,BROWN,.28),.11,.012)
            cuff_start=.411 if side<0 else .429
            def cuff(u,v,side=side,start=cuff_start,lift=0):
                theta=math.tau*v
                x=side*(start+.049*u+.003*math.cos(theta)*u)
                return self.body.sleeve(x,theta,.005+.004*math.sin(math.pi*u)+lift)
            self.piece("Turned work cuff "+str(side),7,22,cuff,
                       lambda u,v:blend(MOSS,FLAX,.29+.26*u) if side<0 else blend(REED,SUN,.17+.34*u),.05,.25)
            self.piece("Cuff binding "+str(side),2,22,lambda u,v:cuff(.88+.12*u,v,lift=.0014),
                       lambda u,v:blend(FLAX,BROWN,.40),.006,.25)
        # The carrying-side reinforcement goes only across the top of the sleeve,
        # with a curved seam instead of a flat, painted rectangle.
        def loadpad(u,v,lift=0):
            x=.145+.130*u+.007*math.sin(math.pi*v)
            theta=-.39+.16*u + (math.pi+.42-.35*u)*v
            return self.body.sleeve(x,theta,.016+.004*math.sin(math.pi*v)**2+lift)
        self.piece("Carrying shoulder • replacement wool",13,21,loadpad,
                   lambda u,v:blend(MOSS, REED,.15+.18*math.sin(math.pi*v)**2+.06*math.cos(u*math.pi*3)),.135,.32)
        self.piece("Load pad • turned edge",3,22,lambda u,v:loadpad(.92+.08*u,v,.0025),
                   lambda u,v:blend(FOLD, BROWN,.23+.20*u),.011,.30)
        for i in range(15):
            self.piece("Load pad saddle stitch %02d"%i,1,1,
                       lambda u,v,i=i:loadpad(.933+.026*u + .018*v, .035+i*.061+v*.025,.0037),
                       lambda u,v:blend(FLAX,BROWN,.31),.003,.008)
        for i in range(9):
            self.piece("Back seam darn %02d"%i,1,1,
                       lambda u,v,i=i:back(.085+i*.045+u*.009+v*.012,.943+.046*v,.0048),
                       lambda u,v:blend(FLAX,REED,.41),.003,.007)
        # Two points where the thinner flax shirt faces out of the coat's open neck.
        for side in (-1,1):
            def shirt(u,v,side=side):
                outer=.054+.024*(1-v)
                inner=.042+.002*v
                return self.body.plane(side*(inner*(1-u)+outer*u),1.513-v*(.055+.037*(1-u)),1,.010)
            self.piece("Linen return "+str(side),5,8,shirt,
                       lambda u,v:blend(FLAX,BROWN,.08+.20*u),.035,.085)

    def save(self, packet):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.preferences.filepaths.save_version=0
        mesh=bpy.data.meshes.new("Rook • cart coat pattern")
        mesh.from_pydata([tuple(AXIS@Vector(v)) for v in self.pos],[],self.tris)
        mesh.update()
        coat=bpy.data.objects.new("C02 • cart coat, cut and repaired",mesh)
        bpy.context.collection.objects.link(coat)
        pigment=mesh.color_attributes.new(name="DyedWool",type="BYTE_COLOR",domain="CORNER")
        uv=mesh.uv_layers.new(name="Cloth grain")
        for face,col in zip(mesh.polygons,self.colors):
            face.use_smooth=True
            for loop in face.loop_indices:
                pigment.data[loop].color_srgb=tuple(c/255 for c in col)+(1.,)
                uv.data[loop].uv=self.uv[mesh.loops[loop].vertex_index]
        mat=bpy.data.materials.new("Rook • wool and flax")
        mat.use_nodes=True
        attr=mat.node_tree.nodes.new("ShaderNodeVertexColor")
        attr.layer_name="DyedWool"
        bsdf=mat.node_tree.nodes.get("Principled BSDF")
        mat.node_tree.links.new(attr.outputs["Color"],bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value=.93
        mesh.materials.append(mat)
        arm=bpy.data.armatures.new("C02 • fitted bind")
        rig=bpy.data.objects.new("C02 fit skeleton",arm)
        bpy.context.collection.objects.link(rig)
        bpy.context.view_layer.objects.active=rig
        rig.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        for name,packed in zip(self.body.names,self.body.binds):
            inverse=Matrix([packed[i*4:i*4+4] for i in range(4)]).transposed()
            local=inverse.inverted()
            bone=arm.edit_bones.new(name)
            bone.head=AXIS@local.translation
            bone.tail=bone.head+(AXIS@local.to_3x3().col[1]).normalized()*.06
            bone.align_roll(AXIS@local.to_3x3().col[2])
        ids={n:i for i,n in enumerate(self.body.joints)}
        for i,node in enumerate(self.body.joints):
            for child in self.body.gltf["nodes"][node].get("children",[]):
                if child in ids:
                    arm.edit_bones[self.body.names[ids[child]]].parent=arm.edit_bones[self.body.names[i]]
        bpy.ops.object.mode_set(mode="OBJECT")
        used={j for w in self.skin for j,amt in w if amt>0}
        groups={j:coat.vertex_groups.new(name=self.body.names[j]) for j in sorted(used)}
        for i,weights in enumerate(self.skin):
            for joint,w in weights:
                if w>0: groups[joint].add([i],w,"REPLACE")
        for name,(first,end) in self.pieces.items():
            if "stitch" not in name and "darn" not in name:
                coat.vertex_groups.new(name="Pattern / "+name).add(list(range(first,end)),1.0,"REPLACE")
        mod=coat.modifiers.new("Original C02 bind","ARMATURE")
        mod.object=rig
        coat.parent=rig
        rig.hide_set(True)
        bpy.context.view_layer.objects.active=coat
        coat.select_set(True)
        bpy.ops.wm.save_as_mainfile(filepath=str(HERE/"RookCartCoat.blend"),compress=True)
        packet.write_text(json.dumps({"positions":self.pos,"normals":self.norm,"uv":self.uv,"skin":self.skin,
                                     "triangles":self.tris,"colors":self.colors,"joints":self.body.names},separators=(",",":")))

if __name__ == "__main__":
    garment=Coat()
    garment.tailored()
    garment.save(Path(sys.argv[sys.argv.index("--")+1]))
