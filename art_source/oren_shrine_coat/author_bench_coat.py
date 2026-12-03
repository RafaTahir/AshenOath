"""Lay the coat from Oren's porch figure on Anwen's bench in its two states.

Import the actual original pattern (including its neckline and fasteners),
then lay the empty wool over the table instead of around a child's body.
The replacement button is one independent mesh, usable loose or sewn.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/oren_porch"))
import author_porch as original
from author_sella_gate import Figure

V=np.asarray
TAU=math.tau
UP=V([0.,1.,0.])


def unit(v):
    return v/max(1.e-12,np.linalg.norm(v))


def smooth(x):
    x=float(np.clip(x,0,1))
    return x*x*(3-2*x)


def cubic(rows,t):
    values=V(rows)
    pos=np.clip(t,0,1)*(len(rows)-1)
    i=min(int(pos),len(rows)-2)
    f=pos-i
    a,b=values[i:i+2]
    m=.45*(b-values[max(i-1,0)])
    n=.45*(values[min(i+2,len(rows)-1)]-a)
    return (1+2*f)*(1-f)**2*a+f*(1-f)**2*m+f*f*(3-2*f)*b+f*f*(f-1)*n


class Cut:
    """Capture the unmodified porch maker's shell, facings, sleeves and buttons."""
    def __init__(self,pose):
        self.ring_data={}
        self.edge_data=[]
        original.coat(self,pose)
        self.body,self.right,self.left=self.ring_data["DampWool"]
        self.collar,self.right_facing,self.left_facing=self.ring_data["CoatFacing"]
        self.buttons=self.ring_data["HornButtons"]
        self.sections=self.body[0]
        shape=self.sections.shape
        idx=[]
        for row in range(shape[0]-1):
            for col in range(shape[1]-1):
                k=row*shape[1]+col
                idx.extend([(k,k+1,k+shape[1]+1),(k,k+shape[1]+1,k+shape[1])])
        self.sheet=self.sections.reshape(-1,3)[idx]
        self.a,self.b,self.c=self.sheet.transpose(1,0,2)
        self.ab,self.ac=self.b-self.a,self.c-self.a
        d=self.ab[:,0]*self.ac[:,1]-self.ab[:,1]*self.ac[:,0]
        self.inv=np.divide(1.,d,out=np.zeros_like(d),where=abs(d)>1e-12)
        # Sleeve rings have their actual narrow elbow and flattened cuff.
        self.sleeves=[self.right[0],self.left[0]]
        self.depths=[(s[0,:,1].mean()-s[:,:,1].mean(axis=1)) for s in self.sleeves]

    def rings(self,name,points,turns=1):
        self.ring_data.setdefault(name,[]).append((V(points),turns))

    def cord(self,name,path,radii,width,panels):
        self.edge_data.append((name,V(path),radii,width,panels))

    def front(self,x,y):
        offset=V([x,y])-self.a[:,:2]
        v=(offset[:,0]*self.ac[:,1]-offset[:,1]*self.ac[:,0])*self.inv
        w=(self.ab[:,0]*offset[:,1]-self.ab[:,1]*offset[:,0])*self.inv
        ok=(self.inv!=0)&(v>=-1.e-8)&(w>=-1.e-8)&(v+w<=1.00000001)
        if not ok.any(): raise ValueError(f"Point outside Oren's cut panel at {x},{y}")
        z=self.a[:,2]+v*self.ab[:,2]+w*self.ac[:,2]
        return V([x,y,np.max(z[ok])])


