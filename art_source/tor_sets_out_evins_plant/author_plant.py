"""A sound earthenware pot, dry roots and the novice's still-tied plant.

The pot origin is the bottom of the foot ring. The clay marks, wood support,
hemp tie and withered blades are fixed together; the smith moves one object.
The second native mesh is a replacement step for a sector without the old
opening furniture. Its footprint and height follow the original StoneStep.
"""
import json
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image,ImageFilter

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/"narrative_props/prologue"))
from author_sella_gate import Figure, GAME, UP as Y, SIDE as X, FRONT as Z, unit
V=np.asarray
TAU=math.tau
BASE=GAME/"assets/narrative_props/greyfen"
HELD=V([.110,.348,-.044]);SET=V([.159,.200,.032])
PROFILE=V([[0.,.048],[.0008,.052],[.0032,.054],[.007,.054],[.010,.0525],
           [.014,.054], [.025,.059], [.041,.066],[.065,.073],[.083,.0776],[.103,.081],
           [.122,.0834],[.127,.0836],[.130,.0874],[.133,.089],[.139,.0898],
           [.143,.0888],[.1455,.0864],[.1457,.0823],[.144,.0793]])
RNG=np.random.default_rng(642111)


def radius(y,a):
    base=np.interp(y,PROFILE[:16,0],PROFILE[:16,1])
    return uneven(float(base),y,a)


def uneven(r,y,a):
    return r+.00063*math.sin(3*a+.6+5*y)+.00040*math.sin(a-.37)+.00019*math.sin(7*a+9*y)


def pot_point(y,a):
    r=radius(y,a);return V([r*math.sin(a),y,r*math.cos(a)])


def clay(fig):
    rows=[]
    aa=np.linspace(0,TAU,89)
    # Pressed-in foot and wheel-thrown body. The rim rolls back inside so it
    # has a true edge, including where Tor's thumbs overshadow the lip.
    profile=np.concatenate((PROFILE,[[.132,.0774],[.119,.0775],[.109,.0751]]))
    for y,r in profile:
        row=[]
        for a in aa:
            rr=uneven(r,y,a)
            lip=.00063*math.sin(2*a+.7)*min(1.,y/.107)**2
            row.append([rr*math.sin(a),y+lip,rr*math.cos(a)])
        rows.append(row)
    fig.rings("thrown_clay",rows[:14],2)
    fig.rings("rim",rows[13:19],2)
    fig.rings("inside",rows[18:],2)
    # Slightly recessed base cap leaves the ring as the only pot/step contact.
    for r,y in [(.045,.0027),(.007,.0029),(.0001,.003)]:
        row=[[r*math.sin(a),y,r*math.cos(a)] for a in aa]
        fig.rings("inside",[rows[0],row])
        rows[0]=row
    for y in (.028,.031,.088,.091,.119):
        row=[]
        for a in aa:
            yy=y+.00043*math.sin(4*a+.2+y*5)
            row.append(pot_point(yy,a)+.00023*V([math.sin(a),0,math.cos(a)]))
        fig.cord("wheel_line",row,[.00037]*len(row),.52,5)
    # Dry soil is a shallow settled surface inside the lip, recessed from the rim.
    rings=[]
    for k in np.linspace(0,1,12):
        row=[]
        for a in aa:
            rr=.0751*k
            y=.108+.0037*k*k+.0006*k*math.sin(7*a+k*3)+.0014*k*math.cos(4*a-k*2)
            row.append([rr*math.sin(a),y,rr*math.cos(a)])
        rings.append(row)
    fig.rings("soil",rings)
    for i in range(53):
        a=RNG.uniform(-math.pi,math.pi);r=.071*math.sqrt(RNG.random())
        pt=V([r*math.sin(a),.1094+.004*(r/.075)**2,r*math.cos(a)])
        w=RNG.uniform(.0008,.0025);path=[pt-X*w,pt+.00055*Y,pt+X*w+.00055*Z]
        fig.cord("earth_grit",path,[w*.45,w,w*.15],.72,5)


def branch(fig,label,points,r):
    fig.cord(label,V(points),r,.85,7)


