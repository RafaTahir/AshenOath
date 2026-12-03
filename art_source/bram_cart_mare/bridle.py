"""A plain open work bridle and the pair of lines Bram holds on the road."""
import math
import numpy as np


def make_tack(horse, parts, mesh_type, unit):
    geometry=mesh_type()
    shells=[p for key,p,n,w in parts if key in ("Main","Main_Dark","Main_Light","Muzzle")]
    faces=np.concatenate(shells,axis=0)
    faces=faces[np.all(faces[:,:,1]>1.30,axis=1)&np.all(faces[:,:,2]>.90,axis=1)]
    a0=faces[:,0]; e1=faces[:,1]-a0; e2=faces[:,2]-a0
    head=np.zeros(len(horse.names));head[horse.names.index("Head")]=1
    fixed=np.zeros_like(head);fixed[horse.names.index("Body")]=1
    leather=np.array([.248,.175,.120]); edge=np.array([.38,.287,.195])
    metal=np.array([.355,.337,.274])

    def touch(center,normal):
        center=np.asarray(center);normal=unit(normal)
        h=np.cross(normal,e2); det=(e1*h).sum(axis=1)
        inv=np.divide(1,det,out=np.zeros_like(det),where=abs(det)>1e-8)
        s=center-a0; u=inv*(s*h).sum(axis=1);q=np.cross(s,e1)
        v=inv*(q@normal);t=inv*(q*e2).sum(axis=1)
        hits=t[(u>=-.0001)&(v>=-.0001)&(u+v<=1.0001)&(t>.001)&(t<.38)]
        if len(hits):
            return center+normal*(hits.min()+.0042)
        # On the narrowing lip or at the transition into the mane, take the
        # closest real skin point on this side and stand the leather off it.
        goal=center+normal*.13
        flat=faces.reshape(-1,3)
        return flat[((flat-goal)**2).sum(axis=1).argmin()]+normal*.0042

    def strap(path,normals,width,bindings=None,colour=leather):
        path=np.array(path); old=None; last_cross=None
        for i,(point,n) in enumerate(zip(path,normals)):
            tangent=unit(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
            n=unit(n-tangent*(n@tangent)); cross=unit(np.cross(tangent,n))
            if last_cross is not None and last_cross@cross<0:cross=-cross
            w=head if bindings is None else bindings[i];row=[]
            for t in (-1.,-.81,0.,.81,1.):
                rise=.0012*(1-t*t)
                c=(edge*.48+colour*.52) if abs(t)>.94 else colour*(.97+.06*t*t)
                row.append(geometry.point(point+cross*t*width*.5+n*rise,w,[i*.1,t*.5+.5],c))
            if old:
                for k in range(4):
                    geometry.face(old[k],old[k+1],row[k],n);geometry.face(row[k],old[k+1],row[k+1],n)
            old=row;last_cross=cross

    def arc(center,vertical,start,end,width,count):
        ns=[unit([math.cos(a),vertical[0]*math.sin(a),vertical[1]*math.sin(a)]) for a in np.linspace(start,end,count)]
        ps=[touch(center,n) for n in ns]
        strap(ps,ns,width);return ps

    # Crown goes BEHIND the ears. Browband rides above the eyes. The noseband
    # lies on the firm nasal bridge above the soft, visibly grey muzzle.
    arc([0,1.757,1.139],[.990,-.14],0,math.pi,.025,35)
    arc([0,1.785,1.192],[.33,.944],-.035,math.pi+.035,.022,37)
    arc([0,1.588,1.369],[.559,.829],0,2.*math.pi,.020,52)

    def soft_path(anchors,steps):
        ps=np.array(anchors,float);result=[]
        for i in range(len(ps)-1):
            a,b,c,d=ps[max(i-1,0)],ps[i],ps[i+1],ps[min(i+2,len(ps)-1)]
            for t in np.arange(steps)/steps:
                result.append(.5*(2*b+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
        return np.array([*result,ps[-1]])

    def tube(path,radius,tint):
        path=np.array(path); last=None
        for i,pt in enumerate(path):
            tangent=unit(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
            radial=unit(np.cross(tangent,[1,0,0]))
            if np.linalg.norm(radial)<.1:radial=unit(np.cross(tangent,[0,1,0]))
            other=unit(np.cross(tangent,radial)); row=[]
            for j in range(7):
                aa=j*2*math.pi/6; n=radial*math.cos(aa)+other*math.sin(aa)
                row.append(geometry.point(pt+radius*n,head,[0,0],tint*(.94+.06*math.cos(aa))))
            if last:
                for j in range(6):
                    normal=np.asarray(geometry.p[row[j]])-pt
                    geometry.face(last[j],last[j+1],row[j],normal);geometry.face(row[j],last[j+1],row[j+1],normal)
            last=row

    for side in (1.,-1.):
        n=np.array([side,0,0])
        yz=soft_path([[0,1.759,1.139],[0,1.787,1.186],[0,1.723,1.223],
                      [0,1.658,1.285],[0,1.593,1.360],[0,1.531,1.414],[0,1.493,1.448]],6)
        cheek=[touch(p,n) for p in yz]
        strap(cheek,[n]*len(cheek),.0195)
        # Small iron cheek ring. The line buckles back on itself, allowing room
        # for the jaw. The two outboard lines reach back on separate sides.
        ring=cheek[-1]+[side*.004,-.010,.006]
        circ=[ring+[0,.020*math.cos(a),.020*math.sin(a)] for a in np.linspace(0,2*math.pi,29)]
        tube(circ,.0027,metal)
        # A simple adjustment buckle and a single keeper below the cheekbone.
        slot=cheek[len(cheek)//2-1]+n*.0035
        h=np.array([0,-.72,.695]);ac=np.array([0,.695,.72])
        outline=[slot+h*v+ac*u for u,v in ((-.012,-.009),(.012,-.009),(.012,.009),(-.012,.009),(-.012,-.009))]
        tube(outline,.0017,metal);tube([slot-ac*.012,slot+ac*.012],.0015,metal)
        line=soft_path([ring+[0,-.005,-.017],ring+[side*.018,-.005,-.045],
                        [side*.21,1.389,1.12],[side*.331,1.331,.72],[side*.391,1.270,.25],
                        [side*.389,1.255,-.49],[side*.326,1.322,-1.22],[side*.258,1.402,-1.86]],7)
        bindings=[]
        for pt in line:
            t=np.clip((1.30-pt[2])/2.4,0,1);t=t*t*(3-2*t)
            bindings.append((1-t)*head+t*fixed)
        strap(line,[unit([side,.19,.06])]*len(line),.016,bindings,leather*.9)
        end=line[1:6]+n*.003
        strap(end,[n]*len(end),.012,bindings[1:6],edge*.78)
    return geometry.encode()