class Drape:
    def __init__(self,pattern,folded):
        self.cut=pattern
        self.folded=folded
        self.fig=Figure()
        self.marks={}
        # For the laid-out coat the shoulder-to-hem axis runs across the
        # bench. In the folded pose the collar end comes back underneath.
        if folded:
            self.paths=[
                [[-.044,.030,.030],[-.118,.036,.080],[-.141,.043,.109],
                 [-.110,.052,.114],[-.041,.061,.095],[.026,.064,.061],[.094,.067,.045]],
                [[-.043,.019,-.087],[-.122,.020,-.110],[-.152,.027,-.096],
                 [-.109,.030,-.075],[-.045,.035,-.079],[.009,.036,-.088],[.040,.037,-.073]]]
        else:
            self.paths=[
                [[-.217,.013,.069],[-.187,.017,.105],[-.140,.015,.114],[-.079,.019,.107],
                 [-.014,.029,.075],[.050,.037,.037],[.110,.038,.010]],
                [[-.216,.010,-.187],[-.167,.011,-.217],[-.114,.012,-.225],[-.054,.012,-.214],
                 [.003,.015,-.190],[.057,.021,-.159],[.109,.024,-.143]]]

    def body(self,p):
        x,y,z=p
        s=y-.637
        depth=np.interp(y,[.63,.70,.9,1.0,1.09,1.15,1.181],[.116,.118,.113,.114,.120,.097,.067])
        cz=np.interp(y,[.63,.71,1.01,1.18],[-.034,-.031,-.016,-.035])
        c=np.clip((z-cz)/depth,-1.1,1.3)
        front=max(0.,c)
        side=-x
        if not self.folded:
            x_axis=.241-s*.951 + .003*math.sin(side*22+4*s)
            across=side*.978-.058+.0032*math.sin(13*s+19*x)
            rise=.0110+.0086*c+.012*front**2
            rise+=(.0016+.0028*front)*math.sin(38*side+10*s)*math.sin(4.5*s+.3)**2
            rise+=.0031*math.exp(-((s-.14)/.11)**2)*math.sin(45*x-9*s)
            return V([x_axis,rise,across])
        # Bend a continuous shell through half a turn. The original hem and
        # two lower button positions remain uppermost and the collar returns
        # below them. The upper and lower layers have different fold creases.
        width=.130
        excess=max(0.,abs(side)-width)
        side=np.sign(side)*(min(width,abs(side))+.47*excess)
        across=side-.019+.003*math.sin(9*s+15*x)
        radius=.016
        hinge=.270+.012*(x/.18)+.0035*math.cos(11*x)
        d=s-hinge
        bend=np.clip(d/radius,0,math.pi)
        x_axis=.139-min(s,hinge)-radius*math.sin(bend)+max(0.,d-math.pi*radius)
        base=.0345-radius*(1.-math.cos(bend))
        layer=(.0025+.0026*c+.0052*front+.0022*math.sin(34*x+9*s))
        side_sag=.0037*(1-min(1.,abs(side)/.143)**2)
        return V([x_axis-layer*math.sin(bend),base+math.cos(bend)*layer+side_sag,across])

    def forward(self,p):
        x,y,_=p
        # Fitted normal facing away from the front panel. The sign changes
        # naturally at the return fold.
        dx=self.body(self.cut.front(x+.0002,y))-self.body(self.cut.front(x-.0002,y))
        dy=self.body(self.cut.front(x,y+.0002))-self.body(self.cut.front(x,y-.0002))
        return unit(np.cross(dx,dy))

    def mapped(self,label,original_rows,fn,turns):
        self.fig.rings(label,[[fn(p) for p in row] for row in original_rows],turns)

    def body_and_collar(self):
        shell,turns=self.cut.body
        # Extra stations keep the genuine cut continuous around the fold.
        rows=[]
        for lo,hi in zip(shell[:-1],shell[1:]):
            n=max(2,math.ceil(abs(hi[:,1].mean()-lo[:,1].mean())/.009))
            rows.extend((1-t)*lo+t*hi for t in np.linspace(0,1,n,endpoint=False))
        rows.append(shell[-1])
        self.mapped("DampWool",rows,self.body,turns)
        for name,path,radii,width,panels in self.cut.edge_data:
            laid=[]
            for a,b in zip(path[:-1],path[1:]):
                count=max(2,math.ceil(np.linalg.norm(b-a)/.0075))
                laid.extend(self.body((1-t)*a+t*b) for t in np.linspace(0,1,count,endpoint=False))
            laid.append(self.body(path[-1]))
            self.fig.cord(name,laid,[radii[0]*.77]*len(laid),width,panels)
        ring,turns=self.cut.collar
        def lapel(p):
            c=self.body(p)
            # Retain the upturned textile at the neckline; this is the collar
            # of the same coat, not a shirt collar sewn onto an empty coat.
            f=np.clip((1.184-p[1])/.033,0,1)
            c[1]+=(.0009 if self.folded else .0055)*math.sin(math.pi*f)
            return c
        self.mapped("CoatFacing",ring,lapel,turns)
        for old,_ in self.cut.buttons:
            base=np.mean(old[0,:-1],axis=0)
            centre=self.body(base)
            centre_normal=self.forward(base)
            tangent=unit(self.body(self.cut.front(base[0]+.0005,base[1]))-self.body(self.cut.front(base[0]-.0005,base[1])))
            y_axis=unit(np.cross(centre_normal,tangent))
            def button(p):
                dx,dy,dz=p-base
                depth=dz+dx*.36/.84
                return centre+tangent*(dx/.84)+y_axis*dy+centre_normal*(.0013+depth)
            self.mapped("HornButtons",old,button,1)
        # A fourth, bare seat below the original three. The separate new
        # button can remain on the wood until Anwen has actually sewn it.
        shell=self.cut.sections
        x=float(np.interp(.713,[.705,.783],[shell[2,1,0],shell[3,1,0]]))
        seat=self.cut.front(x,.713)
        normal=self.forward(seat)
        self.marks["button_seat"]=self.body(seat)+normal*.0017
        self.marks["button_normal"]=normal

    def pockets(self):
        # Open patch mouths on the two lower fronts; the backs of the
        # pockets are the coat itself. The two cuts settle independently.
        for side in (-1,1):
            rows=[]
            for v in np.linspace(0,1,14):
                row=[]
                for u in np.linspace(-1,1,24):
                    w=.0285*(.80+.20*min(1.,v/.15))
                    x=side*(.116+u*w+.003*(v-.5))
                    y=.745+.077*v+.0038*u*v+.0022*u*u
                    raw=self.cut.front(x,y)
                    normal=self.forward(raw)
                    h=.0007+.0014*(1-u*u)*math.sin(math.pi*v/2)+.0025*v**5*(1-u*u)
                    row.append(self.body(raw)+normal*h)
                rows.append(row)
            self.fig.rings("DampWool",rows,1)
            self.fig.cord("CoatFacing",rows[-1],[.00145]*len(rows[-1]),.72,7)
            for column in [0,-1]:
                edge=[r[column] for r in rows]
                self.fig.cord("PocketSeam",edge,[.00065]*len(edge),.77,5)

    def sleeve(self,side,t,a,out=0.):
        t=np.clip(t,0.,1.)
        raw=self.cut.sleeves[side]
        seq=self.cut.depths[side]; s=t*seq[-1]
        k=min(len(seq)-2,max(0,int(np.searchsorted(seq,s,side="right")-1)))
        f=np.clip((s-seq[k])/(seq[k+1]-seq[k]),0,1)
        ring=raw[k]*(1-f)+raw[k+1]*f
        aa=(a%TAU)/TAU*(len(ring)-1)
        j=int(aa)
        point=(1-(aa-j))*ring[j]+(aa-j)*ring[j+1]
        mid=ring[:-1].mean(0)
        across,depth=point[0]-mid[0],point[2]-mid[2]
        line=self.paths[side]
        centre=cubic(line,t)
        tangent=unit(cubic(line,min(1,t+.002))-cubic(line,max(0,t-.002)))
        lateral=unit(np.cross(tangent,UP))
        # Through the elbow the outer edge stretches, the inner makes a
        # little transverse pucker. The empty opening can be seen end-on.
        crease=.0019*math.sin(52*t+2.1*math.cos(a))*math.exp(-((t-.53)/.17)**2)
        opening=(.38+.17*smooth((t-.86)/.14))*depth
        normal=unit(math.cos(a)*lateral+1.8*math.sin(a)*UP)
        return centre+lateral*(across*1.02)+UP*(opening+crease)+normal*out

    def sleeves(self):
        for side in (1,0):
            ang=np.linspace(0,TAU,49)
            def strip(key,times,offset=0.):
                self.fig.rings(key,[[self.sleeve(side,t,a,offset) for a in ang] for t in times],3)
            strip("DampWool",np.linspace(0,1,45))
            if side==0:
                # The former hem is a quiet crease at the top of a paler
                # band, the cloth revealed when this cuff was let down.
                self.fig.rings("UnweatheredWool",[[self.sleeve(side,t+.005*math.sin(a+.5),a,.0007)
                    for a in ang] for t in np.linspace(.924,.994,8)],3)
                self.fig.rings("OldFold",[[self.sleeve(side,t+.005*math.sin(a+.5),a,.0011)
                    for a in ang] for t in [.919,.924,.927]],3)
            end=np.array([self.sleeve(side,1.,a) for a in ang])
            centre=end[:-1].mean(0)
            axis=unit(cubic(self.paths[side],.96)-cubic(self.paths[side],1.))
            self.fig.rings("CoatFacing",[end,(end-centre)*.91+centre+axis*.0008,
                                (end-centre)*.84+centre+axis*.011],2)
        # A narrow split with three individual crooked overcasts. Each end
        # sinks into the actual wool, including where it crosses the band.
        path=[self.sleeve(0,t,1.52+.105*math.sin(31*t),.00094) for t in np.linspace(.838,.971,19)]
        self.fig.cord("PocketSeam",path,[.0003+.00055*math.sin(math.pi*j/18) for j in range(19)],.58,6)
        details=[(.864,.872,1.29,1.79),(.904,.899,1.22,1.74),(.935,.945,1.28,1.79)]
        centres=[]
        for ta,tb,aa,ab in details:
            pts=[]
            for f in np.linspace(0,1,11):
                t=(1-f)*ta+f*tb+.0018*math.sin(math.pi*f)
                a=(1-f)*aa+f*ab
                h=.0008+.0019*math.sin(math.pi*f)**.74
                pts.append(self.sleeve(0,t,a,h))
            centres.append(pts[5])
            self.fig.cord("RedDarning",pts,[.00035+.00053*math.sin(math.pi*i/10)**.32 for i in range(11)],.86,8)
        self.marks["mended_cuff"]=centres[1]

    def make(self):
        self.body_and_collar()
        self.pockets()
        self.sleeves()
        # Align the lowest genuine folds to the wood. The folded pose has
        # two face orientations and is never a scaled copy of the open pose.
        lower=min(min(part["p"][1::3]) for part in self.fig.surfaces.values())
        for s in self.fig.surfaces.values():
            s["p"][1::3]=np.round(np.asarray(s["p"][1::3])-lower,7).tolist()
        for key in ("mended_cuff","button_seat"): self.marks[key]-=UP*lower
        return self.fig.surfaces,self.marks


