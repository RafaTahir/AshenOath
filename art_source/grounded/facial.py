"""Follow the retained face topology around the jaw and the animated cheeks."""
from loom import *
from bind_body import hill, islands

def growth(hair,p,y0,tone,height=5.,reach=1.,chin=1.0,turn=0.,soft=False):
    # Clip a fitted beard shell *inside* the original face triangles so the
    # border respects the jaw's actual weights even with the mouth open.
    region=islands(p)[0]
    v=p.v*1000.
    x,y,z=v.T
    x=np.abs(x)
    chart=(y-y0)
    a=x/70.
    border=chart-(-15-12*hill(a,.29,.17)+26*a**1.7+37*a**5*reach)
    if soft:
        border+=1.6*np.sin(.46*x+.52*chart)+1.3*np.cos(1.11*v[:,0]-.37*chart)+3*hill(x,51,13)
    signal=np.maximum.reduce((border,12.-z,36.-a*30.-height*1.5-(y-y0+67)*2.4))
    signal=np.maximum(signal,-(y-y0+47)+14*a**2+3.*hill(x,0,9)+1.2*np.sin(x*.64))
    faces=p.tri[np.isin(p.tri,region).all(axis=1),::-1]
    cache={}
    def sample(left,right,s):
        ident=(min(left,right),max(left,right))
        if ident in cache:return cache[ident]
        a=v[left]*(1-s)+v[right]*s
        normal=unit(p.norm[left]*(1-s)+p.norm[right]*s)
        r=1-ramp(((1-s)*signal[left]+s*signal[right]+10)/10)
        u=a[0]/71
        w=.74+.24*cos(.85*a[0]-.26*a[1])+.04*cos(a[2]*1.3)
        thick=r*height*(1.-.42*abs(u))*(1.+.58*hill(u,0,.38)*chin)
        pos=a+normal*(thick*(.88+.19*w)+.36)
        pos[1]-=r*height*chin*ramp((y0-12-a[1])/24)
        pos[0]+=turn*thick
        color=srgb(tone)*(.51+.47*w+.46*(1-r)+.09*sin(a[1]*1.74))
        if soft:
            # Blend the cropped, lighter ends up the cheeks into the beard.
            # Only the tips pick up skin colour, preserving the darker jaw.
            moss=.63*(1.-r)**1.72*(.92+.08*cos(a[0]*.95))
            color=color*(1.-moss)+srgb('b07d5a')*moss
            pos-=normal*(1.-r)*.22
        weights={}
        for vertex,part in ((left,1-s),(right,s)):
            for i,weight in zip(p.bones[vertex],p.weights[vertex]):
                if weight>0:
                    bone=p.bind[i]
                    weights[bone]=weights.get(bone,0)+part*weight
        idx=hair.vertex(pos,color,weights)
        hair.uv[-1]=[(a[0]+.11*a[1]-.41*a[2]*np.sign(a[0]))/19,a[1]/72]
        cache[ident]=idx
        return idx
    for face in faces:
        poly=[]
        for i,left in enumerate(face):
            right=face[(i+1)%3]
            s,t=signal[left],signal[right]
            if s<=0:poly.append(sample(left,left,0))
            if (s<0<t) or (s>0>t):poly.append(sample(left,right,s/(s-t)))
        for j in range(2,len(poly)):hair.t.append([poly[0],poly[j-1],poly[j]])

def arch(hair,p,side,points,color,radius):
    sample=Foreground(p)
    path=[]
    for x,y in points:
        depth=sample(x*side,y)
        if depth<0:continue
        path.append([x*side,y,depth+.85])
    if len(path)<3:return
    name='Face_Brow_'+('L' if side>0 else 'R')
    hair.line(path,[radius*(.18+.94*sin(pi*t)**.74)*(1.-.28*t) for t in np.linspace(0,1,len(path))],color,name,2,7,.49,[0,1,0],.086)
