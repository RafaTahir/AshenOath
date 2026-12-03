"""Fit Kael's soft canvas travel pack to his own retained P01 coat and skeleton.

The two baked views use the same cut panels, seams, buckles and strap tabs.
Only the long load strap changes shape when somebody sets it down.
"""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/kael_travel_cloak"))
from author_cloak import Coat, Pattern, unit

V = np.asarray
UP = V([0., 1., 0.])
OUT = unit(V([.63, 0., -.78]))
ACROSS = V([OUT[2], 0., -OUT[0]])
FRAME = np.column_stack((ACROSS, UP, OUT))
TAU = math.tau


def interpolate(points, steps):
    """A short centripetal-looking path retaining every sewn-on endpoint."""
    p = V(points)
    result = []
    for i in range(len(p)-1):
        a,b,c,d=p[max(i-1,0)],p[i],p[i+1],p[min(i+2,len(p)-1)]
        for t in np.linspace(0.,1.,steps,endpoint=False):
            result.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t))
    return V([*result,p[-1]])


class Part:
    def __init__(self):
        self.p,self.uv,self.faces,self.j,self.w,self.col=[],[],[],[],[],[]

    def point(self,p,uv,jw,tint=1.):
        self.p.append(p);self.uv.append(uv);self.j.append(jw[0]);self.w.append(jw[1]);self.col.append(float(tint))
        return len(self.p)-1

    def face(self,i,j,k,out):
        a,b,c=V([self.p[t] for t in (i,j,k)])
        cross=np.cross(b-a,c-a)
        if np.dot(cross,cross)<1.e-22: return
        self.faces.append((i,k,j) if np.dot(cross,out)>0 else (i,j,k))

    def quad(self,a,b,c,d,n):
        self.face(a,b,c,n);self.face(a,c,d,n)

    def encode(self,carried_origin=None):
        pts=V(self.p);tri=V(self.faces,dtype=int)
        def normals(points):
            out=np.zeros_like(points)
            a,b,c=points[tri].transpose(1,0,2)
            cross=np.cross(c-a,b-a)
            for i in range(3): np.add.at(out,tri[:,i],cross)
            return unit(out)
        original=normals(pts)
        def seq(data): return np.round(V(data),6).ravel().tolist()
        data=dict(p=seq(pts),n=seq(original),j=V(self.j).astype(int).ravel().tolist(),
                    w=seq(self.w),uv=seq(self.uv),c=seq(self.col),i=tri.ravel().tolist())
        if carried_origin is not None:
            # Below the two leather tabs everything rotates together. Above
            # the tabs tension fades along each strap up to the fixed shoulder.
            t=np.clip((1.48-pts[:,1])/.405,0,1)
            weight=(t*t*(3.-2.*t))[:,None]
            pivot=carried_origin+UP*.242
            hang=pts-pivot
            for target,axis,angle,travel in (
                ("settle",ACROSS,.038,-UP*.022+OUT*.004),
                ("swing",OUT,.092,ACROSS*.020),
            ):
                spin=hang*math.cos(angle)+np.cross(axis,hang)*math.sin(angle)
                spin+=np.outer(hang@axis,axis)*(1.-math.cos(angle))
                bent=pts+weight*(spin-hang+travel)
                data[target]=seq(bent-pts)
                data["n"+target]=seq(normals(bent)-original)
        return data


