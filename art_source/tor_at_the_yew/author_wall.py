"""Build the broken cemetery wall, its yew and Tor's three driven-iron wedges.

Coordinates are metres in the chain performance: X along the wall, Y up, +Z
on the working side. No chain, character, bell or gameplay collision is baked.
Run with the project's art Python and Godot on PATH.
"""
import json
import math
from pathlib import Path
import shutil
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageFilter

HERE=Path(__file__).resolve().parent
GAME=HERE.parents[1]/"outputs/AshenOathTheRoadBetweenCrowns"
ART=GAME/"assets_external"
rng=np.random.default_rng(503125)
V=np.asarray
Y=V([0.,1.,0.])
Z=V([0.,0.,1.])
X=V([1.,0.,0.])
TAU=math.tau
parts={}


def unit(v):
    return v/max(1.e-12,np.linalg.norm(v))


def tri(node, finish, points, toward, tone=(1.,1.,1.), uv=None):
    pts=V(points,dtype=float)
    cross=np.cross(pts[1]-pts[0],pts[2]-pts[0])
    if np.linalg.norm(cross)<1.e-11: return
    n=unit(cross)
    if n@toward<0:n=-n; order=[0,1,2]
    else:order=[0,2,1]
    normal_axis=int(np.argmax(abs(n)))
    if uv is None:
        ij=([2,1],[0,2],[0,1])[normal_axis]
        uv=pts[:,ij]*3.1
    surf=parts.setdefault(node,{}).setdefault(finish,{"p":[],"n":[],"uv":[],"rgb":[]})
    colors=np.broadcast_to(tone,(3,3))
    surf["p"].extend(pts[order].round(6).ravel().tolist())
    surf["n"].extend(np.broadcast_to(n,(3,3)).round(5).ravel().tolist())
    surf["rgb"].extend(colors[order].round(4).ravel().tolist())
    surf["uv"].extend(V(uv)[order].round(5).ravel().tolist())


def quad(node, finish, a,b,c,d,normal,tone,uv=None):
    pts=V([a,b,c,d])
    for ids in ([0,1,2],[0,2,3]):
        tri(node,finish,pts[ids],normal,tone,V(uv)[ids] if uv is not None else None)


def box(node,finish,lo,hi,tone):
    x,y,z=lo; xx,yy,zz=hi
    for ring,axis in [
        ([[x,y,zz],[xx,y,zz],[xx,yy,zz],[x,yy,zz]],Z),
        ([[x,y,z],[xx,y,z],[xx,yy,z],[x,yy,z]],-Z),
        ([[x,y,z],[x,y,zz],[x,yy,zz],[x,yy,z]],-X),
        ([[xx,y,z],[xx,y,zz],[xx,yy,zz],[xx,yy,z]],X),
        ([[x,yy,z],[xx,yy,z],[xx,yy,zz],[x,yy,zz]],Y),
        ([[x,y,z],[xx,y,z],[xx,y,zz],[x,y,zz]],-Y)]:
        quad(node,finish,*ring,axis,tone)


def rock(x0,x1,y0,y1,front=.056,back=-.328,flat=False):
    w,h=x1-x0,y1-y0
    if w<.029 or h<.008:return
    center=V([.5*(x0+x1),.5*(y0+y1)])
    chamfer=min(h*.23,w*.15)
    c=chamfer*rng.uniform(.51,1.44,8)
    # Set the individual bedding planes. Left/right sides change angle
    # independently; the tooth at a split corner belongs to that stone.
    xy=V([[x0+c[0],y0],[x0+w*.51,y0+rng.uniform(0,.007)],
          [x1-c[1],y0],[x1,y0+c[2]],[x1-rng.uniform(0,.006),center[1]],
          [x1,y1-c[3]],[x1-c[4],y1],[x0+w*.62,y1 if flat else y1-rng.uniform(.001,.010)],
          [x0+w*.27,y1 if flat else y1-rng.uniform(.001,.009)],[x0+c[5],y1],
          [x0,y1-c[6]],[x0+rng.uniform(0,.010),y0+h*.45],[x0,y0+c[7]]])
    tint=V([.95,.947,.925])*rng.uniform(.78,1.13)
    tint*=rng.choice([[.99,1.02,.98],[1.04,.998,.96],[.95,.99,1.025]])
    rings=[]
    for z,shrink in ((back,.94),(back+.017,1.),(front-.020,1.),(front,.951)):
        profile=center+(xy-center)*V([1.-(1.-shrink)*.36,shrink])
        if flat:
            profile[6:10,1]=y1
        points=np.column_stack((profile,np.full(len(xy),z)))
        points[:,2]+=rng.uniform(-.002,.002,len(xy)) if flat else rng.uniform(-.004,.004,len(xy))
        rings.append(points)
    bodycenter=V([*center,(front+back)*.5])
    for lo,hi in zip(rings,rings[1:]):
        for j in range(len(xy)):
            k=(j+1)%len(xy)
            face=[lo[j],lo[k],hi[k],hi[j]]
            if flat and j in (6,7,8): n=Y
            else:n=V(face).mean(0)-bodycenter
            strength=(.90 if n[1]<-.02 else .98) + rng.uniform(-.03,.015)
            quad("Wall","stone",*face,n,tint*strength)
    speck=rng.uniform(-.006,.007)
    for row,sgn in ((rings[-1],1),(rings[0],-1)):
        middle=V([*center,(front+speck+.002) if sgn>0 else back-.003])
        for j in range(len(xy)):
            k=(j+1)%len(xy)
            tri("Wall","stone",[row[j],row[k],middle],Z*sgn,tint)


