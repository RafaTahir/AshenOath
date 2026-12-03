"""Sella at the Wychwood cart. Repose the same right hand/cuff she wore at the gate.

A single native static mesh carries actual grip and cloth contact points. The
shawl is supported by the ground and the clothed figure, with one free corner
drawn up into the hand. Coordinates in metres, with the near verge at +Z.
"""
from pathlib import Path
import json
import math
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/"art_source/narrative_props/prologue"))
import author_sella_gate as gate

V=np.asarray
UP=gate.UP
TAU=math.tau
unit=gate.unit
OUT=gate.GAME/"assets/narrative_props/wychwood/sella_with_the_shawl.res"


def spline(points,step=5):
    p=V(points);out=[]
    for i in range(len(p)-1):
        a,b,c,d=p[max(i-1,0)],p[i],p[i+1],p[min(i+2,len(p)-1)]
        for t in np.linspace(0.,1.,step,endpoint=False):
            out.append(.5*(2*b+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t))
    return V([*out,p[-1]])


class Hand(gate.Pose):
    def __init__(self,source):
        self.base=source;self.p=source.pivots
        self.r,self.at={},{}
        shoulder=V([-.192,.162,-.035])
        lie=gate.turn(UP,-.30)@gate.turn(gate.FRONT,-.39)@gate.turn(gate.SIDE,1.39)
        self.r["pelvis"]=lie
        self.at["pelvis"]=shoulder+gate.SCALE*lie@(self.p["pelvis"]-self.p["upperarm_r"])
        self.limb("upperarm","lowerarm","hand","r",[-.115,.063,.272],[-.90,-.55,.12])
        palm=gate.transfer(-gate.SIDE,UP,[.79,.015,.61],[-.11,.94,.21])
        self.orient("hand_r",palm)
        body=source.parts["Superhero_Female"]
        self.pads={f:self.pad(body,f) for f in gate.DIGITS}
        for digit,flex in (("index",(.44,.80,.62)),("middle",(.55,.89,.69)),
                           ("ring",(.61,.92,.67)),("pinky",(.68,.85,.62))):
            for j,angle in enumerate(flex):
                joint=f"{digit}_0{j+1}_r"
                self.orient(joint,self.rotation(self.base.parent[joint])@gate.turn(gate.FRONT,angle))
        self.axis=unit(palm@(-gate.SIDE))
        self.dorsal=unit(palm@UP)
        contact=self.seats()[0]+self.dorsal*.006-self.axis*.005
        self.reach("thumb",contact)
        # Let the soft undersides touch the leaves. Translate the pose together,
        # keeping the same relative cuff, tendon, thumb and finger contacts.
        hand_points=body["POSITION"]
        chosen=(hand_points[:,0]<-.61)&(hand_points[:,1]>1.25)
        position=self.skin(body,hand_points)[chosen]
        lift=.0075-float(position[:,1].min())
        for k in self.at:self.at[k]=self.at[k]+UP*lift

    def seats(self):
        seats=[]
        for digit in ("index","middle","ring","pinky"):
            middle=self.origin(digit+"_02_r")
            end=self.place(digit+"_03_r",self.pads[digit])
            seats.append(.45*middle+.55*end-self.dorsal*.0013)
        return V(seats)


def limb(fig,pose,female,peasant):
    body=female.parts["Superhero_Female"]
    v=body["POSITION"]
    tri=body["tri"]
    visible=(v[:,0]<-.596)&(v[:,1]>1.25)
    fig.add("hands",pose.skin(body,v),tri[visible[tri].all(axis=1)],body["TEXCOORD_0"])
    part=peasant.parts["Female_Peasant_Arms"]
    v=part["POSITION"].copy()
    tri=part["tri"]
    keep=(v[:,0]<-.180)&(v[:,0]>-.652)
    # Same cloth allowance at the elbow and taper into her original turned cuff.
    axis=np.interp(abs(v[:,0]),[.14,.40,.59,.66],[1.425,1.417,1.419,1.418])
    ease=1.04+.11*np.exp(-((abs(v[:,0])-.44)/.14)**2)
    v[:,1]=axis+(v[:,1]-axis)*ease
    v[:,2]=-.054+(v[:,2]+.054)*ease
    fig.add("sleeves",pose.skin(part,v),tri[keep[tri].all(axis=1)],part["TEXCOORD_0"])
    w=pose.p["hand_r"]
    def cuff(t,a,lift=0):
        return pose.place("lowerarm_r",[-(.596+.042*t),w[1]+(.0295-.006*t+lift)*math.sin(a),
                                      w[2]+(.0345-.006*t+lift)*math.cos(a)])
    fig.rings("cuffs",[[cuff(t,a) for a in np.linspace(0,TAU,33)] for t in np.linspace(0,1,8)],2)
    for t in [.08,.90]:
        path=[cuff(t,a,.0008) for a in np.linspace(0,TAU,33)]
        fig.cord("flax welt",path,[.00065]*len(path),.72,6)


