"""Cut-leather purse with a working lacing, three worn coins and a horn button.

Dimensions in metres. Native blend shapes are two openings of the same
pierced leather blank. The open, neatly spread blank supplies the grain UVs.
Run with the Mint art Python and Godot on PATH.
"""
from pathlib import Path
import functools
import json
import math
import shutil
import subprocess
import tempfile

import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
OUT=HERE.parents[1]/"outputs/AshenOathTheRoadBetweenCrowns/assets/narrative_props/wychwood/brams_little_purse"
TAU=math.tau
V=np.asarray
UP=V([0.,1.,0.])
STAGES=(0,1,2)
SS=V([0,.12,.27,.42,.58,.71,.81,.86,.91,1.])
PROFILES=[
    [[.00015,.015,.031,.037,.036,.028,.013,.0052,.0068,.0123],
     [.0003,.0002,.0028,.013,.031,.044,.051,.056,.061,.066]],
    [[.00015,.016,.031,.043,.046,.044,.040,.037,.038,.040],
     [.0003,.0002,.0021,.008,.017,.026,.035,.039,.043,.047]],
    [[.00015,.016,.031,.044,.055,.064,.070,.073,.074,.077],
     [.0003,.0002,.0012,.0034,.0086,.013,.015,.016,.0165,.014]]
]


def mix(a,b,t):
    return V(a)*(1-t)+V(b)*t


def unit(a):
    a=V(a,dtype=float)
    return a/max(1.e-15,np.linalg.norm(a))


def soft(x):
    t=np.clip(x,0,1)
    return t*t*(3-2*t)


class Part:
    def __init__(self,name,rough=.76,metal=0.,hide=False):
        self.name=name; self.rough=rough; self.metal=metal; self.hide=hide
        self.points=[]; self.colors=[]; self.uv=[]; self.faces=[]

    def point(self,positions,color,uv=(0,0)):
        n=len(self.points); self.points.append(positions)
        self.colors.append(np.clip(np.round(color),0,255))
        self.uv.append(uv)
        return n

    def faces_through(self,a,b,c,d,normal):
        self.triangle(a,b,c,normal)
        self.triangle(b,d,c,normal)

    def triangle(self,a,b,c,normal):
        x,y,z=[V(self.points[i][0]) for i in (a,b,c)]
        self.faces.append((a,b,c) if np.dot(np.cross(y-x,z-x),normal)>=0 else (a,c,b))

    def v(self,p,color):
        return self.point([p],color)


@functools.lru_cache(maxsize=90000)
def shell(stage,s,a):
    size=np.interp(s,SS,PROFILES[stage][0]); y=np.interp(s,SS,PROFILES[stage][1])
    phase=8*a+.29*math.sin(3*a+.85)+.78*(1-s)
    fold=math.cos(phase)+.28*math.cos(2*phase+.33)
    gathered=soft((s-.24)/.68)
    r=size+gathered*min([.0041,.0034,.0015][stage],size*.28)*fold
    r+=size*(.024*math.sin(3*a-.55)+.019*math.sin(a+1.43))
    # When its string is pulled clear, the near side folds out against the
    # surface. The back retains a little cupped height around the contents.
    f=max(0.,math.cos(a))
    y+=gathered*(.0018*math.cos(phase+.38)-[.001,.009,.013][stage]*f**1.4)
    y+=.00125*soft((s-.84)/.16)*math.sin(3*a+.3)
    zscale=[.81,.85,.82][stage]
    if stage==0: zscale-=.62*soft((s-.78)/.11)
    # The two folded lips compress down to a narrow shaded seam above the knot.
    return V([r*math.sin(a),y,r*zscale*math.cos(a)-.002*s])


@functools.lru_cache(maxsize=40000)
def normal(stage,s,a):
    da=shell(stage,s,a+.0004)-shell(stage,s,a-.0004)
    ds=shell(stage,min(1,s+.0003),a)-shell(stage,max(0,s-.0003),a)
    return unit(np.cross(da,ds))


@functools.lru_cache(maxsize=50000)
def cloth(stage,s,a,inside=False):
    n=normal(stage,s,a)
    return shell(stage,s,a)-(.00108 if inside else 0.)*n


