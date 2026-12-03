"""Cut three worn freight boards for the actual M19 of the Broken Cart.

Use Mint art Python. The retained M19 hide sets the face band and brow
standoff. The two broad boards sit over the existing Woad watch mantle; the
gate shield lives on the arm and is a separately functioning piece.
"""
from pathlib import Path
import sys
import json
import math
import subprocess
import tempfile
import numpy as np
from PIL import Image, ImageDraw

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl
V=np.asarray
rng=np.random.default_rng(603)
CELLS=3
WIDTH,HEIGHT=512,288
wood="Split freight timber";detail="Bindings and nail iron"


def unit(v):
    v=V(v,float)
    return v/max(1.e-8,np.linalg.norm(v))


class Piece:
    def __init__(self):self.parts={};self.marks={}
    def tri(self,mat,bone,vertices,uv,shade):
        s=self.parts.setdefault(mat,dict(p=[],n=[],uv=[],c=[],bone=[]))
        a,b,c=V(vertices)
        n=unit(np.cross(b-a,c-a))
        if np.linalg.norm(n)<.4:return
        for pt,tex,col in zip((a,b,c),uv,shade):
            s["p"].append(pt.round(7).tolist());s["n"].append(n.round(6).tolist())
            s["uv"].append(list(tex));s["c"].append(list(col));s["bone"].append(bone)
    def quad(self,mat,bone,vs,uv,col):
        if np.ndim(col)==1:col=[col]*4
        for ids in ((0,1,2),(0,2,3)):self.tri(mat,bone,[vs[i] for i in ids],[uv[i] for i in ids],[col[i] for i in ids])
    def strip(self,bone,points,w,thick,tan,color):
        p=V(points);rows=[]
        for i,v in enumerate(p):
            forward=unit(p[min(i+1,len(p)-1)]-p[max(i-1,0)])
            across=unit(V(tan)-forward*(V(tan)@forward))
            out=unit(np.cross(forward,across))
            rows.append([v+across*w*.5+out*thick*.5,v-across*w*.5+out*thick*.5,
                         v-across*w*.5-out*thick*.5,v+across*w*.5-out*thick*.5])
        for i in range(len(rows)-1):
            for j in range(4):
                self.quad(detail,bone,[rows[i][j],rows[i+1][j],rows[i+1][(j+1)%4],rows[i][(j+1)%4]],
                          [(0.,0.)]*4,V(color)*(1. if j in (0,2) else .63))
    def nail(self,bone,at,direction,length,radius,protrude):
        o=V(at);axis=unit(direction);u=unit(np.cross(axis,[.17,.93,.02]));v=unit(np.cross(axis,u))
        # A broad hand-clenched head, then a short square shank and blunted
        # point. Neither scale nor placement suggests a damage volume.
        dt=[(-.003,radius*.70),(.0003,radius),(.0027,radius*.87)]
        if protrude:dt +=[(.0030,radius*.51),(length-.004,radius*.34),(length,radius*.095)]
        rows=[]
        for d,r in dt:
            rows.append([o+axis*d+u*r*math.cos(a+.12)+v*r*.80*math.sin(a+.12) for a in np.arange(6)*math.tau/6])
        for i in range(len(rows)-1):
            for j in range(6):
                self.quad(detail,bone,[rows[i][j],rows[i][(j+1)%6],rows[i+1][(j+1)%6],rows[i+1][j]],
                          [(0,0)]*4,[.16,.113,.079] if j in (0,5) else [.084,.082,.070])
        for j in range(1,5):self.tri(detail,bone,[rows[-1][0],rows[-1][j],rows[-1][j+1]],[(0,0)]*3,[[.28,.254,.198]]*3)