def cover_point(u,t):
    # The shawl falls over the turned-away head, shoulder and the nearer hip;
    # the ordinary brown skirt continues underneath and into the bracken.
    z=.226-1.303*t
    c=-.184+.362*t+.032*math.sin(1.45*math.pi*t)
    width=np.interp(t,[0,.10,.24,.39,.53,.70,1],[.041,.136,.218,.275,.245,.218,.126])
    height=np.interp(t,[0,.085,.13,.18,.24,.31,.45,.52,.64,.79,1],[.015,.120,.173,.165,.190,.217,.183,.153,.172,.145,.052])
    x=c+u*width
    raised=max(0,1-abs(u)**2.28)**.64
    fold=(.012*math.sin(u*12.8+t*5)+.007*math.cos(u*24.5-t*8))*raised
    return V([x,.009+raised*height+fold*math.sin(t*math.pi)**.52,z+.016*u*math.sin(3.*t)])


def panel(fig,name,fn,us,ts):
    pts=[];uv=[];tri=[]
    for j,t in enumerate(ts):
        for i,u in enumerate(us):
            pts.append(fn(u,t));uv.append([u*1.8,t*3.])
            if i and j:
                k=j*len(us)+i
                # Across runs to +X, length toward −Z, so the top faces +Y.
                tri.extend([(k-len(us)-1,k-len(us),k),(k-len(us)-1,k,k-1)])
    fig.add(name,pts,tri,uv)


def covering(fig,pose):
    u=np.linspace(-1,1,40)
    # Her own skirt shows in the lee of the borrowed shawl.
    panel(fig,"skirt",lambda x,t:cover_point(x,.58+.42*t)-UP*.001,u,np.linspace(0,1,32))
    t_end=.769
    panel(fig,"brown shawl",lambda x,t:cover_point(x,t*t_end),u,np.linspace(0,1,42))
    def end_band(x,t):
        return cover_point(x,t_end-.024+t*.017)+UP*.0011
    panel(fig,"ochre selvedge",end_band,u,np.linspace(0,1,4))
    # Loose end folds back over the same shoulder. It narrows down into the
    # actual curled fingers, leaving the middle of the forearm uncovered.
    seats=pose.seats()
    direction=unit(seats[-1]-seats[0])
    source=seats[-1]+direction*.009
    line=spline([source,source+direction*.023+V([.006,-.010,-.012]),
                 source+V([.052,-.012,-.057]),[.051,.035,.198],
                 [.052,.081,.108],[.013,.119,.035],[-.047,.142,-.009],[-.102,.156,-.076]],6)
    def tail(u,t):
        index=min(len(line)-2,int(t*(len(line)-1)))
        f=t*(len(line)-1)-index
        center=(1-f)*line[index]+f*line[index+1]
        tangent=unit(line[min(index+1,len(line)-1)]-line[max(index-1,0)])
        across=unit(np.cross(tangent,UP))
        if across[0]<0: across=-across
        width=.011+.098*t**.81
        pinch=(.002+.010*t)*math.sin((3.5*u+.64*t)*math.pi)*(.36+.64*math.sin(math.pi*t))
        result=center+u*across*width+UP*pinch
        result[1]=max(.010+abs(u)*.0007,result[1])
        return result
    panel(fig,"brown shawl",tail,np.linspace(-1,1,22),np.linspace(0,1,48))
    panel(fig,"ochre selvedge",lambda x,t:tail(.72+.19*x,t)+UP*.0009,np.linspace(-1,1,4),np.linspace(0,1,48))
    for edge in [.55,.91]:
        path=[tail(edge,t)+UP*.0011 for t in np.linspace(.08,1,42)]
        fig.cord("edge wool",path,[.00058]*len(path),.64,5)
    # A flattened, tightly pleated roll is physically enclosed by all four
    # fingers. Continue the same ochre selvedge under the separated tips.
    ends=np.vstack((seats[0]-.020*direction+UP*.002,seats,source+.002*direction))
    path=spline(ends,5)
    fig.cord("brown shawl",path,[.0068+.0018*math.sin(math.pi*i/(len(path)-1)) for i in range(len(path))],.85,14)
    ridge=pose.dorsal*.0051-pose.axis*.0017
    rim=[q+ridge for q in path]
    fig.cord("ochre selvedge",rim,[.0027]*len(rim),.58,8)
    # Barely a few short wool ends protrude beyond the index. No decoration.
    for k in range(5):
        tip=ends[0]+.0018*(k-2)*pose.axis
        pts=[tip,tip-direction*.006-UP*.002,tip-direction*(.010+.001*(k%3))-UP*.004+pose.axis*(k-2)*.001]
        fig.cord("edge wool",pts,[.00059,.00053,.00016],.78,5)
    marks={"hand_grip":((seats[1]+seats[2])*.5+pose.dorsal*.007).tolist(),
           "yellow_edge":(tail(.78,.50)+UP*.0012).tolist(),
           "covered_shoulder":cover_point(.22,.257).tolist()}
    return marks


