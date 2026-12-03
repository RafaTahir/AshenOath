"""The unnamed child at Greyfen shrine before Kael meets the keeper.

The neutral village anatomy supplies continuous lids, lips and fingers. Her
proportions, cut clothes, two short plaits, wrist linen and apple are built
here. All three poses use the same feet, topology, near wrist and wedge.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT/'outputs/AshenOathTheRoadBetweenCrowns'
sys.dont_write_bytecode = True
sys.path.insert(0,str(ROOT/'art_source/narrative_props/prologue'))
from author_sella_gate import Figure, Pose, Source, SOURCE, SCALE, SIDE, UP, FRONT, DIGITS, transfer, turn, unit

V = np.asarray
TAU = math.tau
RING = np.linspace(0,TAU,65)
OUT = GAME/'assets/narrative_props/greyfen/shrine_wrist_girl.res'


def ease(a,b,x):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3-2*t)


def growth(raw,scowl=0.,soft=0.):
    p=np.atleast_2d(raw).astype(float)
    x,y,z=p.T
    h=np.interp(y,[-.02,0,.40,.73,.932,1.055,1.29,1.418,1.485,1.55,1.594,1.656,1.704,1.767,1.82],
                 [-.012,0,.235,.449,.592,.669,.816,.906,.956,1.002,1.033,1.085,1.132,1.192,1.223])
    crown=ease(1.49,1.556,y)*ease(.165,.122,abs(x))
    cheek=np.exp(-((y-1.620)/.031)**2); jaw=np.exp(-((y-1.583)/.022)**2)
    brow=np.exp(-((y-1.673)/.021)**2)
    front=ease(.019,.073,z)
    # Short lower face, broad cheeks, small snub nose and a softly square chin.
    xx=x*((.628+.014*ease(.48,.69,abs(x)))*(1-crown)
          +(.884+.10*cheek-.10*jaw+.065*ease(1.66,1.73,y))*crown)
    bridge=np.exp(-(x/.019)**2-((y-1.632)/.034)**2)
    tip=np.exp(-(x/.019)**2-((y-1.613)/.015)**2)
    depth=(z+.024)*(.65*(1-crown)+(.854+.087*ease(1.65,1.73,y))*crown)-.013
    depth+=front*crown*(.0036*cheek-.009*bridge+.0035*tip-.0016*jaw)
    h+=front*crown*(.0018*tip+.0011*cheek)
    # Bring inner brows together, lower the lids and set the lower lip forward.
    inner=np.exp(-((abs(x)-.019)/.019)**2)
    corner=np.exp(-((abs(x)-.026)/.014)**2-((y-1.593)/.013)**2)
    lip=np.exp(-(x/.027)**4-((y-1.588)/.010)**2)
    xx-=crown*front*scowl*np.sign(x)*.0024*brow*inner
    h+=crown*front*(scowl*(-.0054*brow*inner+.0011*brow*(1-inner)-.0027*corner)
                     +soft*(.0015*corner+.0009*brow))
    depth+=crown*front*(scowl*(.0034*lip+.0017*brow)-soft*.0010*lip)
    q=np.column_stack((xx,h,depth))/SCALE
    return q if np.ndim(raw)>1 else q[0]


class ChildBind:
    def __init__(self,donor):
        self.parent=donor.parent
        self.pivots={bone:growth(p) for bone,p in donor.pivots.items()}


class ShrinePose(Pose):
    def __init__(self,src,pattern,pose_name):
        self.base=ChildBind(src);self.p=self.base.pivots
        self.scowl=float(pose_name=='Offended'); self.take=float(pose_name=='CollectApple')
        self.at={'pelvis':V([.006,.592,.002])}; self.r={'pelvis':turn(UP,.035)@turn(FRONT,-.018)}
        sc,tk=self.scowl,self.take
        for bone,yaw,pitch,roll in [('spine_01',.041-.03*tk,.007,.016),
           ('spine_02',.065-.07*tk,.020-.026*sc,.015),
           ('spine_03',.085-.13*tk,.030-.047*sc,-.012),
           ('neck_01',.13+.065*sc-.22*tk,.135-.23*sc+.13*tk,-.034+.034*sc),
           ('Head',.23+.075*sc-.435*tk,.265-.335*sc+.135*tk,-.033+.102*sc+.052*tk)]:
            self.orient(bone,turn(UP,yaw)@turn(SIDE,pitch)@turn(FRONT,roll))
        feet=pattern.parts['Female_Peasant_Feet']
        for side,sign in [('l',1),('r',-1)]:
            target=V([sign*.074,.048,-.027 if sign>0 else .037])
            for k in range(3):
                for group in ('thigh','calf','foot'):
                    self.r.pop(group+'_'+side,None);self.at.pop(group+'_'+side,None)
                self.limb('thigh','calf','foot',side,target,[sign*.06,0.,1.])
                self.orient('foot_'+side,turn(UP,sign*.115))
                sole=self.skin(feet,growth(feet['POSITION']))[feet['POSITION'][:,0]*sign>0]
                if k!=2:target[1]+=.00025-sole[:,1].min()
        # The left remains offered. On accepting the apple it comes a little
        # closer to the skirt, well away from the other hand and the cut face.
        l=V([.149,.726,.174])+sc*V([.003,.003,-.001])+tk*V([.014,-.021,-.035])
        self.limb('upperarm','lowerarm','hand','l',l,[.67,-.84,-.28])
        self.orient('hand_l',transfer(SIDE,UP,[.30+.04*sc,-.035,.954],[-.15,.972,.061]))
        for digit,base in zip(('thumb','index','middle','ring','pinky'),(.12,.15,.20,.25,.30)):
            for i,f in enumerate((.63,.91,.71),1):
                bone=f'{digit}_0{i}_l'
                self.orient(bone,self.rotation(self.base.parent[bone])@turn(FRONT,-(base+.12*sc)*f))
        # The right lies open at the keeper's approach and brings the same
        # segment of apple inward. The flat cut side rests across the palm pads.
        skin=src.parts['Superhero_Female']
        self.pads={}
        for digit in DIGITS:
            bone=digit+'_03_r';axis=unit(self.p[digit+'_04_leaf_r']-self.p[bone])
            w=((skin['JOINTS_0']==skin['skin'].index(bone))*skin['WEIGHTS_0']).sum(1)
            pp=growth(skin['POSITION'][w>.64]); d=(pp-self.p[bone])@axis
            self.pads[digit]=pp[d>=np.quantile(d,.77)].mean(0)
        palm=transfer(-SIDE,UP,[.42,.02+.10*tk,.907],[-.11,-.97,.07+.12*tk])
        palm_pad=self.p['middle_01_r']*.58+self.p['index_01_r']*.42
        palm_pad=(palm_pad-self.p['hand_r'])*.72+self.p['hand_r']-V([0,.008,0])/SCALE
        self.palm=V([-.063,.716,.237])+V([-.015,.067,-.091])*tk
        target=self.palm-SCALE*palm@(palm_pad-self.p['hand_r'])
        self.limb('upperarm','lowerarm','hand','r',target,[-.74,-.60,-.30])
        self.orient('hand_r',palm)
        self.palm=self.place('hand_r',palm_pad)
        self.apple_axes=turn(UP,-.34+.13*tk)@turn(FRONT,.095+.12*tk)@turn(SIDE,-.04-.12*tk)
        self.apple=self.palm+self.apple_axes@V([.001,.012,.012])
        for digit,bends in zip(DIGITS,((.22,.30,.23),(.26,.47,.30),(.34,.49,.36),(.39,.52,.39),(.17,.28,.22))):
            for i,angle in enumerate(bends,1):
                bone=f'{digit}_0{i}_r'
                self.orient(bone,self.rotation(self.base.parent[bone])@turn(FRONT,angle))
        # Retain the same underside support through both poses. Thumb and
        # forefinger meet opposite sides. Ring and little fingers stay loose.
        for digit,local in [('thumb',[.016,-.005,-.0008]),('index',[-.015,-.006,.011]),
                            ('middle',[-.002,-.011,.012])]:
            self.reach(digit,self.apple+self.apple_axes@V(local))
        self.marks={'Body':self.origin('spine_02'),'Ground':V([0.,0.,0.])}
        for side,sign in [('l',1),('r',-1)]:
            pp=self.skin(feet,growth(feet['POSITION']))[feet['POSITION'][:,0]*sign>0]
            self.marks['LeftFoot' if sign>0 else 'RightFoot']=pp[pp[:,1]<pp[:,1].min()+.002].mean(0)
        self.marks.update(ReceivingPalm=self.palm,Apple=self.apple,AppleAtPalm=self.apple,
                          AppleContact=self.apple+self.apple_axes@V([.019,.006,.004]),
                          ContactAtPalm=self.apple+self.apple_axes@V([.019,.006,.004]))

    def fabric(self,bone,raw):
        return self.place(bone,growth(raw))


def skin_and_features(fig,pose,src):
    skin=src.parts['Superhero_Female'];p=skin['POSITION'];tri=skin['tri']
    final=pose.skin(skin,growth(p,pose.scowl,pose.take))
    keep=((abs(p[:,0])<.125)&(p[:,1]>1.466))|((abs(p[:,0])>.466)&(p[:,1]>1.30))
    fig.add('Skin',final,tri[np.all(keep[tri],axis=1)],skin['TEXCOORD_0'])
    for piece,material in [('Eyes','HazelEyes'),('Eyebrows','Brows')]:
        part=src.parts[piece];cp=growth(part['POSITION'],pose.scowl,pose.take)
        if piece=='Eyes':
            # Move the actual irises with the glance instead of moving the head alone.
            for sign in (-1,1):
                mask=part['POSITION'][:,0]*sign>0
                center=cp[mask].mean(0)
                cp[mask]=(cp[mask]-center)@(turn(UP,.130+.06*pose.scowl-.23*pose.take)@turn(SIDE,.11-.21*pose.scowl+.12*pose.take)).T+center
        posed=pose.skin(part,cp)
        fig.add(material,posed,part['tri'],part['TEXCOORD_0'])
        if piece=='Eyes':
            eye=np.mean(posed,axis=0);pose.marks['Eyes']=eye
            pose.marks['Face']=eye+pose.rotation('Head')@V([0,-.025,.012])
    return final


class SkinRay:
    def __init__(self,skin,mode):
        self.raw=skin['POSITION']
        tris=skin['tri']
        p=self.raw[tris]
        if mode=='wrist':
            keep=np.all((p[:,:,0]>.49)&(p[:,:,0]<.72)&(p[:,:,1]>1.31),axis=1)
        else:keep=np.all((abs(p[:,:,0])<.14)&(p[:,:,1]>1.485),axis=1)
        self.tri=tris[keep];a,b,c=self.raw[self.tri].transpose(1,0,2)
        self.a=a;self.ab=b-a;self.ac=c-a;self.cache={}
    def sample(self,origin,ray,final):
        key=tuple(np.round(np.r_[origin,ray],6))
        if key not in self.cache:
            h=np.cross(ray,self.ac);det=np.sum(h*self.ab,axis=1)
            inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1.e-10)
            off=origin-self.a;q=np.cross(off,self.ab)
            b=np.sum(off*h,axis=1)*inv;c=(q@ray)*inv;t=np.sum(self.ac*q,axis=1)*inv
            ok=(t>0)&(b>=-.00001)&(c>=-.00001)&(b+c<=1.00001)
            if not ok.any():raise ValueError(f'Anatomy ray {key} missed {len(self.tri)} source triangles')
            i=np.argmin(np.where(ok,t,np.inf))
            self.cache[key]=(self.tri[i],V([1-b[i]-c[i],b[i],c[i]]))
        ids,bary=self.cache[key];a,b,c=final[ids]
        return bary@final[ids],unit(np.cross(b-a,c-a))


def treatment(fig,pose,ray,final):
    def wrap(a,x,raise_):
        out=V([0,math.cos(a),math.sin(a)])
        center=V([x,1.4181,-.053])
        point,n=ray.sample(center+out*.12,-out,final)
        return point+n*raise_
    # One cut strip circles just above the wrist. Its pressed-down edge,
    # diagonal overlaps and short tucked knot follow the same live skin.
    rows=[]
    for j in range(102):
        coil=j/101.*2.57; a=coil*TAU+.62;row=[]
        for t in (0.,.045,.17,.48,.82,.958,1.):
            xx=.584+.0106*coil+.019*t+.0012*math.sin(a)
            depth=.00085+coil*.00037+.00043*math.sin(t*math.pi)+.00052*max(0,(t-.88)/.12)
            row.append(wrap(a,xx,depth))
        rows.append(row)
    fig.rings('DressLinen',rows,3)
    axis_angle=.62+2.57*TAU
    knot=wrap(axis_angle,.617,.0028)
    along=unit(pose.origin('hand_l')-pose.origin('lowerarm_l'))
    across=unit(wrap(axis_angle+.17,.617,.003)-wrap(axis_angle-.17,.617,.003))
    normal=unit(np.cross(along,across))
    if normal@(knot-pose.origin('hand_l'))<0:normal=-normal
    for sign in (-1,1):
        rows=[]
        for t in np.linspace(0,1,12):
            center=knot+across*sign*.016*t+along*(.002+.004*sign)*t+normal*(.001+.0028*math.sin(math.pi*t))
            rows.append([center+along*u*.0035*(1-.24*t)+normal*(1-u*u)*.0008 for u in (-1.,-.65,0.,.65,1.)])
        fig.rings('LooseLinen',rows if sign==1 else rows[::-1])
    line=[knot+across*u*.005+normal*(.0026+.0012*math.cos(u*1.4)) for u in np.linspace(-1,1,11)]
    fig.cord('DressLinen',line,[.0018+.0013*math.sin(math.pi*i/10) for i in range(11)],.81,9)
    pose.marks['WrappedWrist']=wrap(axis_angle-.42,.602,.0026);pose.marks['LinenKnot']=knot+normal*.0034


def head_hair(fig,pose,ray,final):
    origin=V([0,1.679,-.018])
    def scalp(a,t):
        front=max(0.,math.cos(a)); back=max(0.,-math.cos(a))
        end=1.64-.55*front+.52*back+.09*front*math.sin(a+.35)
        polar=.020+(end-.020)*t
        d=unit(V([math.sin(a)*math.sin(polar),math.cos(polar),math.cos(a)*math.sin(polar)]))
        p,n=ray.sample(origin+d*.29,-d,final)
        fullness=.0045+.002*math.sin(7*a+.3*t)**2+.004*back
        return p+n*fullness
    fig.rings('Hair',[[scalp(a,t) for a in RING] for t in np.linspace(1,0,19)],3)
    rot=pose.rotation('Head')
    for sign in (-1,1):
        # A center part swept to two short asymmetric three-strand braids at
        # the nape. She can turn and drop her chin without hair crossing her face.
        base=scalp(sign*2.1,1.)
        for j in range(3):
            path=[]
            for t in np.linspace(0,1,29):
                phase=TAU*2.30*t+j*TAU/3
                axis=V([sign*(.010*math.sin(math.pi*t)+.007*t),-(.075+.008*sign)*t,-.017*t+.018*t*t])
                axis+=V([math.cos(phase)*.0074*(1-.52*t),.0013*math.sin(phase),math.sin(phase)*.0064*(1-.62*t)])
                path.append(base+rot@axis)
            fig.cord('CopperHair' if j==1 else 'Hair',path,[.0062*(1-.58*t) for t in np.linspace(0,1,len(path))],.77,8)
        end=base+rot@V([sign*.007,-(.075+.008*sign),.001])
        for j in range(2):
            band=[end+rot@V([.0049*math.cos(a),.0025*j,.0046*math.sin(a)]) for a in np.linspace(0,TAU,19)]
            fig.cord('HairTie',band,[.0012]*len(band),.85,5)
        for j in range(3):
            path=[end+rot@V([.002*sign*j-.001*t,-.014*t,.002*j+.0027*math.sin(3*t+j)]) for t in np.linspace(0,1,6)]
            fig.cord('Hair',path,[.0023*(1-.94*t) for t in np.linspace(0,1,6)],.68,5)
    # Combed part and small wavy flyaways break the cap at the front hairline.
    for j in range(42):
        a=(j+.4)*TAU/42; tvals=np.linspace(.15,1,13)
        path=[scalp(a+.31*math.sin(math.pi*t)*math.sin(a+.16),t) for t in tvals]
        extension=max(0.,math.cos(a))*.0085+.002
        path.append(path[-1]+rot@V([.0032*math.sin(a+1.),-extension,.002*math.cos(a)]))
        radii=[.00028+.0029*(max(0,math.sin(t*math.pi))**.8) for t in np.linspace(0,1,len(path))]
        fig.cord('CopperHair' if j%7 in (1,4) else 'Hair',path,radii,.51,6)

def clothing(fig,pose,pattern):
    for key,material in [('Body','Chemise'),('Legs','Hose'),('Feet','Shoes')]:
        src=pattern.parts['Female_Peasant_'+key]
        raw=src['POSITION'].copy()
        if key=='Body':
            raw[:,2]-=.018*ease(1.30,1.40,raw[:,1])*ease(.13,.03,abs(raw[:,0]))*ease(.03,.1,raw[:,2])
        fig.add(material,pose.skin(src,growth(raw)),src['tri'],src['TEXCOORD_0'])
    for side,sgn in [('l',1),('r',-1)]:
        # A bloused sleeve gathered a hand's breadth back, clear of the linen.
        r=[]
        for x,ry,rz in [(.114,.074,.067),(.156,.075,.072),(.195,.066,.068),(.255,.059,.058),
                        (.318,.055,.054),(.367,.055,.052),(.407,.056,.057),(.451,.052,.052),
                        (.480,.052,.047),(.499,.045,.044),(.52,.042,.042)]:
            row=[]
            for a in RING:
                fold=.0038*math.sin(7*a+.9*x)+.002*math.cos(9*a-3*x)
                q=V([sgn*x,1.418+(ry+fold)*math.cos(a),-.054+(rz+fold)*math.sin(a)])
                upper=pose.fabric('upperarm_'+side,q);lower=pose.fabric('lowerarm_'+side,q)
                f=ease(.337,.435,x)
                row.append(upper*(1-f)+lower*f)
            r.append(row)
        fig.rings('Chemise',r if sgn==1 else r[::-1],3)
        rows=[]
        for x,rad in [(.505,.045),(.513,.048),(.519,.047),(.526,.045),(.535,.043),(.542,.039),(.545,.038)]:
            rows.append([pose.fabric('lowerarm_'+side,[sgn*x,1.418+(rad+.0018*math.sin(7*a))*math.cos(a),
                                                        -.054+(rad+.0018*math.sin(7*a))*math.sin(a)]) for a in RING])
        fig.rings('TurnedCuffs',rows if sgn==1 else rows[::-1],3)
    # The neck opening and straps of a child's over-frock clear the chemise.
    levels=[(.99,.159,.116),(1.055,.164,.127),(1.16,.161,.131),(1.268,.159,.137),
            (1.332,.17,.142),(1.365,.166,.133)]
    rows=[]
    for y,rx,rz in levels:
        row=[]
        for a in RING:
            gathering=.0038*math.sin(11*a+3*y)+.0021*math.sin(16*a)
            bone='spine_01' if y<1.18 else 'spine_03'
            row.append(pose.fabric(bone,[(rx+gathering)*math.sin(a),y,-.005+(rz+gathering)*math.cos(a)]))
        rows.append(row)
    fig.rings('MossWool',rows,4)
    for sign in (-1,1):
        rows=[]
        for phase in np.linspace(-1.43,1.42,29):
            y=1.355+.098*math.cos(phase);z=-.008+.129*math.sin(phase)
            rows.append([pose.fabric('spine_03',[sign*(.104+u*.029+.008*math.cos(phase)),y+.003*(1-u*u),z])
                         for u in (-1.,-.80,0.,.8,1.)])
        fig.rings('MossWool',rows if sign>0 else rows[::-1],1)
    def skirt(a,t):
        pleat=(.0074*math.sin(11*a+1.4*t)+.0032*math.cos(15*a-.7*t))*(.7+.3*(1-t))
        end=V([(.162+pleat)*math.sin(a), .372+.006*math.cos(5*a+.62), -.017+(.137+pleat)*math.cos(a)])
        waist=pose.fabric('spine_01',[(.168+.002*math.sin(11*a))*math.sin(a),1.067,
                                      -.006+(.139+.002*math.sin(11*a))*math.cos(a)])
        return end*(1-t)+waist*t+V([math.sin(a)*.016,0,math.cos(a)*.012])*math.sin(math.pi*t)
    fig.rings('MossWool',[[skirt(a,t) for a in RING] for t in np.linspace(0,1,21)],5)
    for h in (.028,.044):
        fig.rings('FrockHem',[[skirt(a,t)+V([.0009*math.sin(a),0,.0009*math.cos(a)]) for a in RING]
                             for t in (h,h+.009)],5)
    def apron(u,t):
        a=u*(.89-.35*t)+.085
        p=skirt(a,.14+.83*t)
        return p+V([math.sin(a)*.003,0,.0025+.0033*(1-t)*math.cos(5*u+t)])
    fig.rings('OchreCheck',[[apron(u,t) for u in np.linspace(-1,1,28)] for t in np.linspace(0,1,17)])
    for u in (-1.,1.):
        path=[apron(u,t)+FRONT*.0005 for t in np.linspace(0,1,18)]
        fig.cord('ApronHem',path,[.00155]*len(path),.54,6)
    fig.rings('Pocket',[[apron(u,t)+V([0,0,.004+.002*math.sin(math.pi*(u-.19)/.42)]) for u in np.linspace(.19,.61,13)]
                        for t in np.linspace(.44,.65,9)])
    fig.rings('ApronHem',[[apron(u,t)+FRONT*.0056 for u in np.linspace(.19,.61,13)]
                          for t in (.638,.654)])
    fig.rings('WaistTie',[[skirt(a,t)+.002*V([math.sin(a),0,math.cos(a)]) for a in RING] for t in (.966,.98,1.)],4)
    for sign in (-1,1):
        base=skirt(math.pi+.17,.99)
        path=[base+V([sign*(.025*math.sin(math.pi*t)+.013*t),-.054*t,-.005-.007*math.sin(math.pi*t)])
              for t in np.linspace(0,1,13)]
        fig.cord('WaistTie',path,[.0036*(1-.42*t) for t in np.linspace(0,1,13)],.47,7)


def apple(fig,pose):
    """Longitudinal segment with two cut planes, mottled outer peel and pith."""
    def pt(u,angle,t):
        # A shallow uneven bite at one end takes flesh from both cut planes
        # while a small arc of red skin still hangs onto the forward edge.
        dome=.68+.32*max(0.,1.-u*u)**.57
        rad=(.004+t*.024)*dome
        end=ease(.68,1.,u)
        hollow=end*(1-t*.83)*(.0032+.0026*math.cos(9*angle+.4)**2)
        return V([u*.0227-hollow,
                  -.0008+math.sin(angle)*rad*.81,
                  -.010+math.cos(angle)*rad])
    def world(p):return pose.apple+pose.apple_axes@p
    us=np.linspace(-1,1,26);theta=np.linspace(-.69,.77,14);ts=np.linspace(0,1,13)
    fig.rings('ApplePeel',[[world(pt(u,a,1)) for a in theta] for u in us])
    for a in (-.69,.77):
        fig.rings('AppleFlesh',[[world(pt(u,a,t)) for t in ts] for u in us])
        fig.rings('AppleBlush',[[world(pt(u,a,t)+V([0,.00009*np.sign(a),0])) for t in (.932,.959,.985,1)]
                                for u in us])
    # The cut-off ends and small concavities are true closed surfaces.
    for u in (-1.,1.):
        fig.rings('AppleBite' if u>0 else 'AppleFlesh',[[world(pt(u,a,t)) for a in theta] for t in ts])
    fig.rings('ApplePith',[[world(pt(u,a,0)) for a in theta] for u in us])
    # The keeper can hold the peel end without obscuring the pale face. The
    # receiving hand supports it from below at a separate landmark.
    pose.marks['AppleContact']=world(pt(.80,.57,.865))
    pose.marks['ContactAtPalm']=pose.marks['AppleContact']


def textures(folder):
    # Preserve the donor's actual eyelids and lips. Low-contrast skin shading
    # and the shorter face keep the child from looking made up.
    with Image.open(SOURCE/'T_Superhero_Female_Dark_BaseColor_1K.png') as im:
        skin=im.convert('RGB').resize((512,512),Image.Resampling.LANCZOS)
        skin=Image.blend(skin,skin.filter(ImageFilter.GaussianBlur(1.2)),.53)
        pixels=np.asarray(skin,dtype=float)
        pixels=pixels*.95+V([16,11,6])
        Image.fromarray(np.uint8(np.clip(pixels,0,255))).save(folder/'skin.png')
    with Image.open(SOURCE/'T_Eye_Brown.png') as im:
        im.convert('RGB').resize((192,192),Image.Resampling.LANCZOS).save(folder/'eyes.png')
    y,x=np.mgrid[:144,:144];rng=np.random.default_rng(341)
    mote=rng.normal(0,2.1,x.shape)
    weave=230+4*np.cos(x*TAU/4.5)+3*np.cos(y*TAU/6)+3*np.sin((x+y)*TAU/15)+mote
    Image.fromarray(np.uint8(np.clip(weave,0,255))).save(folder/'weave.png')
    check=np.ones((144,144,3))*[189,149,109]
    ax=x%36;ay=y%36
    check-=((ax<5)|(ay<4))[...,None]*V([33,26,16])
    check+=((ax==8)|(ay==8))[...,None]*V([16,14,12])
    check+=(weave-230)[...,None]
    Image.fromarray(np.uint8(np.clip(check,0,255))).save(folder/'apron.png')
    bloom=6*np.cos(y*TAU/144)+6*np.sin(x*TAU/144)+rng.normal(0,3.2,x.shape)
    pores=(rng.random(x.shape)>.987)*rng.uniform(13,39,x.shape)
    stripe=4*np.cos((y+2*np.sin(x*TAU/144))*TAU/13)
    peel=np.stack((151+bloom+stripe+pores,45+.40*bloom+pores*1.28,35+.40*bloom+pores*.75),axis=-1)
    Image.fromarray(np.uint8(np.clip(peel,0,255))).save(folder/'peel.png')
    flesh=5.2*np.sin((.37*x+y)*TAU/144)+rng.normal(0,3.1,x.shape)
    Image.fromarray(np.uint8(np.clip(V([237,216,166])+flesh[...,None],0,255))).save(folder/'flesh.png')


def main():
    src=Source(SOURCE/'runtime/Universal_Female_FullBody_1K.gltf')
    clothing_src=Source(SOURCE/'Female_Peasant.gltf')
    hand_ray=SkinRay(src.parts['Superhero_Female'],'wrist')
    hair_ray=SkinRay(src.parts['Superhero_Female'],'head')
    with tempfile.TemporaryDirectory(prefix='greyfen-shrine-girl-') as tmp:
        folder=Path(tmp)
        (folder/'project.godot').write_text('config_version=5\n')
        marks={}
        for key in ('Waiting','Offended','CollectApple'):
            pose=ShrinePose(src,clothing_src,key);fig=Figure()
            final=skin_and_features(fig,pose,src)
            clothing(fig,pose,clothing_src)
            head_hair(fig,pose,hair_ray,final)
            treatment(fig,pose,hand_ray,final)
            apple(fig,pose)
            marks[key]={k:np.round(v,6).tolist() for k,v in pose.marks.items()}
            data=fig.surfaces if key=='Waiting' else {m:{'p':a['p'],'n':a['n']} for m,a in fig.surfaces.items()}
            (folder/(key+'.json')).write_text(json.dumps(data,separators=(',',':')))
        (folder/'marks.json').write_text(json.dumps(marks))
        textures(folder)
        subprocess.run(['godot','--headless','--audio-driver','Dummy','--path',str(folder),
                        '--script',str(HERE/'bake_girl.gd'),'--',str(OUT)],check=True)


if __name__=='__main__':
    main()