def polar_uv(s,a):
    return [.5+.485*s*math.sin(a),.5+.485*s*math.cos(a)]


def hide_color(s,a,inside):
    folds=(.5+.5*math.cos(8*a+.29*math.sin(3*a+.85)+.78*(1-s)))
    wear=.18*folds+.45*soft((s-.88)/.12)
    variation=.978+.025*math.cos(3*a+.4)+.023*math.sin(7*a-3*s)
    return mix((130,88,61),(164,119,81),wear)*variation if inside else mix((86,55,39),(135,96,65),wear)*variation


def leather():
    hide=Part("Supple hide, rubbed ridges and soft inner face",.86,hide=True)
    edge=Part("Cut rim and the burnished walls of the lacing slits",.78)
    n=128; sa=np.unique(np.r_[np.linspace(0,.79,17),.812,.832,.860,.888,.911,.932,.962,.984,1.])
    holemid=int(np.argmin(abs(sa-.86)))
    rings=[]
    for inner in [False,True]:
        ids=[]
        for s in sa:
            ids.append([hide.point([cloth(k,s,j*TAU/n,inner) for k in STAGES],hide_color(s,j*TAU/n,inner),polar_uv(s,j*TAU/n))
                        for j in range(n)])
        for i in range(len(sa)-1):
            for j in range(n):
                if i in [holemid-1,holemid] and j%8 in [0,7]: continue
                j1=(j+1)%n; s=(sa[i]+sa[i+1])/2; a=(j+.5)*TAU/n
                direction=normal(0,s,a)*(-1 if inner else 1)
                hide.faces_through(ids[i][j],ids[i][j1],ids[i+1][j],ids[i+1][j1],direction)
        # Stitch the grid to true oval bore mouths, leaving the center
        # genuinely empty. A continuous cord runs alternately behind and
        # in front of the wall and emerges from two adjacent openings.
        holes=[]
        for j in range(0,n,8):
            a0=j*TAU/n
            border=[]; short=[]
            for dx,dy in [(-1,-1),(0,-1),(1,-1),(1,0),(1,1),(0,1),(-1,1),(-1,0)]:
                border.append(ids[holemid+dy][(j+dx)%n])
                angle=math.atan2(dy,dx)
                pp=[]
                for k in STAGES:
                    per_a=np.linalg.norm(shell(k,.86,a0+.0005)-shell(k,.86,a0-.0005))/.001
                    per_s=np.linalg.norm(shell(k,.8605,a0)-shell(k,.8595,a0))/.001
                    a=a0+min(.041,.00130/max(.001,per_a))*math.cos(angle)
                    s=.86+min(.022,.00104/max(.001,per_s))*math.sin(angle)
                    pp.append(cloth(k,s,a,inner))
                short.append(hide.point(pp,hide_color(.86,a0,inner)*.89,polar_uv(.86+dy*.014,a0+dx*.021)))
            for i in range(8):
                nxt=(i+1)%8
                hide.faces_through(border[i],border[nxt],short[i],short[nxt],normal(0,.86,a0)*(-1 if inner else 1))
            holes.append(short)
        rings.append((ids,holes))
    def edge_between(left,right,normal_hint,tint):
        one=[edge.point(hide.points[i],tint) for i in left]
        two=[edge.point(hide.points[i],V(tint)*.86) for i in right]
        for j in range(len(left)):
            n=(j+1)%len(left)
            edge.faces_through(one[j],one[n],two[j],two[n],normal_hint(j))
    edge_between(rings[0][0][-1],rings[1][0][-1],lambda j:UP,[143,108,78])
    for j in range(n//8):
        a=j*TAU/16; center=shell(0,.86,a)
        near=rings[0][1][j]
        edge_between(near,rings[1][1][j],lambda i:unit(center-hide.points[near[i]][0]),[111,78,49])
    # Two small faces close the coin-bearing bottom at the cut's center.
    for inner,table in enumerate(rings):
        first=table[0][0]
        idx=hide.point([[0,.00136 if inner else .00028,0]]*3,(138,92,64) if inner else (82,53,38),[.5,.5])
        for j in range(n): hide.triangle(idx,first[j],first[(j+1)%n],UP if inner else -UP)
    return [hide,edge]


def cable(part,paths,radii,color,striped=False,sides=9):
    lines=V(paths); rings=[]
    for k,line in enumerate(lines):
        pieces=[]; prev=None
        for i,p in enumerate(line):
            axis=unit(line[min(i+1,len(line)-1)]-line[max(0,i-1)])
            seed=V([1.,0,0]) if abs(axis[0])<.85 else V([0.,1,0])
            if prev is not None and abs(np.dot(prev,axis))<.97: seed=prev
            tangent=unit(seed-np.dot(seed,axis)*axis); prev=tangent
            side=unit(np.cross(axis,tangent))
            rr=[]
            for j in range(sides):
                a=TAU*j/sides
                r=radii[i]*(1+.075*math.cos(3*a+i*.53) if striped else 1.)
                rr.append(p+r*(tangent*math.cos(a)+side*math.sin(a)))
            pieces.append(rr)
        rings.append(pieces)
    rings=V(rings); ids=[]
    for i in range(lines.shape[1]):
        row=[]
        for j in range(sides):
            shade=(.88+.14*math.cos(TAU*j/sides*3+i*.53)) if striped else 1.
            row.append(part.point(rings[:,i,j],V(color)*shade))
        ids.append(row)
    for i in range(len(ids)-1):
        for j in range(sides):
            nxt=(j+1)%sides
            part.faces_through(ids[i][j],ids[i][nxt],ids[i+1][j],ids[i+1][nxt],rings[0,i,j]-lines[0,i])
    for end,neighbor in [(0,1),(-1,-2)]:
        cap=part.point(lines[:,end],V(color)*.78)
        for j in range(sides): part.triangle(cap,ids[end][j],ids[end][(j+1)%sides],lines[0,end]-lines[0,neighbor])


def cord():
    braid=Part("Twisted flax passing through sixteen punched slits",.87)
    # The two ends come out together at the left, behind the contents.
    # Closed, the surplus is doubled back into a flat slip loop.
    start=-math.pi*.5
    end=start+TAU*(15/16)
    paths=[]
    for k in STAGES:
        pp=[]
        for a in np.linspace(start,end,241):
            wave=math.sin((a-start)*8)
            displacement=.00152*math.tanh(3.9*wave)-.00051
            pp.append(shell(k,.86,a)+normal(k,.86,a)*displacement)
        paths.append(pp)
    cable(braid,paths,[.00072]*241,(155,125,86),True,7)
    def catmull(points):
        p=V([points[0]]+list(points)+[points[-1]])
        result=[]
        for j in range(1,len(p)-2):
            a,b,c,d=p[j-1:j+3]
            for t in np.arange(8)/8:
                result.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
        return result+[p[-2]]
    for side,a in enumerate([start,end]):
        knots=[[],[],[]]
        first=[shell(k,.86,a)-normal(k,.86,a)*.00045 for k in STAGES]
        controls=[
          [(-.022,.055,-.006),(-.030,.051,-.011),(-.033,.047,-.010),(-.030,.048,-.007),(-.030,.052,-.011),
           (-.039,.051,-.017),(-.037,.041,-.024),(-.027,.020,-.026),(-.030,.030,-.025),(-.037,.045,-.019),(-.031,.051,-.010)],
          [(-.044,.040,-.008),(-.048,.036,-.014),(-.052,.031,-.012),(-.048,.032,-.010),(-.048,.036,-.013),
           (-.062,.031,-.017),(-.071,.019,-.023),(-.069,.011,-.026),(-.061,.013,-.025),(-.052,.022,-.019),(-.045,.025,-.016)],
          [(-.073,.013,-.005),(-.077,.009,-.004),(-.082,.005,-.004),(-.084,.003,-.005),(-.086,.002,-.006),
           (-.090,.0016,-.009),(-.094,.0013,-.013),(-.096,.0014,-.018),(-.094,.0014,-.022),(-.090,.0016,-.026),(-.087,.00145,-.029)]]
        for k in STAGES:
            raw=V(controls[k],dtype=float)
            if side:
                raw[:,2]+=np.linspace(-.007,.010,len(raw))
                if k==0: raw[5:,0]+=.009; raw[5:,1]-=.010
                if k==1: raw[6:,2]+=.014
                if k==2: raw[5:,2]+=np.linspace(.003,.032,len(raw)-5)
            knots[k]=catmull([first[k]]+list(raw))
        n=len(knots[0]); radii=[.00074*(1-.12*soft((j/n-.87)/.13)) for j in range(n)]
        cable(braid,knots,radii,(155,124,84),True,7)
    return braid


def coin(kind):
    # Worn, hand-finished blanks. The remaining relief is made of ordinary
    # short strokes and border beads. Nothing purports to name a mint or king.
    name,radius,high,dull,rub,rough,metal=[
        ("Broad rubbed silver-gray coin",.0114,.00165,(112,109,98),(179,172,147),.56,.58),
        ("Clipped dark bronze coin",.00955,.00138,(97,75,51),(153,123,82),.62,.46),
        ("Small uneven copper coin",.0077,.00122,(106,67,47),(164,110,76),.64,.45)][kind]
    part=Part(name,rough,metal)
    def outer(a):
        rad=radius*(1+.023*math.sin(3*a+.74*kind)+.012*math.sin(7*a+kind)+.008*math.cos(11*a))
        if kind==1: rad=min(rad,.79*radius/max(.001,math.cos(a+.66)))
        return rad
    def face(a,r,top):
        waviness=high*.065*(math.sin(3.7*r+2*a)+.40*math.sin(5*a-r))*r
        # A low circular border remains only in places on each face.
        relief=.000145*math.exp(-((r-.800)/.052)**2)*(.64+.36*math.cos(2*a-.22*kind))
        curve=high*.07*(1-r*r)
        if top: return high+relief+curve+waviness
        return .00012-curve+waviness*.36
    n=80
    heights=[(.00006,0),(.17,0),(.37,0),(.57,0),(.72,0),(.78,0),(.81,0),(.84,0),(.935,0),
             (.979,0),(1,.20),(1,.67),(.984,.92),(.956,1),(.855,1),(.812,1),(.778,1),(.71,1),(.56,1),(.40,1),(.20,1),(.00006,1)]
    ids=[]
    for r,q in heights:
        ring=[]
        for j in range(n):
            a=TAU*j/n; real=r*outer(a)
            y=(1-q)*face(a,r,False)+q*face(a,r,True)
            p=V([math.cos(a)*real,y,math.sin(a)*real])
            worn=.41+.24*math.cos(a*3+r*6-kind)+.09*math.sin(7*a+r*5)+.09*math.cos(33*a+4*r)
            if .15<q<.9: worn+=.19
            if abs(r-.81)<.014: worn+=.19
            patina=mix(dull,rub,max(0,min(1,worn)))
            ring.append(part.v(p,patina))
        ids.append(ring)
    for i in range(len(ids)-1):
        for j in range(n):
            k=(j+1)%n
            hint=UP if i>=12 else (-UP if i<9 else V([math.cos(TAU*j/n),0,math.sin(TAU*j/n)]))
            part.faces_through(ids[i][j],ids[i][k],ids[i+1][j],ids[i+1][k],hint)
    # Flattened dies leave incomplete, broad relief. Relief tapers into
    # the original face at both ends, never a crisp modern inscription.
    def mark(coords,width,relief,shade):
        coords=V(coords)*radius
        rows=[]
        for j,(x,z) in enumerate(coords):
            tangent=unit(coords[min(j+1,len(coords)-1)]-coords[max(0,j-1)])
            side=V([-tangent[1],tangent[0]])
            f=.25+.75*math.sin(math.pi*j/(len(coords)-1))**.65
            row=[]
            for h in [-1,-.55,0,.55,1]:
                xx,zz=[x,z]+side*width*h*f
                a=math.atan2(zz,xx); r=math.hypot(xx,zz)/outer(a)
                y=face(a,r,True)-.000025+relief*(1-h*h)*f
                row.append(part.v(V([xx,y,zz]),mix(dull,rub,shade+.13*(1-h*h))))
            rows.append(row)
        for i in range(len(rows)-1):
            for j in range(4): part.faces_through(rows[i][j],rows[i][j+1],rows[i+1][j],rows[i+1][j+1],UP)
    if kind==0:
        # A pair of nearly rubbed-out straight strokes and a broken circle.
        mark([(x,-.12+.08*x) for x in np.linspace(-.49,.47,13)],.00082,.00019,.61)
        mark([(.03+.09*z,z) for z in np.linspace(-.43,.56,17)],.00066,.00015,.59)
        mark([(.43*math.cos(a),.43*math.sin(a)) for a in np.linspace(.33,1.57,12)],.00053,.00014,.56)
    elif kind==1:
        mark([(.31*math.cos(a)-.11,.45*math.sin(a)) for a in np.linspace(-.84,2.76,18)],.00075,.00019,.63)
        mark([(x,.09+.26*x) for x in np.linspace(-.36,.49,13)],.00051,.00014,.57)
    else:
        mark([(.05+.20*math.cos(a),-.09+.28*math.sin(a)) for a in np.linspace(.24,4.83,16)],.00058,.00016,.63)
    for j in range([20,15,12][kind]):
        if (j+3*kind)%7 in [1,2] or (j+kind)%9==5: continue
        a=TAU*j/[20,15,12][kind]
        mark([(.67*math.cos(v),.67*math.sin(v)) for v in np.linspace(a-.049,a+.051,5)],.00028,.00011,.52)
    return part


def button():
    horn=Part("Plain two-hole horn button with rubbed amber edge",.59)
    r=.00775
    def upper(x,z):
        radius=math.hypot(x,z)/r
        return .00185+.00072*math.exp(-((radius-.817)/.14)**2)+.00020*radius**2+.0001*math.cos(3*x/r+z/r)
    def shade(x,z):
        radius=math.hypot(x,z)/r
        streak=.5+.5*math.sin(11*x/r+4*z/r+math.sin(5*z/r))
        return mix((81,62,43),(155,113,70),.22+.51*radius**2+.13*streak)
    n=56
    # Two half-discs meet on the midline. Each has its own actual bore
    # through the full horn thickness, with a slightly flared polished lip.
    for sign in [-1,1]:
        cx=.00245*sign; hole=.00100
        def to_edge(a):
            dx,dz=math.cos(a),math.sin(a)
            dis=-cx*dx+math.sqrt(r*r-cx*cx*dz*dz)
            if dx*sign<-.0001: dis=min(dis,-cx/dx)
            return dis
        for upper_face in [False,True]:
            rows=[]
            for t in [0.,.06,.17,.34,.58,.80,1.]:
                row=[]
                for j in range(n):
                    a=TAU*j/n
                    d=mix(hole*1.27,to_edge(a),t)
                    x=cx+d*math.cos(a); z=d*math.sin(a)
                    y=upper(x,z) if upper_face else .0001
                    row.append(horn.v(V([x,y,z]),shade(x,z)*(.76 if not upper_face else 1.)))
                rows.append(row)
            for i in range(len(rows)-1):
                for j in range(n):
                    k=(j+1)%n
                    horn.faces_through(rows[i][j],rows[i][k],rows[i+1][j],rows[i+1][k],UP if upper_face else -UP)
        walls=[]
        for frac,rad in [(0,1.27),(.17,1.),(.76,.95),(1,1.27)]:
            row=[]
            for j in range(n):
                a=TAU*j/n; x=cx+hole*rad*math.cos(a); z=hole*rad*math.sin(a)
                row.append(horn.v(V([x,.0001*(1-frac)+upper(x,z)*frac,z]),shade(x,z)*(.51+.33*abs(2*frac-1))))
            walls.append(row)
        for i in range(len(walls)-1):
            for j in range(n):
                k=(j+1)%n
                horn.faces_through(walls[i][j],walls[i][k],walls[i+1][j],walls[i+1][k],V([-math.cos(TAU*j/n),0,-math.sin(TAU*j/n)]))
    rim=[]
    for frac,rad in [(0,1.),(.19,1.021),(.70,1.019),(1,1.)]:
        row=[]
        for j in range(n*2):
            a=TAU*j/(n*2); x=rad*r*math.cos(a);z=rad*r*math.sin(a)
            row.append(horn.v(V([x,.0001*(1-frac)+upper(x,z)*frac,z]),shade(x,z)*1.13))
        rim.append(row)
    for i in range(len(rim)-1):
        for j in range(n*2):
            k=(j+1)%(n*2);a=TAU*j/(n*2)
            horn.faces_through(rim[i][j],rim[i][k],rim[i+1][j],rim[i+1][k],V([math.cos(a),0,math.sin(a)]))
    return horn


def normals(p,faces):
    raw=np.cross(p[faces[:,1]]-p[faces[:,0]],p[faces[:,2]]-p[faces[:,0]])
    n=np.zeros_like(p)
    for j in range(3):np.add.at(n,faces[:,j],raw)
    lens=np.linalg.norm(n,axis=1); good=lens>1.e-20
    n[good]/=lens[good,None]; n[~good]=UP
    return n


def grain(path):
    rng=np.random.default_rng(3012)
    size=256; yy,xx=np.mgrid[:size,:size]
    def noise(n):
        image=Image.fromarray(rng.integers(0,256,(n,n),dtype=np.uint8))
        return np.asarray(image.resize((size,size),Image.Resampling.BICUBIC),dtype=float)/255.-.5
    fleck=noise(97); scars=np.zeros((size,size),float)
    for i in range(215):
        x,z=rng.integers(0,size,2);dx=(xx-x+size/2)%size-size/2; dz=(yy-z+size/2)%size-size/2
        length=rng.uniform(1.7,5.8); width=rng.uniform(.55,.95);a=rng.normal(-.27,.5)
        along=dx*math.cos(a)+dz*math.sin(a);cross=dz*math.cos(a)-dx*math.sin(a)
        scars+=np.exp(-(along/length)**2-(cross/width)**2)
    v=np.uint8(np.clip(235+15*noise(15)+13*noise(45)+11*fleck-11*scars,0,255))
    Image.fromarray(np.dstack([v,v,v])).save(path)


def main():
    items=[("Bram's gathered hide purse","",leather()+[cord()],["Slip loop loosened","Rolled open on the table"]),
           ("Broad coin","_broad_coin",[coin(0)],[]),("Clipped coin","_clipped_coin",[coin(1)],[]),
           ("Little coin","_little_coin",[coin(2)],[]),("One plain horn button","_horn_button",[button()],[])]
    spec={"items":[]}; data=[]
    for name,file,parts,poses in items:
        item={"name":name,"file":file,"poses":poses,"parts":[]}
        if poses:
            all_points=np.vstack([V(part.points,dtype=float) for part in parts])
            for k in [0,2]:
                xyz=all_points[:,k,:]
                print(("Closed" if k==0 else "Open")+" purse and its cord (min/max, metres):",
                      np.round(xyz.min(axis=0),5),np.round(xyz.max(axis=0),5),flush=True)
        for part in parts:
            positions=np.transpose(V(part.points,dtype=float),(1,0,2))
            tri=V(part.faces,dtype="<i4")
            regular=normals(positions[0],tri)
            data.extend([positions[0].astype("<f4").tobytes(),regular.astype("<f4").tobytes(),
                         V(part.colors,dtype="u1").tobytes(),V(part.uv,dtype="<f4").tobytes(),
                         tri[:,[0,2,1]].astype("<i4").tobytes()])
            for sample in positions[1:]:
                data.extend([(sample-positions[0]).astype("<f4").tobytes(),
                             (normals(sample,tri)-regular).astype("<f4").tobytes()])
            item["parts"].append({"name":part.name,"roughness":part.rough,"metal":part.metal,
                                  "hide":part.hide,"vertices":len(positions[0]),"indices":tri.size})
        spec["items"].append(item)
    with tempfile.TemporaryDirectory(prefix="brams-little-purse-") as folder:
        tmp=Path(folder); (tmp/"project.godot").write_text("config_version=5\n")
        with (tmp/"blank.bin").open("wb") as f:
            f.write((json.dumps(spec,separators=(",",":"))+"\n").encode())
            for chunk in data: f.write(chunk)
        grain(tmp/"hide.png")
        shutil.copy2(HERE/"bake_purse.gd",tmp/"bake_purse.gd")
        subprocess.run(["godot","--headless","--path",str(tmp),"--script","res://bake_purse.gd","--",
                        str(tmp/"blank.bin"),str(OUT),str(tmp/"hide.png")],check=True)


if __name__=="__main__": main()