class Bag:
    def __init__(self,coat,placed):
        self.coat,self.placed=coat,placed
        self.parts={name:Part() for name in ("waxed canvas","oil rubbed hide","edge binding","linen stitch","old buckle")}
        # The belt touches the P01 coat on the +X quarter below the free rear hem.
        body=coat.touch(V([.155,1.027,-.125]),OUT)[0]
        self.base=body+OUT*.049
        self.base[1]=.815
        pelvis=coat.names.index("pelvis") if "pelvis" in coat.names else next(i for i,n in enumerate(coat.names) if n.lower()=="hips")
        self.jw=(V([pelvis,pelvis,pelvis,pelvis]),V([1.,0.,0.,0.]))
        self.cloak=Pattern(coat)

    def world(self,p):
        return V(p) if self.placed else self.base+FRAME@V(p)

    def normal(self,n):
        return V(n) if self.placed else FRAME@V(n)

    def tube(self,name,path,rad,shade=1.):
        path=V([self.world(p) for p in path])
        part=self.parts[name];rows=[]
        for i,p in enumerate(path):
            tangent=unit(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
            u=unit(np.cross(tangent,self.normal([0,0,1]) if abs(tangent@self.normal([0,0,1]))<.88 else UP))
            v=unit(np.cross(tangent,u));row=[]
            for k in range(7):
                ph=TAU*k/6;d=math.cos(ph)*u+math.sin(ph)*v
                row.append(part.point(p+rad*d,[i*.28,k/6],self.jw,shade))
            if rows:
                for k in range(6):
                    n=(part.p[row[k]]+part.p[row[k+1]])*.5-p
                    part.quad(rows[-1][k],rows[-1][k+1],row[k+1],row[k],n)
            rows.append(row)

    def hull(self,a,t):
        # Flattened side gussets, a slumped mouth, sag over the near corner and two soft load folds.
        sx,sz=math.sin(a),math.cos(a)
        width=.103+.042*math.sin(math.pi*t)**.67+.024*t
        depth=.026+.027*math.sin(math.pi*t)**.56-.009*t
        x=math.copysign(abs(sx)**.69,sx)*width
        z=math.copysign(abs(sz)**.65,sz)*depth
        z+=sz*(.0032*math.sin(10.8*a+2.5*t)+.0016*math.cos(23*a-4*t))*math.sin(t*math.pi)
        y=.008+t*(.227+.010*sx-.013*sz)+.009*sx*math.sin(t*math.pi)
        return V([x+.009*t,y,z])

    def cloth(self):
        steps=80;levels=np.linspace(0,1,23)
        p=self.parts["waxed canvas"];rings=[]
        for t in levels:
            ring=[]
            for k in range(steps+1):
                ph=k/steps*TAU;point=self.hull(ph,t)
                rubbed=.90+.09*t+.07*(abs(math.sin(ph))*math.sin(math.pi*t))**3
                ring.append(p.point(self.world(point),[ph*.17,t],self.jw,rubbed))
            if rings:
                for k in range(steps):
                    ph=(k+.5)/steps*TAU
                    p.quad(rings[-1][k],rings[-1][k+1],ring[k+1],ring[k],self.normal([math.sin(ph),0,math.cos(ph)]))
            rings.append(ring)
        for ring,up,y in ((rings[0],-1.,.006),(rings[-1],1.,.230)):
            c=p.point(self.world([0,y,0]),[.5,.5],self.jw,.92)
            for k in range(steps): p.face(ring[k],ring[k+1],c,up*UP)
        # Piped welt and old whipstitch down each gusset; the tabs disappear securely into the seams.
        for ph in [-1.74,1.72]:
            path=[self.hull(ph,t)+V([math.sin(ph)*.001,0,math.cos(ph)*.001]) for t in levels]
            self.tube("edge binding",path,.0026)
            for i in range(11):
                t=.06+i*.075
                pp=[self.hull(ph+.044,t+k*.016)+V([math.sin(ph)*.0018,0,math.cos(ph)*.0018]) for k in [0,1]]
                self.tube("linen stitch",pp,.00068,.88)
        hem=[self.hull(a,.032)+V([math.sin(a)*.001,0,math.cos(a)*.001]) for a in np.linspace(0,TAU,81)]
        self.tube("edge binding",hem,.0024)

    def flap_at(self,u,v):
        # Broad overlapping mouth closes around two lopsided bundles. The lip is genuinely raised.
        x=(.119+.013*math.sin(v*math.pi))*u+.006
        y=.233+.013*u-.012*u*u+.009*math.sin(math.pi*min(1,2*v))
        z=-.028+.055*math.sin(min(1,2*v)*math.pi/2)
        if v>.40:
            drop=(v-.40)/.60
            y-=.126*drop+.010*drop*(1-u*u)
            z+=.027*math.sin(drop*math.pi/2)-.006*abs(u)**3
        z+=.0025*math.sin(8.8*u+v*2.3)*(.3+.7*v)
        return V([x,y,z])

    def flap(self):
        p=self.parts["waxed canvas"];rows=[]
        for v in np.linspace(0,1,29):
            row=[]
            for u in np.linspace(-1,1,35):
                q=self.flap_at(u,v)
                row.append(p.point(self.world(q),[(u+1)*.58,v*.85],self.jw,.96+.085*abs(u)**3+.028*v))
            if rows:
                aim=self.normal([0,max(.04,1-v*1.65),max(.05,v)])
                for k in range(len(row)-1): p.quad(rows[-1][k],rows[-1][k+1],row[k+1],row[k],aim)
            rows.append(row)
        contour=[self.flap_at(-1,v) for v in np.linspace(0,1,20)]+[self.flap_at(u,1) for u in np.linspace(-.96,1,32)]+[self.flap_at(1,v) for v in np.linspace(.96,0,18)]
        self.tube("edge binding",contour,.0028)
        for u in np.linspace(-.91,.88,24):
            self.tube("linen stitch",[self.flap_at(w,.964)+[0,0,.0015] for w in [u,u+.037]],.00065,.88)
        # Two short reinforcement rows catch the creased corner, without adding a costume badge.
        for i in range(5):
            u=-.70+i*.055
            self.tube("linen stitch",[self.flap_at(w,v)+[0,0,.0015] for w,v in [(u,.73),(u+.033,.77)]],.00080,.76)

    def local_ribbon(self,path,width,name,normal):
        p=self.parts[name];rows=[]
        n=self.normal(normal);points=V([self.world(q) for q in path])
        for i,q in enumerate(points):
            tangent=unit(points[min(i+1,len(points)-1)]-points[max(0,i-1)])
            x=unit(np.cross(tangent,n))
            row=[p.point(q+width*x*s+n*(.0014*(1-s*s)),[s*.5+.5,i*.14],self.jw,1.) for s in [-1.,-.80,0.,.80,1.]]
            if rows:
                for k in range(4): p.quad(rows[-1][k],rows[-1][k+1],row[k+1],row[k],n)
            rows.append(row)

    def hardware(self):
        # A little dulled, rolled brass buckle holds the flap, independent of the shoulder suspension.
        for x0 in [-.050,.065]:
            x=x0+.006;y=.110 if x<0 else .115
            path=interpolate([[x,.219,.035],[x-.002,.185,.043],[x-.002,.15,.054],[x,y,.057],[x+.001,y-.029,.054],[x-.002,y-.041,.052]],4)
            self.local_ribbon(path,.0084,"oil rubbed hide",[0,0,1])
            path=interpolate([[x-.011,y+.005,.059],[x-.010,y+.009,.060],[x+.009,y+.009,.060],[x+.011,y+.005,.059],[x+.011,y-.006,.059],[x+.008,y-.009,.059],[x-.009,y-.009,.059],[x-.011,y-.005,.059],[x-.011,y+.005,.059]],2)
            self.tube("old buckle",path,.00155)
            self.tube("old buckle",[[x,y-.008,.060],[x+.0006,y+.007,.061]],.0011)
        for side in [-1.,1.]:
            x=side*.125+.006
            path=interpolate([[x*.95,.163,-.001],[x,.190,-.002],[x,.212,-.003],[x,.239,-.003],[x,.247,0]],3)
            self.local_ribbon(path,.0105,"oil rubbed hide",[side,0,.12])
            ring=[[x,.235+.009*math.sin(a),.002+.012*math.cos(a)] for a in np.linspace(0,TAU,23)]
            self.tube("old buckle",ring,.0018)

    def sling(self):
        front=V([-.119,.244,.000])
        rear=V([.131,.244,.000])
        if self.placed:
            # A soft doubled bight folds forward onto the same hand-stitched flap.
            local=[front,[-.136,.245,.007],[-.129,.224,.032],[-.111,.155,.053],[-.090,.100,.054],[-.066,.083,.056],[-.047,.097,.056],[-.025,.151,.062],[.012,.193,.054],[.057,.217,.047],[.103,.223,.026],rear]
            path=interpolate(local,5)
            surface=[unit(V([q[0]*.7,.20,.98])) for q in path]
            self.broad_strap(path,surface,[self.jw]*len(path))
            return
        # One strap runs from the forward gusset, over Kael's +X shoulder and down the same back quarter.
        # The −X quiver and its projecting arrows remain completely free.
        a,b=self.world(front),self.world(rear)
        anchors=[(a,OUT),([.224,1.115,.012],[.91,.04,.41]),([.188,1.25,.090],[.65,.06,.77]),([.151,1.38,.109],[.45,.25,.86]),([.146,1.47,.06],[.46,.73,.48]),([.142,1.49,-.014],[.40,.91,.02]),([.154,1.464,-.083],[.46,.60,-.65]),([.165,1.36,-.137],[.51,.20,-.83]),([.154,1.22,-.160],[.50,.09,-.85]),([.142,1.118,-.160],[.47,0,-.88]),(b,OUT)]
        coords=interpolate([e[0] for e in anchors],5)
        norms=unit(interpolate([e[1] for e in anchors],5))
        path=[];skin=[];surface=[]
        for i,(q,n) in enumerate(zip(coords,norms)):
            half=min(i,len(coords)-1-i)
            hit,j,w=self.coat.touch(q,n)
            if half<5:
                blend=half/5
                edge=a if i<len(coords)/2 else b
                solved=hit+n*.013
                p=edge*(1-blend)+solved*blend
                # Gradual transition into the tab at the pelvis, using the same donor joint map.
                vals=np.bincount(np.r_[j,self.jw[0]],np.r_[w*blend,self.jw[1]*(1-blend)],minlength=len(self.coat.names))
                j=np.argsort(vals)[-4:][::-1];w=vals[j]/max(vals[j].sum(),1.e-12)
            else:
                # Sample the same mantle pattern over the upper torso. Its settled folds stay beneath the supported strap.
                candidates=[(self.cloak.cut(a0,t),a0,t) for a0 in np.linspace(.36,2.38,13) for t in np.linspace(0,1,9)] if q[1]>1.20 else []
                p=hit+n*.007
                if candidates:
                    cloakpoint=min(candidates,key=lambda e:np.linalg.norm(e[0][0]-hit))[0][0]
                    gap=np.linalg.norm(cloakpoint-hit)
                    if gap<.07:
                        p=hit+n*max(.009,min(.035,(cloakpoint-hit)@n+.0065))
            path.append(p);skin.append((j,w));surface.append(n)
        self.broad_strap(V(path),surface,skin)

    def broad_strap(self,path,surface,skin):
        p=self.parts["oil rubbed hide"];st=self.parts["linen stitch"]
        rows=[];distance=0.
        for i,(q,n,jw) in enumerate(zip(path,surface,skin)):
            tangent=unit(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
            if i: distance+=np.linalg.norm(q-path[i-1])
            n=unit(n-tangent*np.dot(tangent,n))
            cross=unit(np.cross(tangent,n))
            if i and np.dot(cross,old_cross)<0: cross=-cross
            old_cross=cross
            t=i/(len(path)-1)
            width=.010+.009*math.sin(math.pi*t)**.60
            row=[p.point(q+width*cross*v+n*(.0018*(1.-v*v)),[.5+.5*v,distance*4.7],jw,.94+.12*abs(v)**3) for v in [-1.,-.87,0.,.87,1.]]
            if rows:
                for k in range(4): p.quad(rows[-1][k],rows[-1][k+1],row[k+1],row[k],n)
            rows.append(row)
            if i%2 and i>0:
                for side in [-1.,1.]:
                    pt=q+cross*width*.81*side+n*.00118
                    ends=[]
                    for sign in [-1.,1.]:
                        ends.append([st.point(pt+tangent*sign*.0019+cross*(1.-abs(sign))*.0004+cross*w*.00043,[sign,w],jw,.86) for w in [-1.,1.]])
                    st.quad(*ends[0],ends[1][1],ends[1][0],n)

    def make(self):
        self.cloth();self.flap();self.hardware();self.sling()
        return {k:p.encode(None if self.placed else self.base) for k,p in self.parts.items()}


def main():
    coat=Coat()
    with tempfile.TemporaryDirectory(prefix="kael-roadpack-") as root:
        tmp=Path(root)
        for key,placed in [("carried",False),("ground",True)]:
            bag=Bag(coat,placed)
            (tmp/(key+".json")).write_text(json.dumps({"bones":coat.names,"parts":bag.make(),"base":bag.base.tolist()},separators=(",",":")))
        rng=np.random.default_rng(72385)
        y,x=np.mgrid[:160,:192]
        slub=(7.5*np.sin(x*TAU/4.8)+4*np.sin((2*x+y)*TAU/10)+3.6*np.cos(y*TAU/4.0)+rng.normal(0,3.5,x.shape))
        cloth=np.clip(225+slub,196,248)
        Image.fromarray(np.uint8(np.stack((cloth*1.018,cloth,cloth*.975),axis=-1))).save(tmp/"weave.png")
        pore=rng.uniform(0,1,x.shape)
        skin=np.clip(220+8*np.sin(x*.31+np.cos(y*.16))+8*(pore-.5)-16*(pore>.92),175,243)
        Image.fromarray(np.uint8(np.stack((skin,skin,skin),axis=-1))).save(tmp/"hide.png")
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),"--script",str(HERE/"bake_pack.gd"),"--",str(tmp)],check=True)


if __name__=="__main__":
    main()