def course(l,r,lo,hi,typ=.36):
    n=max(1,round((r-l)/typ))
    lengths=rng.uniform(.67,1.28,n)
    edges=l+(r-l)*np.r_[0.,np.cumsum(lengths)]/lengths.sum()
    for a,b in zip(edges,edges[1:]):
        rock(a+.004,b-.004,lo+rng.uniform(.001,.006),hi-rng.uniform(.002,.007),
             .055+rng.uniform(-.015,.012),-.325+rng.uniform(-.01,.011))


def mortar(l,r,lo,hi):
    if r>l and hi>lo:box("JointBedding","mortar",(l,lo,-.294),(r,hi,.021),(.89,.925,.86))


def masonry():
    l,r=-1.74,1.66
    # Mortar stops at the real root passage and working opening, even behind
    # the facing stones. Light can be seen through the entire chain channel.
    for a,b,lo,hi in [(l,r,-.044,.104),(l,1.02,.103,.322),(1.225,r,.103,.322),
                        (l,r,.322,.850),(l,.364,.850,.970),(.579,r,.850,.970),
                        (l,r,.970,1.108),(-1.51,1.46,1.108,1.215)]:
        mortar(a,b,lo,hi)
    course(l,r,-.045,.115,.53)
    course(l,1.025,.111,.335,.42)
    course(1.235,r,.097,.302,.42)
    rock(1.006,1.104,.105,.176,.066,-.34)
    rock(1.15,1.267,.251,.325,.080,-.34)
    course(l,r,.331,.492,.40)
    course(l,r,.494,.695,.46)
    course(l,.173,.695,.859,.38)
    # One broad supporting stone. Its bed continues under the narrow tang,
    # while its projecting clean top carries the peened mouth of the wedge.
    rock(.181,.784,.686,.8565,.100,-.342,True)
    course(.791,r,.690,.854,.405)
    course(l,.362,.859,.972,.35)
    rock(.580,.665,.8555,.964,.061,-.338,True)
    course(.669,r,.856,.974,.39)
    course(l,.092,.972,1.106,.40)
    rock(.096,.846,.968,1.123,.068,-.333,True)
    course(.849,r,.973,1.113,.34)
    course(-1.53,1.47,1.112,1.225,.485)
    for a,b,top in ((-1.72,-1.54,1.15),(-1.51,-1.15,1.274),(-1.145,-.66,1.25),
                      (-.65,-.23,1.279),(-.219,.32,1.252),(.332,.72,1.263),(.729,1.19,1.259),
                      (1.2,1.46,1.243),(1.48,1.65,1.15)):
        low=1.107 if a < -1.53 or a>1.47 else 1.221
        rock(a,b,low,top,.038+rng.uniform(-.01,.006),-.31)


def chain_x(z):
    return .25+math.sqrt(max(0.,.22**2-(z+.031)**2)) if z>=-.031 else .47


