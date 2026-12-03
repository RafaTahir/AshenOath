"""Cut a short travelling cloak over Kael's retained ranger coat.

The mantle follows the P01 bind surfaces. Its loose hem lifts into a run,
swings around a turn and bunches over each trailing leg in a stride.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf

V=np.asarray
UP=V([0.,1.,0.])
TAU=math.tau
EDGE=.003
# Mouth of Harl's casting, held under the left edge of the original pattern.
BELL_MOUTH=V([.227,1.330,.005])
BELL_AXIS=V([0.,.64,-.76837491])
BELL_CROSS=V([0.,.76837491,.64])


def bell_fold(points):
    """Gather the left mantle over the bell, rolling the free hem beneath its lip."""
    x,y,z=points.T
    # The collar and front toggle carry the pull. The wool between the
    # lower seam and the unfastened left edge gives to the weight.
    left=np.clip((x-.085)/.080,0.,1.)
    below_collar=np.clip((1.452-y)/.095,0.,1.)
    loose=left*below_collar**1.3
    along=(points-BELL_MOUTH)@BELL_AXIS
    across=(points-BELL_MOUTH)@BELL_CROSS
    loose*=np.exp(-((z+.025)/.123)**4)
    radius=np.interp(along,[0.,.006,.020,.048,.080,.093],[.070,.069,.057,.042,.034,.006])
    # A soft continuation just below the mouth gives the iron a small
    # pocket of cloth. Above it the drape narrows around the forged bail.
    lip=np.clip(1.+along/.078,0.,1.)
    crown=np.clip((.148-along)/.055,0.,1.)
    roll=np.exp(-(.90*across/(radius+.013))**4)*lip*crown
    edge=np.clip((1.373-y)/.074,0.,1.)
    pleat=np.sin(53.*z+12.*y)*.0040
    outward=(BELL_MOUTH[0]-x+.84*radius+.006+pleat)*roll
    return np.column_stack((np.maximum(0.,outward)*loose,
                            -.041*loose*edge*np.exp(-((z+.02)/.110)**2),
                            .028*loose*(.28+.72*edge)*np.exp(-((z+.043)/.115)**2)))


def shoulder_gather(points, side):
    """Shorten the sleeve-side drape while leaving the collar and quiver seat pinned."""
    x,y,z=points.T
    outside=x*side
    def ease(v):
        v=np.clip(v,0.,1.)
        return v*v*(3.-2.*v)
    loose=ease((outside-.055)/.148)*ease((1.505-y)/.102)
    # At the back the quiver bears on the right panel. The shorter edge can
    # bunch beside it, while the weight across the blade holds the wool down.
    if side < 0:
        loose*=1.-.90*np.exp(-((x+.098)/.050)**2-((z+.133)/.061)**2)
    # The two arms gather the bias in different directions. A long crease
    # runs across the forward sleeve; the other compresses at the back seam.
    crest_y=1.352+(.35 if side>0 else -.28)*(z+.025)
    offset=y-crest_y
    ridge=np.exp(-(offset/.023)**2)
    lower=ease((1.407-y)/.128)
    toward=-.034*offset/(.052+abs(offset))
    return np.column_stack((side*loose*(.007+.022*ridge),
                            loose*(.015+.022*lower+toward),
                            loose*((.034 if side>0 else -.036)*(.4+.6*lower))))


def unit(a):
    return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1.e-10)


class Coat:
    def __init__(self):
        path=GAME/"assets_external/design_pack_v1/humans/P01_Kael.glb"
        _,doc,binary=gltf._read(path)
        body=next(n for n in doc["nodes"] if n.get("name")=="P01_MotionFittedAssembly")
        self.names=[doc["nodes"][i]["name"] for i in doc["skins"][body["skin"]]["joints"]]
        points,normals,joints,weights=[],[],[],[]
        for surface in doc["meshes"][body["mesh"]]["primitives"]:
            name=doc["materials"][surface["material"]]["name"]
            if name not in ("Kael_MI_Ranger","P01_TailoredPalette_PBR"): continue
            def read(key):
                return V(gltf._accessor(doc,binary,surface["attributes"][key]))
            p=read("POSITION")
            tri=V(gltf._accessor(doc,binary,surface["indices"])).reshape(-1,3)
            bounds=p[tri]
            keep=(abs(bounds[:,:,0]).min(1)<.315)&(bounds[:,:,1].max(1)>1.01)&(bounds[:,:,1].min(1)<1.54)
            tri=tri[keep]
            points.append(p[tri]); normals.append(read("NORMAL")[tri])
            joints.append(read("JOINTS_0").astype(int)[tri]); weights.append(read("WEIGHTS_0")[tri])
        self.p=np.concatenate(points)
        self.n=np.concatenate(normals)
        self.j=np.concatenate(joints)
        self.w=np.concatenate(weights)
        self.centers=self.p.mean(1)

    def touch(self,target,normal):
        # Use the outermost intersection with the existing jacket first.
        # Near the sides of a seam a ray can pass through the opening.
        # There the closest actual sewn edge supplies the skin weights.
        difference=self.centers-target
        distances=np.einsum("ij,ij->i",difference,difference)
        near=np.argpartition(distances,73)[:74]
        p=self.p[near]
        a,b,c=p[:,0],p[:,1],p[:,2]
        ab,ac=b-a,c-a
        h=np.cross(-normal,ac)
        det=np.einsum("ij,ij->i",ab,h)
        div=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1.e-10)
        o=target+normal*.075-a
        u=div*np.einsum("ij,ij->i",o,h)
        q=np.cross(o,ab)
        v=div*(q@(-normal))
        t=div*np.einsum("ij,ij->i",ac,q)
        ok=(abs(det)>1.e-10)&(u>=0)&(v>=0)&(u+v<=1)&(t>=0)&(t<.14)
        if ok.any():
            best=np.argmin(np.where(ok,t,np.inf))
            bary=V([1.-u[best]-v[best],u[best],v[best]])
        else:
            # Find the true closest point on each candidate triangle.
            face=unit(np.cross(ab,ac))
            on_plane=target-np.einsum("ij,ij->i",target-a,face)[:,None]*face
            cross=np.cross(ab,ac)
            denom=np.einsum("ij,ij->i",cross,cross).clip(1e-16)
            ub=np.einsum("ij,ij->i",np.cross(on_plane-a,ac),cross)/denom
            vb=np.einsum("ij,ij->i",np.cross(ab,on_plane-a),cross)/denom
            all_bary=[np.column_stack([1-ub-vb,ub,vb])]
            distance=[np.where((ub>=0)&(vb>=0)&(ub+vb<=1),np.linalg.norm(on_plane-target,axis=1),np.inf)]
            for first,second in ((0,1),(1,2),(2,0)):
                start=p[:,first]
                segment=p[:,second]-start
                blend=(np.einsum("ij,ij->i",target-start,segment)/np.einsum("ij,ij->i",segment,segment).clip(1e-16)).clip(0,1)
                weights=np.zeros((len(near),3))
                weights[:,first]=1-blend
                weights[:,second]=blend
                all_bary.append(weights)
                distance.append(np.linalg.norm(start+segment*blend[:,None]-target,axis=1))
            side,best=np.unravel_index(np.argmin(distance),np.shape(distance))
            bary=all_bary[side][best]
        index=near[best]
        skin=np.bincount(self.j[index].ravel(),(self.w[index]*bary[:,None]).ravel(),minlength=len(self.names))
        most=np.argsort(skin)[-4:][::-1]
        weight=skin[most]/skin[most].sum()
        return bary@self.p[index],most,weight


class Panel:
    def __init__(self):
        self.p,self.uv,self.j,self.w,self.tri,self.lift,self.sway=[],[],[],[],[],[],[]

    def add(self,point,uv,bind,weight,lift,sway):
        self.p.append(point); self.uv.append(uv); self.j.append(bind); self.w.append(weight)
        self.lift.append(lift); self.sway.append(sway)
        return len(self.p)-1

    def grid(self,rows,indices):
        for a,b in zip(rows[:-1],rows[1:]):
            for j in range(len(a)-1):
                face=[(a[j],b[j+1],a[j+1]),(a[j],b[j],b[j+1])]
                self.tri.extend([t[::-1] for t in face] if indices else face)

    def serial(self):
        tri=V(self.tri,dtype=int)
        pts=V(self.p)
        def normals(pos):
            a,b,c=pos[tri].transpose(1,0,2)
            flat=np.cross(c-a,b-a)
            result=np.zeros_like(pos)
            for i in range(3): np.add.at(result,tri[:,i],flat)
            return unit(result)
        base=normals(pts)
        def packed(value): return np.round(value,7).ravel().tolist()
        result = {"pos":packed(pts),"normal":packed(base),"uv":packed(self.uv),
                "j":V(self.j,dtype=int).ravel().tolist(),"w":packed(self.w),"i":tri.ravel().tolist(),
                "lift":packed(self.lift),"sway":packed(self.sway),
                "nlift":packed(normals(pts+self.lift)-base),"nsway":packed(normals(pts+self.sway)-base)}
        # Use the cut's existing freedom under the quiver: every seam and
        # stitch shares the relief of the wool immediately beneath it.
        freedom = np.clip(-V(self.lift)[:, 2] / .050, 0., 1.)
        for side, name in ((1., "left_step"), (-1., "right_step")):
            distance = (pts[:, 0] * side - .088) / .094
            fullness = np.exp(-distance ** 2) * freedom ** 1.25
            crease = .5 + .5 * np.cos(distance * 4.1 + (pts[:, 1] - 1.12) * 7.)
            shift = np.column_stack((side * fullness * (.009 + crease * .007),
                                     fullness * (.015 + crease * .012),
                                     -fullness * (.014 + crease * .009)))
            result[name] = packed(shift)
            result["n" + name] = packed(normals(pts + shift) - base)
        tuck=bell_fold(pts)
        result["bell"]=packed(tuck)
        result["nbell"]=packed(normals(pts+tuck)-base)
        for side,name in ((1.,"bow_shoulder"),(-1.,"draw_shoulder")):
            gather=shoulder_gather(pts,side)
            result[name]=packed(gather)
            result["n"+name]=packed(normals(pts+gather)-base)
        return result


class Pattern:
    def __init__(self,coat):
        self.coat=coat
        self.cache={}
        self.parts={k:Panel() for k in ("wool","facing","turned_hem","thread","leather","toggle")}

    def cut(self,a,t):
        key=(round(a,6),round(t,6))
        if key in self.cache: return self.cache[key]
        side=math.sin(a)
        back=math.cos(a)
        # The quiver lies across the near half of Kael's back. The bias
        # cut rises under that shoulder and falls over the opposite blade.
        high=.097*math.exp(-((a+.59)/.66)**2)
        hem=1.062+.288*side*side+.235*max(0,-back)+high+.023*math.sin(2.7*a+.4)
        neck=V([.083*side,1.503-.032*max(0,-back),-.026-.088*back])
        shoulder=V([.204*side,1.446+.035*abs(side),-.025-.123*back])
        bottom=V([.225*side,hem,-.022-.150*back])
        ridge=.24
        if t<ridge:
            q=t/ridge
            target=neck*(1-q)+shoulder*q
            up=.83-.27*q
        else:
            q=(t-ridge)/(1.-ridge)
            target=shoulder*(1-q)+bottom*q
            up=.56*(1-q)**2+.05
        radial=unit(V([side,up,-back]))
        surface,bone,weight=self.coat.touch(target,radial)
        # Several broad, soft folds fall away from the collar. They
        # narrow at the load-bearing seam and open toward the cut edge.
        fold=(.5+.5*math.sin(12.3*a+1.31*t+1.25*math.sin(2.2*a-t)))**2
        relief=.0045+.004*t+(.0047+.012*t*t)*fold
        outer=surface+radial*relief
        free=t**2.45*(.33+.67*max(0,back))
        free*=1.-.74*math.exp(-((a+.56)/.54)**2)
        lift=V([side*.007,.018,-.050])*free
        sway=V([.027,-.0035*side,-.008*math.cos(a*2)])*free
        result=(outer,radial,bone,weight,lift,sway)
        self.cache[key]=result
        return result

    def vertex(self,part,a,t,offset,u,v):
        p,n,j,w,l,s=self.cut(a,t)
        return part.add(p+n*offset,[u,v],j,w,l,s)

    def build(self):
        angles=np.linspace(-2.51,2.40,87)
        depth=np.unique(np.r_[0.,np.linspace(0.,.24,9),np.linspace(.24,1.,27)])
        wool=self.parts["wool"]
        rows=[[self.vertex(wool,a,t,0.,a*4.7,t*4.3) for a in angles] for t in depth]
        wool.grid(rows,False)
        # Narrow turned edges have their own inner colour and a solid lip.
        for start,end in [(0.,.045),(.937,1.)]:
            part=self.parts["turned_hem"]
            rows=[]
            for t,offset in ((start,.0007),((start+end)*.5,.0015),(end,.0010)):
                rows.append([self.vertex(part,a,t,offset,a*4.7,t*4.3) for a in angles])
            part.grid(rows,False)
        lining=self.parts["facing"]
        for t in (0.,1.):
            rows=[[self.vertex(lining,a,t,z,a*4.7,t*4.3) for a in angles] for z in (.0005,-.0020)]
            lining.grid(rows,t==0.)
        for a in (angles[0],angles[-1]):
            rows=[[self.vertex(lining,a,t,z,t*4,0.) for z in (0.0006,-.002)] for t in depth]
            lining.grid(rows,a<0)
        # The over-shoulder join runs from the collar to the back edge.
        # Slightly unequal running stitches catch the light when Kael turns.
        for side in (-1,1):
            seam=self.parts["facing"]
            rows=[]
            for t in depth:
                a=side*(1.58-.73*t)+.025*math.sin(t*5)
                rows.append([self.vertex(seam,a+d,t,.0021,a*4,t*4.3) for d in (-.014,.014)])
            seam.grid(rows,False)
            thread=self.parts["thread"]
            for i in range(25):
                t=(i+.6)/26
                end=t+.016+.003*math.sin(i*2.4)
                row=[]
                for step,thickness in ((t,0.),((t+end)*.5,.001),(end,0.)):
                    a=side*(1.58-.73*step)+.025*math.sin(step*5)
                    row.append([self.vertex(thread,a+d,step,.0026+thickness,a*4,step*4.3)
                                for d in (-.0035,.0035)])
                thread.grid(row,False)
        self.clasp()

    def clasp(self):
        # A split leather thong crosses the coat and closes around the
        # narrow neck of a turned horn toggle on the right panel.
        part=self.parts["toggle"]
        a,t=2.36,.25
        p,n,j,w,l,s=self.cut(a,t)
        along=unit(V([.70,.66,-.13])-n*np.dot(n,[.70,.66,-.13]))
        other=unit(np.cross(n,along))
        center=p+n*.007
        rows=[]
        for x,r in [(-.024,.001),(-.023,.0042),(-.015,.005),(-.004,.0058),
                    (.001,.004),(.007,.0058),(.017,.0049),(.022,.0039),(.023,.001)]:
            row=[]
            for theta in np.linspace(0,TAU,17):
                at=center+along*x+other*math.cos(theta)*r+n*math.sin(theta)*r
                row.append(part.add(at,[theta/TAU,x*25],j,w,l,s))
            rows.append(row)
        part.grid(rows,True)
        leather=self.parts["leather"]
        fastener=[]
        anchors=[]
        for f in np.linspace(0.,1.,39):
            angle=a+(TAU-2.43-a)*f
            depth=t+.092*math.sin(math.pi*f)
            cp,cn,cj,cw,cl,cs=self.cut(angle,depth)
            width=.0031+.0026*f*f*(3.-2.*f)
            # This axis lies down the chest, independent of which side
            # of the opening the strap crosses.
            cross=unit(UP-cn*np.dot(UP,cn))
            middle=cp+cn*.0035
            anchors.append((middle,cn,cross,cj,cw,cl,cs))
            row=[]
            for v in (-1.,0.,1.):
                row.append(leather.add(middle+cross*v*width+cn*.0006*(1.-v*v),
                                       [f,v*.5+.5],cj,cw,cl,cs))
            fastener.append(row)
        leather.grid(fastener,False)

        # Wind a continuous loop over the toggle waist. Both ends of
        # the loop run back under the skived end of the strap.
        last_ring=None
        for theta in np.linspace(0.,TAU,29):
            radial=other*math.cos(theta)+n*math.sin(theta)
            mid=center+along*.001+radial*.0057
            ring=[]
            for phase in np.linspace(0.,TAU,9):
                at=mid+.0016*(radial*math.cos(phase)+along*math.sin(phase))
                ring.append(leather.add(at,[theta/TAU,phase/TAU],j,w,l,s))
            if last_ring is not None:
                leather.grid([last_ring,ring],True)
            last_ring=ring
        thread=self.parts["thread"]
        for start in (31,34,37):
            tack=[]
            for index in (start-1,start):
                mid,cn,cross,cj,cw,cl,cs=anchors[index]
                tack.append([thread.add(mid+cn*.0014+cross*side,[0,side*70],cj,cw,cl,cs)
                             for side in (-.0039,.0039)])
            thread.grid(tack,False)


def main():
    coat=Coat()
    pattern=Pattern(coat)
    pattern.build()
    # Use the neighbouring cloak edge's own torso ties for the casting.
    # The arm reaches for the bell, so its movement cannot drive the casting back.
    _,_,ties,weights,_,_=pattern.cut(1.48,.92)
    chest={coat.names[i]:float(w) for i,w in zip(ties,weights) if coat.names[i].startswith(("spine_","clavicle_")) and w>0}
    data={"bones":coat.names,"parts":{name:p.serial() for name,p in pattern.parts.items()},
          "bell_mouth":BELL_MOUTH.tolist(),"bell_axis":BELL_AXIS.tolist(),"bell_cross":BELL_CROSS.tolist(),
          "bell_ties":{name:w/sum(chest.values()) for name,w in chest.items()}}
    with tempfile.TemporaryDirectory(prefix="kael-cloak-") as work:
        tmp=Path(work)
        (tmp/"cloak.json").write_text(json.dumps(data,separators=(",",":")))
        rng=np.random.default_rng(4407)
        y,x=np.mgrid[:256,:256]
        chevron=np.where((x//32)%2==0,x+y,y-x)
        twill=224.+8.*np.sin(chevron*TAU/8)+4.2*np.sin(x*TAU/4)+3.3*np.cos(y*TAU/4)+rng.normal(0,2.5,x.shape)
        fibres=np.stack([twill*1.02,twill,twill*.968],axis=-1)
        Image.fromarray(np.uint8(np.clip(fibres,0,255))).save(tmp/"wool.png")
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_cloak.gd"),"--",str(tmp)],check=True)


if __name__=="__main__":
    main()