def texture(folder):
    y,x=np.mgrid[:HEIGHT,:WIDTH]
    rain=rng.normal(0.,1.,(HEIGHT,WIDTH))
    rgb=np.zeros((HEIGHT,WIDTH,3),float)
    for band,base in enumerate(([131,108,78],[108,98,79],[143,118,82])):
        h=HEIGHT//CELLS
        yy=y[band*h:(band+1)*h]-band*h
        xx=x[:h]
        phase=(yy + 1.3*np.sin(xx*.015+yy*.043+band)+.65*np.sin(xx*.037+yy*.050))
        knot=np.exp(-((xx-(140+62*band))/37.)**2-((yy-42)/15.)**2)
        phase+=5.3*knot*np.sin((yy-42)*.11)
        growth=(.51+.49*np.cos(phase*1.8))**7
        weather=6*np.sin(phase*.24+band)+4.*np.cos(xx*.033+yy*.093)
        streak=3*np.sin(phase*.52-xx*.004)-15.5*growth + rain[:h]*(2.3+3.*growth)
        layer=V(base)[None,None,:]+(weather+streak)[:,:,None]
        # Absorbed iron and rain darken the fibres by the two binding points.
        for spot in ((102,37),(414,59)):
            stain=.22*np.exp(-((xx-spot[0])/14.)**2-((yy-spot[1])/10.)**2)
            layer*=1.-stain[:,:,None]
        rgb[band*h:(band+1)*h]=layer
    # Faded, interrupted freight tallies from two unrelated boards. No
    # lettering, house crest or invented ownership is assigned to them.
    mask=Image.new("L",(WIDTH,HEIGHT));draw=ImageDraw.Draw(mask)
    for x0,y0,w in ((120,20,8),(142,24,7),(165,19,8),(306,132,7),(335,134,7),(73,217,8),(99,218,8)):
        draw.polygon([(x0,y0),(x0+w,y0+1),(x0+w-9,y0+29),(x0-11,y0+27)],fill=215)
    draw.line([(103,43),(124,39),(147,38),(181,31)],fill=178,width=4)
    draw.line([(303,159),(343,151)],fill=180,width=4)
    ledger=np.asarray(mask,float)/255.
    scratches=np.sin(y*1.71+.65*np.sin(x*.022+y*.08))> .62
    surviving=ledger*np.clip(.49+.38*np.sin(x*.011+y*.19)+.19*rain, .14,.93)
    surviving[scratches]*=.18
    rgb=rgb*(1.-surviving[:,:,None])+V([49,48,40])*surviving[:,:,None]
    Image.fromarray(np.clip(rgb,0,255).astype(np.uint8)).save(folder/"freight.png")


def board_mesh(piece,bone,band,at,along,across,length,height,thick,
               edge0,edge1,face=False):
    p=V(at);l=unit(along);u=unit(V(across)-l*(V(across)@l));f=unit(np.cross(l,u))
    if f[2]<0:f=-f
    ts=sorted(set([k[0] for k in edge0+edge1]))
    def geo(t,v,d):
        # Cupping across grain and a lifted splintered tip, shallow enough
        # that the wood moves as a rigid plank on the existing chest joint.
        cup=.0027*(v-.37)**2+.0023*t*v+.002*math.sin(math.pi*t)
        return p+l*((t-.5)*length)+u*((v-.5)*height)+f*(d+cup)
    def edge(rows,t):return np.interp(t,*np.array(rows).T)
    def frac(t,s):return (1-s)*edge(edge0,t)+s*edge(edge1,t)
    def uv(t,v):return (.015+.97*t,(band+.075+.85*v)/CELLS)
    layers=[0,.35,.70,1.]
    for ta,tb in zip(ts,ts[1:]):
        for va,vb in zip(layers,layers[1:]):
            coords=[(ta,frac(ta,va)),(tb,frac(tb,va)),(tb,frac(tb,vb)),(ta,frac(ta,vb))]
            piece.quad(wood,bone,[geo(t,s,0) for t,s in coords],[uv(t,s) for t,s in coords],[1,1,1])
            back=coords[::-1]
            piece.quad(wood,bone,[geo(t,s,-thick) for t,s in back],[uv(t,s) for t,s in back],[.56,.55,.53])
        for e,down in ((edge0,False),(edge1,True)):
            edgepts=[(ta,edge(e,ta)),(tb,edge(e,tb))]
            if down:edgepts.reverse()
            pts=[geo(*edgepts[0],-thick),geo(*edgepts[1],-thick),geo(*edgepts[1],0),geo(*edgepts[0],0)]
            piece.quad(wood,bone,pts,[uv(*edgepts[0]),uv(*edgepts[1]),uv(edgepts[1][0],edgepts[1][1]+.08),uv(edgepts[0][0],edgepts[0][1]+.08)],[.82,.81,.74])
    for t in (0.,1.):
        a,b=edge(edge0,t),edge(edge1,t)
        pts=[geo(t,a,-thick),geo(t,a,0),geo(t,b,0),geo(t,b,-thick)]
        if t==0:pts.reverse()
        piece.quad(wood,bone,pts,[uv(.015,a),uv(.035,a),uv(.035,b),uv(.015,b)],[.85,.79,.68])
    return geo