def iron_wedge(node,rows):
    # Each native section has a forged crown, slightly rolled shoulders and
    # two downward facets. Top/bottom heights are independent of width.
    rings=[]
    for x,z,half,low,high in rows:
        h=high-low
        rings.append(V([[x-half*.77,high,z],[x+half*.75,high,z],
                        [x+half,high-min(.0028,h*.19),z],
                        [x+half*.91,low+.0010,z],[x+half*.65,low,z],
                        [x-half*.76,low,z],[x-half,low+.0012,z],
                        [x-half*.98,high-min(.0030,h*.22),z]]))
    for k,(a,b) in enumerate(zip(rings,rings[1:])):
        for j in range(8):
            n=(j+1)%8
            normal=(a[j]+a[n])*.5-a.mean(0)
            mat="iron"
            if node=="BearingWedge" and j==0 and k in (1,2,3):mat="bearing"
            value=1.+(.06 if j in (1,7) else -.04)+.025*math.sin(k*1.7+j*.85)
            quad(node,mat,a[j],a[n],b[n],b[j],normal,V([value,.985*value,.96*value]))
    for row,sign in ((rings[0],1),(rings[-1],-1)):
        for j in range(8):
            tri(node,"iron",[row.mean(0),row[j],row[(j+1)%8]],Z*sign,(.99,.97,.92))


def wedges():
    levels=[(.115,.0265,.8790),(.085,.0241,.8898),(.068,.0237,.88990),
            (.045,.0218,.88990),(.025,.0197,.88980),(.005,.0168,.8859),
            (-.036,.0124,.8725),(-.084,.0062,.8603),(-.106,.0028,.8584)]
    iron_wedge("BearingWedge",[(chain_x(z),z,w,.8559,top) for z,w,top in levels])
    # A sheared lip of sill stone holds the tapering outside edge. On the
    # working line the polished crown remains open, even with the chain taut.
    rock(.479,.539,.8588,.8695,.000,-.114,True)
    # Lateral key driven lengthwise into the joint between cheek and cap.
    # It is outside the clear aperture; its far end dies between their beds.
    side=[(.604,.103,.019,.956,.9738),(.603,.091,.0188,.957,.9750),
          (.602,.069,.0168,.959,.9714),(.601,.046,.0138,.960,.9702),
          (.604,.011,.0115,.961,.9694),(.608,-.041,.005,.963,.9678),
          (.612,-.075,.0027,.9638,.9663)]
    iron_wedge("SideWedge",side)
    # The spare has an asymmetrically upset striking head. Its narrow end
    # stands in the damp earth and its head actually leans against the wall.
    spare=[(.853,.158,.007,-.001,.006),(.850,.149,.010,.015,.022),
           (.841,.126,.014,.052,.064),(.831,.100,.017,.098,.114),
           (.818,.075,.020,.147,.169),(.813,.062,.021,.168,.192),
           (.815,.050,.020,.174,.194)]
    iron_wedge("SpareWedge",spare)
    for off,width in ((-.010,.0010),(-.003,.0013),(.005,.00072)):
        for z0,z1 in ((.026,.048),(.048,.065),(.065,.081)):
            a=V([chain_x(z0)+off,.88999,z0]);b=V([chain_x(z1)+off,.88999,z1])
            quad("BearingWedge","polish",a-width*.48*X,b-width*.26*X,b+width*.33*X,a+width*.45*X,Y,(.91,.97,1.))


def soil(x,z):
    worn=math.exp(-((x+.11)/.83)**2-((z-.47)/.84)**2)
    return -.004+(.007*math.sin(x*8.+z*2.4)+.007*math.sin(z*5.-x*1.3))*(1.-.94*worn)


def ground():
    xs=np.linspace(-2.20,2.15,32)
    zs=np.linspace(-1.38,1.97,26)
    rows=[]
    for j,z in enumerate(zs):
        row=[]
        for i,x in enumerate(xs):
            dx=0 if i in (0,len(xs)-1) else rng.uniform(-.024,.024)
            dz=0 if j in (0,len(zs)-1) else rng.uniform(-.018,.018)
            xx,zz=x+dx,z+dz
            row.append(V([xx,soil(xx,zz),zz]))
        rows.append(row)
    for j in range(len(rows)-1):
        for i in range(len(xs)-1):
            a,b,c,d=rows[j][i],rows[j][i+1],rows[j+1][i+1],rows[j+1][i]
            value=.95+.046*math.sin(a[0]*1.7-a[2]*2.)+rng.uniform(-.016,.016)
            quad("Ground","soil",a,b,c,d,Y,V([value,.98*value,.89*value]),
                 [[p[0]*.92,p[2]*.92] for p in (a,b,c,d)])
    for _ in range(128):
        x=rng.uniform(-1.95,1.91);z=rng.uniform(-.8,1.32)
        if -.55<x<.40 and .19<z<1.10:continue
        h=soil(x,z);rad=rng.uniform(.005,.030);n=7
        hue=rng.uniform(.60,.93)*V([.92,.93,.82])
        foot=[V([x+rad*math.cos(TAU*j/n),h-.0005,z+.61*rad*math.sin(TAU*j/n)]) for j in range(n)]
        crown=V([x+rad*.105,h+rad*rng.uniform(.18,.48),z])
        for j in range(n):tri("Ground","stone",[foot[j],foot[(j+1)%n],crown],Y,hue)