def replacement_button():
    # Two half discs share their diameter. Each surrounds one actual bore,
    # with open walls from the recessed face through the underside.
    fig=Figure()
    R=.0082; bore=.00096; spacing=.00255
    all_p=[]; all_uv=[]; all_i=[]; all_col=[]
    def top(x,z):
        r=math.hypot(x,z)/R
        return .00245+.00062*math.exp(-((r-.81)/.112)**2)-.00022*r*r
    def pt(x,y,z,tone=1.):
        i=len(all_p)
        all_p.append([x,y,z]);all_uv.append([.5+.5*x/R,.5+.5*z/R])
        streak=.96+.037*math.sin(x*1480+z*610)+.019*math.sin(x*2900-z*530)
        all_col.append([min(1.,streak*tone)]*3)
        return i
    def face(a,b,c,n):
        p,q,r=(V(all_p[i]) for i in (a,b,c))
        if np.dot(np.cross(q-p,r-p),n)<0: b,c=c,b
        all_i.append([a,b,c])
    def quad(a,b,c,d,n):
        face(a,b,c,n);face(a,c,d,n)
    for sign in [-1,1]:
        cx=spacing*sign
        outer=[V([sign*R*math.cos(t),R*math.sin(t)]) for t in np.linspace(-math.pi/2,math.pi/2,37)]
        outer.extend(V([0.,z]) for z in np.linspace(R,-R,23)[1:-1])
        hole=[V([cx,0])+unit(p-V([cx,0]))*bore for p in outer]
        faces=[]
        for f in [0.,.045,.19,.43,.67,.84,.935,1.]:
            row=[]
            for a,b in zip(hole,outer):
                x,z=a*(1-f)+b*f
                row.append(pt(x,top(x,z)-.00019*(1-smooth(f/.05)),z))
            if faces:
                for j in range(len(row)):
                    k=(j+1)%len(row);quad(faces[-1][j],faces[-1][k],row[k],row[j],UP)
            faces.append(row)
        inner_lo=[]; outer_lo=[]
        for a,b in zip(hole,outer):
            inner_lo.append(pt(a[0],.00016,a[1],.74))
            outer_lo.append(pt(b[0]*.986,.00028,b[1]*.986,.90))
        for j in range(len(outer)):
            k=(j+1)%len(outer)
            h=hole[j]
            quad(faces[0][j],faces[0][k],inner_lo[k],inner_lo[j],unit(V([cx-h[0],0.,-h[1]])))
            if j<36:
                ring=[outer[j],outer[k]]
                lo=[pt(p[0]*.949,0,p[1]*.949,.91) for p in ring]
                n=unit(V([ring[0][0],0,ring[0][1]]))
                quad(faces[-1][j],faces[-1][k],outer_lo[k],outer_lo[j],n)
                quad(outer_lo[j],outer_lo[k],lo[1],lo[0],n-UP*.75)
            else:
                lo=[pt(p[0]*.949,0,p[1]*.949,.91) for p in [outer[j],outer[k]]]
            quad(inner_lo[j],inner_lo[k],lo[1],lo[0],-UP)
    fig.add("ReplacementHorn",all_p,all_i,all_uv)
    kept=np.unique(np.asarray(all_i).ravel())
    fig.surfaces["ReplacementHorn"]["color"]=np.round(np.asarray(all_col)[kept],6).ravel().tolist()
    return fig.surfaces,{"left_hole":V([-spacing,top(-spacing,0),0.]),"right_hole":V([spacing,top(spacing,0),0.])}


def main():
    base=original.Source(original.SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
    clothing=original.Source(original.SOURCE/"Male_Peasant.gltf")
    cut=Cut(original.Porch(base,clothing))
    with tempfile.TemporaryDirectory(prefix="orens-coat-") as temp:
        folder=Path(temp)
        payload={}
        for key,item in [("open",Drape(cut,False).make()),("folded",Drape(cut,True).make()),("button",replacement_button())]:
            parts,marks=item
            payload[key]={"parts":parts,"marks":{k:V(p).round(7).tolist() for k,p in marks.items()}}
        source=folder/"bench.json"
        source.write_text(json.dumps(payload,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),"--script",
                        str(HERE/"bake_bench_coat.gd"),"--",str(source)],check=True)


if __name__=="__main__":
    main()
