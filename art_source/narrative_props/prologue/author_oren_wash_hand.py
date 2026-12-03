"""Sculpt Oren's right hand and fit it to the washbasin or his yard brush.

Run with the art Python from the repository root:
  python art_source/narrative_props/prologue/author_oren_wash_hand.py [--setting yard]
The neutral retained hand topology supplies continuous finger webs and joints.
Oren has his own proportions, skin, nails, shirt, grip and basin-space fit.
"""
import argparse
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
GAME = REPO / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(REPO / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf

V = np.array
DIGITS = ("thumb", "index", "middle", "ring", "pinky")


def unit(v):
    return v / max(np.linalg.norm(v), 1.e-12)


def turn(axis, angle):
    x,y,z = unit(V(axis))
    skew = V([[0,-z,y],[z,0,-x],[-y,x,0]])
    return np.eye(3) + math.sin(angle)*skew + (1-math.cos(angle))*(skew@skew)


def mix(a,b,t):
    return (1-t)*V(a)+t*V(b)


def hand_frame(direction, roll):
    # +X runs up the sleeve, +Y across the back, +Z towards the thumb.
    arm = unit(V(direction))
    across = turn(arm, roll) @ unit(np.cross(arm, [0, 1, 0]))
    return np.column_stack((arm, np.cross(across, arm), across))


class Hand:
    def __init__(self, setting):
        self.setting = setting
        donor = GAME / "assets_external/design_pack_v1/humans/C12_Nera.glb"
        _,doc,raw = gltf._read(donor)
        self.nodes = doc["nodes"]
        self.named = {n["name"]:i for i,n in enumerate(self.nodes)}
        body = self.nodes[self.named["C12_MotionFittedAssembly"]]
        part = next(p for p in doc["meshes"][body["mesh"]]["primitives"]
                    if doc["materials"][p["material"]]["name"]=="Nera_MI_Peasant")
        def get(name):
            return np.asarray(gltf._accessor(doc,raw,part["attributes"][name]))
        self.skin = doc["skins"][body["skin"]]["joints"]
        self.slots = {node:i for i,node in enumerate(self.skin)}
        world = gltf._world_matrices(doc)
        self.wrist = np.asarray(world[self.named["hand_r"]]).reshape(4,4).T[:3,3]
        self.pivots = {i:self.young(np.asarray(world[i]).reshape(4,4).T[:3,3]) for i in self.skin}
        self.pose = {i:np.eye(4) for i in self.skin}
        xyz = get("POSITION")
        tris = np.asarray(gltf._accessor(doc,raw,part["indices"])).reshape(-1,3)
        keep = tris[np.all(xyz[tris,0] < self.wrist[0]+.052,axis=1)]
        chosen,indices = np.unique(keep,return_inverse=True)
        self.tris = indices.reshape(-1,3)
        self.pos = self.young(xyz[chosen])
        self.nor = get("NORMAL")[chosen].copy()
        self.nor /= V([.75,.81,.82])
        self.nor /= np.linalg.norm(self.nor,axis=1)[:,None]
        self.uv = get("TEXCOORD_0")[chosen]
        self.bones = get("JOINTS_0")[chosen].astype(int)
        self.weights = get("WEIGHTS_0")[chosen]
        self.weights /= self.weights.sum(axis=1,keepdims=True)
        self.fingers = {digit:self.digit(digit) for digit in DIGITS}

    def young(self,p):
        q=np.asarray(p)-self.wrist
        result=q*V([.805,.81,.82])
        # Shorten the distal part more than the palm and retain the fleshy
        # finger pads. This is not a uniform scale of an adult's hand.
        result[...,0]+=np.maximum(-q[...,0]-.075,0.)*.107
        result[...,1]*=1.+.055*np.clip((-q[...,0]-.064)/.050,0,1)
        return result

    def digit(self,name):
        chain=[self.named[f"{name}_0{i}_r"] for i in range(1,4)]
        leaf=self.named[name+"_04_leaf_r"]
        origin=self.pivots[chain[-1]]
        axis=unit(self.pivots[leaf]-origin)
        back=V([0.,.56,.83]) if name=="thumb" else V([0.,1.,.035])
        back=unit(back-axis*np.dot(axis,back))
        side=unit(np.cross(axis,back))
        slot=self.slots[chain[-1]]
        region=np.sum((self.bones==slot)*self.weights,axis=1)
        patch=self.tris[np.max(region[self.tris],axis=1)>.30]
        sample=self.pos[region>.36]
        distance=(sample-origin)@axis
        furthest=distance.max()
        # The farthest tip is between the nail and the fleshy contact pad.
        toe=sample[distance>furthest-.0029]
        pad=toe.mean(axis=0)-back*.0008
        projected=np.stack(((self.pos-origin)@axis,(self.pos-origin)@side),axis=1)
        return dict(name=name,chain=chain,origin=origin,axis=axis,back=back,side=side,
                    patch=patch,along=furthest,pad=pad,xy=projected)

    def bend(self,bone,axis,radians):
        pivot=self.pose[bone]@np.append(self.pivots[bone],1.)
        r=turn(axis,radians)
        transform=np.eye(4)
        transform[:3,:3]=r
        transform[:3,3]=pivot[:3]-r@pivot[:3]
        pending=[bone]
        while pending:
            node=pending.pop()
            if node in self.pose:
                self.pose[node]=transform@self.pose[node]
            pending.extend(self.nodes[node].get("children",[]))

    def pose_pad(self,finger,target):
        target=self.frame.T@(target-self.rest)
        chain=finger["chain"]
        for attempt in range(28):
            for node in reversed(chain):
                pad=(self.pose[chain[-1]]@np.append(finger["pad"],1.))[:3]
                pivot=(self.pose[node]@np.append(self.pivots[node],1.))[:3]
                a,b=unit(pad-pivot),unit(target-pivot)
                axis=np.cross(a,b)
                if np.linalg.norm(axis)>1e-6:
                    self.bend(node,axis,min(.18,math.atan2(np.linalg.norm(axis),np.dot(a,b))))

    def fit(self, basin_thumb=None):
        # Retain a soft curl in each finger before fitting the contact pads.
        for name,angles in (("index",(.46,.66,.19)),("middle",(.61,1.02,.60)),
                            ("ring",(.73,1.14,.65)),("pinky",(.82,1.19,.62))):
            for node,a in zip(self.fingers[name]["chain"],angles):
                self.bend(node,[0.,0.,1.],a)
        thumb=self.fingers["thumb"]
        if self.setting == "yard":
            # The brush is already part of the board. Pinch its wound neck as
            # Oren sets it down. Keep his wrist and sleeve off the painted bird.
            self.frame = hand_frame([.92, .23, .31], .44)
            neck = V([.037, .0037, .002])
            shaft = V([.086, .0023, .050])
            def handle(t):
                return neck + shaft*t + V([0., .0014*math.sin(math.pi*t), 0.])
            thumb_tip = handle(.142) + V([-.0010, .0034, .0036])
            self.rest = thumb_tip - self.frame @ V([-.076, -.030, .015])
            self.pose_pad(self.fingers["index"], handle(.207) + V([.0002, .0054, -.0026]))
            self.pose_pad(self.fingers["middle"], handle(.290) + V([.0021, .0032, -.0052]))
            self.pose_pad(self.fingers["ring"], V([.082, .0063, .003]))
            self.pose_pad(self.fingers["pinky"], V([.095, .0060, -.005]))
            lens = V([.030, .146, -.042])
        else:
            seat = turn([0.,1.,0.],.08)
            self.frame = hand_frame([.815, .245, .526], .81)
            thumb_tip = seat @ V([.02525,.00383,.01665])
            self.rest = thumb_tip - self.frame @ V([-.077,-.029,.013])
            # Keep the wrist and the bracing index at the rim; only the
            # thumb crosses the last letter and lifts to show the inscription.
            if basin_thumb is not None:
                thumb_tip = seat @ V(basin_thumb)
            self.pose_pad(self.fingers["index"], seat @ V([.03005,.00292,.00410]))
            lens = V([-.034,.242,.121])
        self.pose_pad(thumb,thumb_tip)
        end=thumb["chain"][-1]
        axis=unit(self.pose[end][:3,:3]@thumb["axis"])
        old=self.pose[end][:3,:3]@thumb["back"]
        view=self.frame.T@unit(lens-thumb_tip)
        old=unit(old-axis*np.dot(axis,old))
        view=unit(view-axis*np.dot(axis,view))
        twist=math.atan2(np.dot(np.cross(old,view),axis),np.dot(old,view))
        self.bend(end,axis,float(np.clip(twist,-1.02,1.02)))
        self.pose_pad(thumb,thumb_tip)
        matrices=np.asarray([self.pose[node] for node in self.skin])
        self.skinning=np.sum(matrices[self.bones]*self.weights[:,:,None,None],axis=1)
        self.final_pos=(np.einsum("nij,nj->ni",self.skinning[:,:3,:3],self.pos)+self.skinning[:,:3,3])@self.frame.T+self.rest
        self.final_nor=np.einsum("nij,nj->ni",np.linalg.inv(self.skinning[:,:3,:3]).transpose(0,2,1),self.nor)@self.frame.T
        self.final_nor/=np.linalg.norm(self.final_nor,axis=1)[:,None]

    def nail_surface(self,finger,s,d,lift):
        # Cast onto this digit's *actual* dorsal skin in bind space, then use
        # barycentric contact on the posed mesh. Nail and nail-bed never float.
        triangles=finger["patch"]
        pts=finger["xy"][triangles]
        ab,ac=pts[:,1]-pts[:,0],pts[:,2]-pts[:,0]
        q=V([s,d])-pts[:,0]
        det=ab[:,0]*ac[:,1]-ab[:,1]*ac[:,0]
        safe=np.where(np.abs(det)>1e-12,det,1.)
        u=(q[:,0]*ac[:,1]-q[:,1]*ac[:,0])/safe
        v=(ab[:,0]*q[:,1]-ab[:,1]*q[:,0])/safe
        bary=np.column_stack((1-u-v,u,v))
        valid=(np.min(bary,axis=1)>-.00005)&(np.abs(det)>1e-12)
        if np.any(valid):
            tri=triangles[valid]; bs=bary[valid]
            height=np.sum(np.einsum("nkd,d->nk",self.pos[tri],finger["back"])*bs,axis=1)
            best=int(np.argmax(height)); face=tri[best]; weights=bs[best]
        else:
            # At a rounded fingertip the support narrows before the free edge.
            # Withdraw to the closest skin triangle instead of extending a nail.
            score=np.maximum(0.,-bary).sum(axis=1)
            score[np.abs(det)<1e-12]=np.inf
            best=int(np.argmin(score)); face=triangles[best];weights=np.clip(bary[best],0,1)
            weights=weights/weights.sum()
        n=unit(weights@self.final_nor[face])
        return weights@self.final_pos[face]+n*lift,n


class Surface:
    def __init__(self):
        self.pos=[];self.norm=[];self.color=[];self.uv=[];self.tris=[]

    def grid(self,nx,ny,sample):
        first=len(self.pos)
        for row in range(ny+1):
            for col in range(nx+1):
                p,n,c,uv=sample(col/nx,row/ny)
                self.pos.append(p);self.norm.append(n);self.color.append(c);self.uv.append(uv)
        for row in range(ny):
            for col in range(nx):
                a=first+row*(nx+1)+col
                self.face(a,a+1,a+nx+2);self.face(a,a+nx+2,a+nx+1)

    def face(self,a,b,c):
        cross=np.cross(self.pos[b]-self.pos[a],self.pos[c]-self.pos[a])
        if np.dot(cross,cross)<1e-20:return
        if np.dot(cross,self.norm[a]+self.norm[b]+self.norm[c])>0:b,c=c,b
        self.tris.append((a,b,c))

    def packed(self):
        return {key:np.asarray(value).round(7).ravel().tolist() for key,value in
                (("pos",self.pos),("norm",self.norm),("uv",self.uv),("color",self.color),("idx",self.tris))}


def skin_surface(hand):
    result=Surface()
    result.pos=list(hand.final_pos);result.norm=list(hand.final_nor)
    # Smooth young skin with warmer contact pads and slight colour over the
    # moving joints. No adult tendons, age spots, jewelry or paint on the skin.
    palm=(1.-np.clip(hand.nor[:,1],-1.,1.))*.5
    distal=np.clip((-hand.pos[:,0]-.053)/.078,0.,1.)
    tint=palm*.36+distal*.22
    base=V([.772,.570,.446])
    color=base+(V([.851,.607,.515])-base)*tint[:,None]
    for name,f in hand.fingers.items():
        for node in f["chain"]:
            dist=np.sum(((hand.pos-hand.pivots[node])/V([.009,.025,.011]))**2,axis=1)
            color+=np.exp(-dist)[:,None]*V([.022,-.003,-.003])
    result.color=list(color)
    result.uv=list(hand.uv*4.)
    for a,b,c in hand.tris:result.face(int(a),int(b),int(c))
    return result


def nails(hand,nail,paint):
    for name,length,width in (("thumb",.0104,.00430),("index",.0091,.00365),
                              ("middle",.0097,.00383),("ring",.0090,.00352),("pinky",.0073,.00280)):
        finger=hand.fingers[name]
        tip=finger["along"]-.00155
        def face(u,v,black=False):
            side=2*u-1.
            # A smooth cuticle, near-parallel walls and a short free edge.
            breadth=width*(.70+.30*math.sin(math.pi*(.07+.87*v))**.65)
            station=tip-length+length*v + .00155*(1.-v)*side**2 - .00128*v*side**2
            if black:
                # Only a narrow, broken crescent underneath the distal lip;
                # one corner held a little more of Sella's black wagon paint.
                station+=.00015
            curve=.00022+.00021*math.sin(math.pi*v)*(1.-side*side)
            if black:curve=.00013
            p,n=hand.nail_surface(finger,station,side*breadth,curve)
            warm=mix((.833,.645,.575),(.887,.729,.642), min(1.,.2+v*.38+.55*max(0,(v-.86)/.14)))
            return p,n,(V([.116,.103,.093]) if black else warm),(u,v)
        nail.grid(16,13,lambda u,v:face(u,v))
        if name=="thumb":
            def crescent(u,v):
                # This shallow crescent tucks just under the translucent free edge.
                x=.09+.72*u
                h=.970+.014*math.sin(u*5.) + v*(.035+.045*math.sin(math.pi*u))
                return face(x,h,True)
            paint.grid(20,3,crescent)


def shirt(hand,sleeve,thread):
    # Cloth enters from beyond the frame. The rolled cuff is open at the
    # wrist, with doubled linen, a pressed turn and a few retained whip stitches.
    def radial(axis,r1,r2):
        return V([0.,r1*math.cos(axis),r2*math.sin(axis)])
    def cloth(x,theta,ry,rz):
        fold=.0016*math.cos(5.*theta+6*x)+.0010*math.sin(9*theta-8*x)
        offset=radial(theta,ry+fold,rz+fold)
        p=hand.rest+hand.frame@V([x,.15*x+.0012*math.sin(2*theta),-.10*x])+hand.frame@offset
        n=unit(hand.frame@unit(radial(theta,1./ry,1./rz)))
        return p,n
    def shell(u,v):
        a=math.tau*u; x=.020+.325*v+.0011*math.sin(a*3)
        ry=.023+.018*v
        rz=.031+.017*v
        p,n=cloth(x,a,ry,rz)
        shade=.05*math.cos(a*5.+v*3)+.035*math.cos(a*2.-.8)
        return p,n,V([.589,.563,.484])+shade,(u*3.,v*6.)
    sleeve.grid(48,21,shell)
    rows=[(-.002,.022,.028),(-.001,.0242,.0316),(.0012,.0255,.0331),
          (.004,.0244,.0324),(.017,.0258,.0338),(.0215,.0262,.0341),
          (.0235,.0270,.0350),(.0258,.0261,.0342),(.0275,.0248,.0326)]
    def band(u,v):
        a=math.tau*u
        i=min(len(rows)-2,int(v*(len(rows)-1)))
        x,ry,rz=mix(rows[i],rows[i+1],v*(len(rows)-1)-i)
        p,n=cloth(x+.0017*math.sin(a+.25)+.00065*math.sin(3*a),a,ry,rz)
        worn=.5+.5*math.sin(3*a+v*.44)
        c=mix((.634,.595,.499),(.735,.688,.570),.36*worn+.22)
        if i in (0,7):c*=.88
        return p,n,c,(u*3.,v*.52)
    sleeve.grid(56,len(rows)-1,band)
    # Short, understated stitch lengths on the turned-back face of the cuff.
    for k in range(36):
        def stitch(u,v,k=k):
            a=math.tau*(k+.18+.40*u)/36
            x=.0186+.0017*math.sin(a+.25)+.00065*math.sin(3*a)+.00034*(2*v-1)+.00045*u
            p,n=cloth(x,a,.0263,.0343)
            return p,n,V([.739,.694,.578]),(u,v)
        thread.grid(3,1,stitch)


def fingers_and_paint(hand):
    surfaces = {"skin": skin_surface(hand), "nail": Surface(), "wet_paint": Surface()}
    nails(hand, surfaces["nail"], surfaces["wet_paint"])
    return surfaces


def washbasin_poses(base):
    # The L occupies pixels 304..332 on the original 512-square face.
    # With its authored UV span this puts the letter at about (7, 16) mm.
    poses = {}
    for name, pad in (("LastLetter", (.0084, .0050, .0154)),
                      ("ThumbLift", (.0150, .0128, .0181))):
        hand = Hand("basin")
        hand.fit(pad)
        change = {}
        for key, surface in fingers_and_paint(hand).items():
            change[key] = {}
            for field in ("pos", "norm"):
                delta = np.asarray(getattr(surface, field)) - np.asarray(getattr(base[key], field))
                change[key][field] = delta.round(7).ravel().tolist()
        poses[name] = change
    return poses


def bake(godot,setting):
    hand = Hand(setting)
    hand.fit()
    surfaces = fingers_and_paint(hand)
    surfaces.update({"turned_flax": Surface(), "cuff_stitches": Surface()})
    shirt(hand, surfaces["turned_flax"], surfaces["cuff_stitches"])
    with tempfile.TemporaryDirectory(prefix="ao-oren-hand-") as folder:
        tmp=Path(folder)
        (tmp/"project.godot").write_text("config_version=5\n",encoding="utf-8")
        (tmp/"hand.json").write_text(json.dumps({k:s.packed() for k,s in surfaces.items()},separators=(",",":")))
        if setting == "basin":
            (tmp/"thumb.json").write_text(json.dumps(washbasin_poses(surfaces), separators=(",", ":")))
        # Low-contrast dry yarn, smoother across a freshly washed palm.
        y,x=np.mgrid[0:96,0:96]
        noise=np.random.default_rng(115).normal(0,1,(96,96))
        skin=245+2*noise+1.5*np.cos(math.tau*(2*x+y)/24.)
        warp=np.sin(math.tau*x/4.);weft=np.cos(math.tau*y/6.)
        check=(x//4+y//6)%2==0
        linen=235+np.where(check,7*warp+3*weft,7*weft+3*warp)+2.8*noise
        for name,pixels in (("skin",skin),("linen",linen)):
            Image.fromarray(np.clip(pixels,0,255).astype(np.uint8)).save(tmp/(name+".png"))
        resource = "oren_brush_hand.res" if setting == "yard" else "oren_washbasin_hand.res"
        out=GAME/"assets/narrative_props/prologue"/resource
        subprocess.run([godot,"--headless","--path",str(tmp),"--script",str(HERE/"cook_oren_wash_hand.gd"),"--",str(out)],check=True)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",default="godot")
    parser.add_argument("--setting", choices=("basin", "yard"), default="basin")
    args = parser.parse_args()
    bake(args.godot, args.setting)