def sweep(points,radii,resolution=6):
    pts=V(points); widths=V(radii);coords=[];out=[]
    for i in range(len(pts)-1):
        p,q,r,s=pts[[max(0,i-1),i,i+1,min(len(pts)-1,i+2)]]
        for t in np.arange(resolution)/resolution:
            coords.append(.5*(2*q+(-p+r)*t+(2*p-5*q+4*r-s)*t*t+(-p+3*q-3*r+s)*t**3))
            out.append(widths[i]*(1-t)+widths[i+1]*t)
    return V(coords+[pts[-1]]),np.r_[out,widths[-1]]


def root(path,radii,salt,elliptic=.83,steps=16):
    path,rr=sweep(path,radii,5)
    rows=[];previous=None;length=0.
    for k,p in enumerate(path):
        tangent=unit(path[min(k+1,len(path)-1)]-path[max(0,k-1)])
        if previous is None:
            across=unit(np.cross(tangent,Y if abs(tangent@Y)<.91 else Z))
        else: across=unit(previous-tangent*(previous@tangent))
        up=unit(np.cross(tangent,across));previous=across
        ring=[]
        for j in range(steps):
            a=TAU*j/steps; twist=.8*k/(len(path)-1)+salt
            rib=1.+.10*math.sin(5*a+twist)+.055*math.cos(8*a-twist)+.035*math.sin(3*a-2*twist)
            ring.append(p+rr[k]*rib*(math.cos(a)*across+elliptic*math.sin(a)*up))
        if k:
            newer=length+np.linalg.norm(p-path[k-1])
            for j in range(steps):
                j1=(j+1)%steps
                value=.84+.11*math.cos(5*TAU*(j+.5)/steps+twist)+.035*math.sin(salt+j*.8)
                quad("YewRoot","bark",rows[-1][j],rows[-1][j1],ring[j1],ring[j],
                     (ring[j]+ring[j1])*.5-p,V([value*1.05,value*.965,value*.84]),
                     [[j/steps,length*2.4],[(j+1)/steps,length*2.4],[(j+1)/steps,newer*2.4],[j/steps,newer*2.4]])
            length=newer
        rows.append(ring)


def yew():
    root([[1.33,-.05,-.70],[1.27,.19,-.43],[1.14,.22,-.23],[1.112,.226,-.012],
          [1.14,.200,.111],[1.186,.11,.229],[1.253,.065,.350],[1.427,.038,.575],[1.64,-.027,.757]],
         [.093,.091,.090,.076,.073,.065,.052,.034,.004],.7)
    root([[1.174,.146,.197],[1.088,.094,.239],[1.029,.049,.279],[.905,.021,.427],[.823,-.014,.503]],
         [.046,.034,.027,.015,.002],1.7,.65,13)
    root([[1.253,.062,.353],[1.403,.067,.350],[1.56,.050,.443],[1.685,.016,.479],[1.79,-.019,.488]],
         [.034,.029,.023,.016,.002],3.22,.65,13)
    root([[1.147,.20,.120],[1.184,.163,.142],[1.192,.102,.198],[1.284,.055,.256],[1.35,.016,.319],[1.42,-.012,.370]],
         [.014,.012,.009,.007,.005,.002],5.44,.75,10)
    # A short lateral shoot bears flat dark yew needles in two ranks.
    twig=[[1.17,.163,.135],[1.238,.233,.159],[1.296,.296,.172],[1.388,.345,.166]]
    root(twig,[.009,.0068,.0041,.0012],1.2,.90,8)
    spine,rr=sweep(twig,[1,1,1,1],7)
    for i in range(3,len(spine)-1):
        t=i/len(spine); tangent=unit(spine[i+1]-spine[i-1])
        lateral=unit(np.cross(tangent,Y))
        for side in (-1.,1.):
            point=spine[i]+side*.0018*lateral
            axis=unit(lateral*side+.68*tangent-.18*Y)
            size=(.023+.004*math.sin(1.27*i))*(1.-.34*t)
            mid=point+axis*size*.48+Y*.0018
            tip=point+axis*size
            edge=unit(np.cross(axis,Y))*.00130
            for a,b,n in ((mid-edge,mid+.00030*Y,Y),(mid+.00030*Y,mid+edge,Y)):
                tri("YewRoot","needle",[point,a,b],n,(.82,1.,.86))
                tri("YewRoot","needle",[a,tip,b],n,(.91,1.,.88))