def skin_radius(p,tri,y,angle,center):
    direction=V([math.sin(angle),math.cos(angle)])
    slice_tri=p[tri];near=slice_tri[(slice_tri[:,:,1].min(1)<=y)&(slice_tri[:,:,1].max(1)>=y)]
    hits=[]
    for row in near:
        cut=[]
        for a,b in zip(row,np.roll(row,-1,axis=0)):
            if (a[1]<=y)!=(b[1]<=y):
                h=a+(b-a)*(y-a[1])/(b[1]-a[1]);cut.append(h[[0,2]]-center)
        if len(cut)!=2:continue
        start,end=cut;d=end-start
        det=d[0]*direction[1]-d[1]*direction[0]
        if abs(det)<1.e-8:continue
        t=(start[1]*direction[0]-start[0]*direction[1])/det
        if 0<=t<=1:hits.append((start+t*d)@direction)
    if not hits or max(hits)<=0:raise ValueError("No head edge at the brow strap")
    return max(hits)


def build():
    _,doc,b=gl._read(GAME/"assets_external/design_pack_v1/creatures/M19_Wychwood_Raider.glb")
    anatomy=next(pr for m in doc["meshes"] for pr in m["primitives"] if doc["materials"][pr["material"]]["name"]=="M19_OliveGreyHide")
    p=np.array(gl._accessor(doc,b,anatomy["attributes"]["POSITION"]))
    tri=np.array(gl._accessor(doc,b,anatomy["indices"])).reshape(-1,3)
    piece=Piece()
    # A broad split pale slat over the mantle, then a separate shorter, darker
    # piece. Ends stand proud of the torso where a shelf of nails catches sun.
    upper=board_mesh(piece,"spine_03",0,[.003,1.457,.207],[1.,-.17,-.07],[.16,.985,-.04],.462,.105,.021,
        [(0.,.12),(.033,.085),(.088,.085),(.108,.015),(.48,.035),(.70,.026),(.93,0.),(1.,.09)],
        [(0.,.83),(.042,.89),(.064,.85),(.088,1.),(.33,.982),(.46,.965),(.84,.98),(.94,.95),(1.,.79)])
    lower=board_mesh(piece,"spine_03",1,[-.011,1.314,.196],[1.,.052,-.09],[-.052,.99,.02],.399,.092,.020,
        [(0.,.08),(.036,.11),(.087,.03),(.54,.018),(.92,0.),(1.,.15)],
        [(0.,.89),(.029,.85),(.055,.99),(.49,.96),(.78,.99),(.90,.94),(.944,.82),(.978,.917),(1.,.74)])
    # This plank runs along the left cheek. Model the missing bite as a genuine
    # notch in its inner edge, below the native eye line at the muzzle. Its
    # torn top and outer corner break the head's silhouette from across the rut.
    faceboard=board_mesh(piece,"Head",2,[.070,1.771,.124],[.26,.958,-.11],[-.955,.26,.18],.226,.122,.012,
        [(0.,.38),(.039,.23),(.113,.17),(.194,.035),(.53,.02),(.82,.013),(.92,.08),(1.,.21)],
        [(0.,.49),(.05,.58),(.14,.66),(.19,.55),(.23,.69),(.28,.72),(.32,.52),(.40,.46),(.44,.68),(.60,.82),(.69,.83),(.77,.98),(.89,.94),(.94,.83),(1.,.87)],True)
    piece.marks.update(face=faceboard(.52,.58,.001).tolist(),freight=upper(.32,.60,.001).tolist())
    brown=[.124,.080,.051];worn=[.223,.152,.086]
    # Period freight lash: short worn runs grip both front edges, return behind
    # the wood, and meet the mantle around each real shoulder.
    for x in (-.143,.142):
        sign=1 if x>0 else -1
        ta=.5+(x-.003)/.462;tb=.5+(x+.011)/.399
        high=upper(ta,1.,.0027);low=lower(tb,.01,.0026)
        path=[high+V([0,.010,-.018]),high, upper(ta-.006,.66,.0035),upper(ta-.012,.18,.0036),
              upper(ta-.013,.01,.005),lower(tb+.008,.98,.004),lower(tb+.014,.52,.0035),low,low+V([0,-.007,-.014])]
        piece.strip("spine_03",path,.023,.0045,[1.,.10*sign,0],brown)
        piece.strip("spine_03",[high+V([0,.006,-.014]),[x+sign*.014,1.542,.150],[x+sign*.008,1.570,.061],
                    [x-sign*.003,1.577,-.046],[x-sign*.010,1.54,-.142],[x-sign*.006,1.463,-.185]],.025,.004,[1.,.05,0],worn)
    center=np.array([0.,.015])
    strap=[]
    for a in np.linspace(.70,math.tau+.58,72):
        y=1.772+.013*math.cos(a)+.007*math.sin(a)
        rad=skin_radius(p,tri,y,a,center)+.0025
        strap.append([center[0]+rad*math.sin(a),y,center[1]+rad*math.cos(a)])
    buckle=faceboard(.57,.09,-.009)
    return_end=faceboard(.64,.69,-.010)
    strap=[buckle,(buckle+V(strap[0]))*.5+V([.002,.001,.003])]+strap+[(return_end+V(strap[-1]))*.5,return_end]
    piece.strip("Head",strap,.014,.003,[.02,1.,.03],brown)
    # Two stitches cinch the broken wood to the brow strap near the temple.
    for t in (.57,.64):
        a=faceboard(t,.09,.002);b=faceboard(t+.017,.69,.002)
        piece.strip("Head",[a,b],.006,.002,[.28,.95,0],worn)
    for geo,bone,t,v,direction,reach,rad in [
        (upper,"spine_03",.08,.82,[-.54,.28,.76],.021,.0058),
        (upper,"spine_03",.93,.29,[.71,-.15,.67],.025,.0060),
        (lower,"spine_03",.044,.48,[-.62,-.12,.76],.016,.0046),
        (faceboard,"Head",.88,.19,[.62,.48,.69],.014,.0035),
        (upper,"spine_03",.205,.55,[.06,.10,1],.001,.0058),
        (lower,"spine_03",.835,.53,[-.09,.06,1],.001,.0059)]:
        piece.nail(bone,geo(t,v,.0005),direction,reach,rad,reach>.002)
    return piece


def main():
    art=build()
    with tempfile.TemporaryDirectory(prefix="cart-raider-freight-") as temp:
        folder=Path(temp)
        texture(folder)
        (folder/"cut.json").write_text(json.dumps({"parts":art.parts,"marks":art.marks},separators=(",",":")))
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_boards.gd"),"--",str(folder)],check=True)


if __name__=="__main__":main()