def leaves(fig):
    rng=np.random.default_rng(12981)
    # Double-pinnate bracken fronds. Keep the open side facing the hand.
    stations=[([.35,.002,-.71],[-.06,.19,-.57],.105),([-.49,0,-.61],[-.07,.20,-.46],.126),
              ([.31,0,-.31],[.055,.16,-.15],.096),([-.56,.001,-.15],[-.44,.13,-.02],.079),
              ([.23,0,-.99],[.40,.12,-.86],.092),([-.46,.003,-.33],[-.27,.15,-.21],.115)]
    for ix,(base,end,width) in enumerate(stations):
        a,b=V(base),V(end);v=b-a
        tangent=unit(v)
        across=unit(np.cross(tangent,UP))
        def mid(t): return a+v*t+UP*(.023*math.sin(math.pi*t))
        ts=np.linspace(0,1,21)
        fig.cord("bracken stem",[mid(t) for t in ts],[.0018*(1-t)+.00037 for t in ts],.82,5)
        for k,t in enumerate(np.linspace(.12,.92,11)):
            for side in [-1,1]:
                root=mid(t+(side+1)*.006)
                width_t=width*(1.-.65*t)*max(.05,math.sin(math.pi*t))**.53
                pinna=across*width_t*side+v*.077-UP*.012+.004*rng.standard_normal(3)
                pts=[root,root+pinna*.52+UP*.003,root+pinna]
                fig.cord("bracken stem",pts,[.00063,.00050,.00015],.65,4)
                for j,s in enumerate(np.linspace(.12,.88,6)):
                    for opposite in [-1,1]:
                        start=root+pinna*s+UP*(.003*math.sin(math.pi*s))
                        blade=unit(v)*opposite*(.018+.011*(1.-t))*(1.-.72*s)+pinna*.13
                        blade[1]-=.0051*s
                        side_v=unit(np.cross(blade,UP))*(.0038*(1.-.56*s))
                        tip=start+blade
                        pts=[start,start+blade*.37+side_v,start+blade*.49+UP*.0016,
                             start+blade*.39-side_v,tip]
                        fig.add("bracken russet" if (ix+k+j)%4==0 else "bracken olive",pts,[(0,1,2),(0,2,3),(1,4,2),(2,4,3)],[(0,.5),(.37,0),(.5,.48),(.39,1),(1,.5)])
    for i in range(39):
        x,z=rng.uniform(-.52,.35),rng.uniform(-1.11,.36)
        if -.22<x<.13 and z>.18: continue
        a=rng.uniform(0,TAU);wide=rng.uniform(.008,.021);length=rng.uniform(.028,.056)
        d=V([math.cos(a),0,math.sin(a)]);s=V([-d[2],0,d[0]])
        root=V([x,.0025,z]);v=[]
        for j,t in enumerate([0,.20,.43,.66,.82,1.]):
            half=wide*max(.02,math.sin(math.pi*t))**.78
            q=root+length*d*t+UP*(.0035*math.sin(t*math.pi)+.0035*t*t)
            v.append([q-.91*s*half+UP*.0016,q+UP*.0003,q+s*half+UP*(.001+.003*t)])
        fig.rings("dead leaves",v,1)


def textures(fig,w):
    gate.materials(w)
    # Bake only the UV patch of Sella's hand from the original unmodified
    # neutral skin atlas, preserving her exact colour, nails and dorsal values.
    g=fig.surfaces["hands"]
    uv=V(g["uv"]).reshape(-1,2)
    with Image.open(gate.SOURCE/"T_Superhero_Female_Dark_BaseColor_1K.png") as original:
        im=original.convert("RGB");dims=V(im.size)
        lo=np.maximum(0,np.floor(uv.min(0)*dims-3)).astype(int)
        hi=np.minimum(dims,np.ceil(uv.max(0)*dims+3)).astype(int)
        im=im.crop((*lo,*hi))
        im.thumbnail((448,448),Image.Resampling.LANCZOS);im.save(w/"skin.png")
        g["uv"]=((uv*dims-lo)/(hi-lo)).round(7).ravel().tolist()
    y,x=np.mgrid[:160,:192]
    rng=np.random.default_rng(20286)
    wool=np.clip(221+6*np.cos(TAU*x/4)*np.cos(TAU*y/4.8)+4*np.sin((x-y)*TAU/8)+rng.normal(0,3,x.shape),192,246)
    Image.fromarray(np.uint8(wool),"L").save(w/"yellowweave.png")


def main():
    female=gate.Source(gate.SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    peasant=gate.Source(gate.SOURCE/"Female_Peasant.gltf")
    pose=Hand(female)
    fig=gate.Figure()
    limb(fig,pose,female,peasant)
    marks=covering(fig,pose)
    leaves(fig)
    with tempfile.TemporaryDirectory(prefix="sella-wychwood-") as wd:
        w=Path(wd)
        textures(fig,w)
        (w/"source.json").write_text(json.dumps({"geometry":fig.surfaces,"marks":marks},separators=(",",":")))
        (w/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Sella Wychwood sculpt"\n')
        shutil.copyfile(HERE/"cook_shawl.gd",w/"cook.gd")
        outfile=w/OUT.name
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(w),"--script","res://cook.gd","--",str(outfile)],check=True)
        OUT.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(outfile,OUT)


if __name__=="__main__": main()