def textures(folder):
    # Derive the close stone/bedding from the actual Greyfen cemetery brick
    # finish. Source grain is retained while individual photographed mortar
    # lines are excluded: the new wall has its own through-joints.
    original=Image.open(ART/"textures/runtime/medieval_brick_albedo.jpg").convert("RGB")
    original.thumbnail((1024,1024),Image.Resampling.LANCZOS)
    pix=np.asarray(original,float);lum=pix@V([.299,.587,.114])
    w=max(24,min(lum.shape)//15); selected=[]
    for y in range(0,lum.shape[0]-w,max(9,w//3)):
        for x in range(0,lum.shape[1]-w,max(9,w//3)):
            sample=lum[y:y+w,x:x+w]
            row, col=sample.mean(0),sample.mean(1)
            score=abs(np.std(sample)-15.)+.7*(np.ptp(row)+np.ptp(col))
            selected.append((score,x,y))
    _,x,y=min(selected)
    swatch=Image.fromarray(np.uint8(lum[y:y+w,x:x+w]))
    grain=swatch.resize((192,192),Image.Resampling.BICUBIC)
    ratio=np.asarray(grain,float)-np.asarray(grain.filter(ImageFilter.GaussianBlur(7)),float)
    yy,xx=np.mgrid[:192,:192];rand=np.random.default_rng(585)
    strat=1.9*np.sin((yy+.19*xx+2*np.sin(xx/19.))*TAU/30)
    field=ratio*1.55+strat+rand.normal(0,2.1,(192,192))
    color=np.clip(np.array([134,133,119])[None,None,:]+field[:,:,None],0,255)
    Image.fromarray(color.astype("uint8")).save(folder/"stone.png")
    dy,dx=np.gradient(np.asarray(grain.filter(ImageFilter.GaussianBlur(.5)),float)+.5*strat)
    n=np.dstack((-dx*.055,dy*.055,np.ones_like(dx)))
    n/=np.linalg.norm(n,axis=2)[:,:,None]
    Image.fromarray(np.uint8((n*.5+.5)*255)).save(folder/"stone_normal.png")
    soilmap=Image.open(ART/"textures/runtime/wet_mud_albedo.jpg").convert("RGB")
    soilmap.thumbnail((448,448),Image.Resampling.LANCZOS)
    soilmap.save(folder/"earth.png")
    bark=Image.open(ART/"environment/forest/Bark_TwistedTree.png").convert("L").resize((192,192),Image.Resampling.LANCZOS)
    relief=np.asarray(bark,float);relief=(relief-np.median(relief))*.28
    y,x=np.mgrid[:192,:192]
    grain=5*np.sin(TAU*x/17 +np.sin(y/31)*.7)+2.2*np.sin(TAU*(x+.063*y)/5)
    val=relief+grain+rand.normal(0,1.3,relief.shape)
    bark_color=V([116,84,65])+val[:,:,None]*V([1.0,.87,.70])
    Image.fromarray(np.uint8(np.clip(bark_color,0,255))).save(folder/"yew.png")


def main():
    masonry();wedges();ground();yew()
    marks={
        "GapMouth":[chain_x(.055),.91,.055], "GapBack":[.47,.91,-.330],
        "WedgeCrown":[chain_x(.053),.88990,.053], "SecondKey":[.603,.974,.091],
        "SpareIron":[.815,.184,.060], "YewFork":[1.175,.153,.193],
    }
    dest=GAME/"assets/narrative_props/greyfen/yew_chain_gap.scn"
    with tempfile.TemporaryDirectory(prefix="tor-at-the-cemetery-wall-") as d:
        folder=Path(d)
        (folder/"project.godot").write_text("config_version=5\n")
        (folder/"model.json").write_text(json.dumps({"parts":parts,"marks":marks},separators=(",",":")))
        textures(folder)
        shutil.copyfile(HERE/"bake_wall.gd",folder/"bake.gd")
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(folder),
                        "--script","res://bake.gd","--",str(dest)],check=True)


if __name__=="__main__":
    main()