def plant(fig):
    foot=V([-.019,.107,-.017])
    stake_tip=V([-.032,.346,-.023])
    stake_axis=unit(stake_tip-foot)
    # A whittled splinter with a visibly uneven tip. No leaf sprouts from it.
    across=unit(np.cross(stake_axis,Z));back=np.cross(stake_axis,across)
    rings=[]
    for t,rad in [(0,.0038),(.4,.0035),(.75,.0032),(.96,.0027),(1,.0020)]:
        p=(1-t)*foot+t*stake_tip
        rings.append([p+rad*(math.cos(a)*across+.77*math.sin(a)*back)
                     +stake_axis*.00064*t*t*math.sin(2*a+.8) for a in np.linspace(0,TAU,8)])
    fig.rings("stick",rings)
    fig.rings("stick_end",[rings[-1],[stake_tip+Y*.0013 for _ in rings[-1]]])
    stalk=V([[.011,.107,.011],[.007,.142,.008],[-.004,.181,.006],[-.018,.222,-.005],
             [-.020,.254,-.013],[-.015,.281,-.004],[-.007,.301,.007],[.005,.317,.010],
             [.018,.320,.015],[.024,.311,.023]])
    branch(fig,"stalk",stalk,[.0036,.00335,.0030,.0028,.0025,.00215,.0019,.00155,.0012,.00067])
    contact=V([-.021,.247,-.017])
    ta=np.linspace(0,TAU*2.22,69)
    for strand in range(2):
        path=[]
        for j,a in enumerate(ta):
            twist=17*a+strand*math.pi
            path.append(contact+V([(.0088+.00025*math.cos(twist))*math.cos(a),
                                   .00199*j/len(ta)+.00039*math.sin(twist),(.0076+.00029*math.cos(twist))*math.sin(a)]))
        fig.cord("hemp",path,[.00074]*len(path),.85,5)
    branch(fig,"hemp",[contact+V([.003,.0025,.0077]),contact+V([.007,.002,.009]),contact+V([.009,-.0007,.0068]),
                         contact+V([.004,-.0023,.006]),contact+V([-.003,-.0081,.011])],[.0012,.0011,.0012,.0011,.00046])
    branch(fig,"hemp",[contact+V([.004,.0017,.0075]),contact+V([.011,-.005,.011]),
                        contact+V([.013,-.011,.013])],[.0011,.0009,.00034])
    # Brittle petioles and a few folded, papery blades. There is deliberately
    # no green gloss: the reader should be able to tell why daylight won't help.
    for base,vec,length,breadth,sag,side in [
        (stalk[2],[-.85,.09,.22],.054,.008,.039,-1),(stalk[3],[.83,.17,.42],.058,.011,.049,1),
        (stalk[5],[-.65,.26,.56],.060,.009,.041,-1),(stalk[6],[.61,.07,-.77],.046,.008,.028,1),
        (stalk[8],[.54,-.12,.52],.024,.0056,.022,1)]:
        v=unit(V(vec)); cross=unit(np.cross(v,Y))*side
        pet=base+v*(length*.37)
        branch(fig,"stalk",[base,base+v*(length*.18)+Y*.0009,pet],[.0016,.00115,.00066])
        rows=[]
        for t in np.linspace(0,1,16):
            mid=pet+v*length*t-Y*sag*t*t+cross*.005*math.sin(t*math.pi)
            width=breadth*math.sin((.018+.968*t)*math.pi)**.64
            twist=t*.87+.21
            wing=cross*math.cos(twist)+Y*math.sin(twist)
            row=[mid-width*wing+Y*width*.53*(1+.20*math.cos(9*t)),mid-.0011*Y,
                 mid+width*wing*.87+Y*width*.36*(.95+.25*math.sin(10*t))]
            rows.append(row)
        for i,surf in enumerate(("leaf_top","leaf_reverse")):
            fig.rings(surf,[r[i:i+2] for r in rows])
        fig.cord("midrib",[r[1]+Y*.00035 for r in rows],np.linspace(.00063,.0001,len(rows)),.65,4)


def doorstep():
    f=Figure();corners=V([[-.300,-.198],[-.263,-.240],[.249,-.240],[.300,-.195],
                           [.300,.187],[.243,.240],[-.250,.240],[-.300,.197]])
    loops=[]
    for y,factor in ((.0002,.97),(.020,1.),(.155,1.),(.193,.978),(.200,.945)):
        row=[]
        for i,(x,z) in enumerate(corners):
            row.append([x*factor,y if y in (.0002,.200) else y+.003*math.sin(i*1.13),z*factor])
        loops.append(V(row))
    for i in range(4):
        f.rings("stone",[list(loops[i])+[loops[i][0]],list(loops[i+1])+[loops[i+1][0]]],2)
    pts=np.vstack(([[0,.200,0]],loops[-1]))
    f.add("stone",pts,[(0,(i+1)%8+1,i+1) for i in range(8)],[(p[0]*1.55+.48,p[2]*1.55+.50) for p in pts])
    return f


def images(tmp):
    x,y=np.meshgrid(np.arange(192),np.arange(192))
    cells=Image.fromarray(RNG.integers(0,255,(35,35),dtype=np.uint8)).resize((192,192),Image.Resampling.BICUBIC)
    grit=RNG.normal(0,2,(192,192))
    wheel=2.9*np.sin(y*.61+.39*np.sin(x*.06))+1.3*np.cos(y*1.23+x*.011)
    c=216+wheel+grit+(V(cells,float)-128)*.065
    img=np.stack([c*1.027,c*.993,c*.966],axis=2)
    Image.fromarray(np.uint8(np.clip(img,0,255))).save(tmp/"slip.png")
    im=Image.open(GAME/"assets_external/textures/runtime/medieval_brick_albedo.jpg").convert("RGB")
    w,h=im.size
    patch=im.crop((int(.305*w),int(.292*h),int(.465*w),int(.388*h))).resize((192,144),Image.Resampling.LANCZOS)
    patch=patch.filter(ImageFilter.SMOOTH)
    raw=V(patch,float); g=raw@V([.30,.58,.12]);g=np.clip(215+(g-g.mean())*.73,128,249)
    Image.fromarray(np.uint8(np.stack([g,g*.991,g*.966],axis=2))).save(tmp/"stone.png")


def main():
    global RNG
    RNG=np.random.default_rng(642111)
    fig=Figure();clay(fig);plant(fig)
    with tempfile.TemporaryDirectory(prefix="evins-dead-plant-") as work:
        tmp=Path(work);(tmp/"project.godot").write_text("config_version=5\n")
        for name,m in [("evins_dead_plant",fig),("evins_doorstep",doorstep())]:
            (tmp/(name+".json")).write_text(json.dumps(m.surfaces,separators=(",",":")))
        images(tmp);shutil.copy2(HERE/"bake_plant.gd",tmp/"bake_plant.gd")
        subprocess.run(["godot","--headless","--path",str(tmp),"--script","res://bake_plant.gd",
                        "--",str(BASE)],check=True)


if __name__=="__main__":main()
