"""Fit Tor's real C04 finger pads in native bind units, then cook his wire.

The two turns in the prop come directly from the recovered crow mesh.
"""
import json, math, subprocess, sys, tempfile
from pathlib import Path
import numpy as np

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl


def unit(a):
    return a/max(float(np.linalg.norm(a)),1e-10)


def turn(v):
    theta=np.linalg.norm(v)
    if theta<1e-10:return np.eye(3)
    x,y,z=v/theta
    k=np.array([[0,-z,y],[z,0,-x],[-y,x,0]])
    return np.eye(3)+math.sin(theta)*k+(1-math.cos(theta))*k@k


class Smith:
    def __init__(self):
        _,g,b=gl._read(GAME/"assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb")
        skin=g['skins'][0];self.names=[g['nodes'][i]['name'] for i in skin['joints']]
        acc=g['accessors'][skin['inverseBindMatrices']];view=g['bufferViews'][acc['bufferView']]
        bind=np.frombuffer(b,'<f4',count=acc['count']*16,offset=view.get('byteOffset',0)+acc.get('byteOffset',0))
        self.rest=np.linalg.inv(bind.reshape(-1,4,4).transpose(0,2,1))
        part=next(pr for m in g['meshes'] for pr in m['primitives'] if g['materials'][pr['material']]['name']=='Blacksmith_Tor_MI_Regular_Male')
        attr=lambda k:np.array(gl._accessor(g,b,part['attributes'][k]))
        self.p,self.n,self.j,self.w=attr('POSITION'),attr('NORMAL'),attr('JOINTS_0').astype(int),attr('WEIGHTS_0')

    def finger(self,side,digit):
        sign=1 if side=='l' else -1
        chain=[self.names.index(f"{digit}_0{i}_{side}") for i in (1,2,3)]
        leaf=self.names.index(f"{digit}_04_leaf_{side}")
        pivots=self.rest[chain,:3,3]
        direction=unit(self.rest[leaf,:3,3]-pivots[2])
        covered=np.sum(np.where(np.isin(self.j,[chain[2],leaf]),self.w,0),axis=1)>.999
        region=np.where(covered)[0];along=(self.p[region]-pivots[2])@direction
        region=region[along>=np.quantile(along,.45)]
        pulp=unit(np.array([sign*.20,-1.,.12]) if digit=='index' else np.array([sign*.70,.10,-.68]))
        chosen=region[np.argmax(self.n[region]@pulp+.16*((self.p[region]-pivots[2])@direction)/.025)]
        pad,n=self.p[chosen],self.n[chosen]
        axis=unit(np.array([sign*.66,.54,-.50]))
        wanted=np.array([sign*.801,1.393,-.015]) + (.000275 if digit=='index' else -.000275)*axis
        face=-axis if digit=='index' else axis
        seed=np.zeros((3,3))
        if digit=='index': seed[:,2]=np.array([-.37,-.71,-.42])*sign
        else:seed[:,2]=np.array([.03,.05,.04])*sign

        def forward(pose):
            R=np.eye(3);P=pivots[0].copy()
            for k in range(3):
                if k:P+=R@(pivots[k]-pivots[k-1])
                R=R@turn(pose[k])
            return P+R@(pad-pivots[2]),R@n
        def residual(x):
            position,normal=forward(x.reshape(3,3))
            return np.r_[position-wanted,.008*(normal-face),.00045*(x-seed.ravel())]
        coeff=seed.ravel().copy()
        for iteration in range(140):
            current=residual(coeff)
            jac=np.column_stack([(residual(coeff+np.eye(9)[i]*.0001)-current)/.0001 for i in range(9)])
            step=np.linalg.solve(jac.T@jac+np.eye(9)*2e-7,-jac.T@current)
            s=np.linalg.norm(step);step*=min(1,.17/max(s,.00001));coeff+=step
            if s<1e-7:break
        point,normal=forward(coeff.reshape(3,3))
        if np.linalg.norm(point-wanted)>.001:raise ValueError(f"{side} {digit} could not seat the wire: {point}")
        # Rotations in bone bind axes, relative to this finger's own rest.
        rotations=[]
        for bone,rv in zip(chain,coeff.reshape(3,3)):
            r=self.rest[bone,:3,:3];r=r/np.linalg.norm(r,axis=0)
            rotations.append([self.names[bone],*(r.T@rv).round(9).tolist()])
        binds=[[self.names[j],round(float(w),8)] for j,w in zip(self.j[chosen],self.w[chosen]) if w>0.]
        return dict(point=pad.round(8).tolist(),normal=n.round(8).tolist(),fit=point.round(8).tolist(),
                    outward=normal.round(8).tolist(),binds=binds,turn=rotations)


if __name__=='__main__':
    smith=Smith()
    with tempfile.TemporaryDirectory(prefix='tor-wire-fit-') as tmp:
        path=Path(tmp)/'contact.json'
        path.write_text(json.dumps({s:{d:smith.finger(s,d) for d in ['thumb','index']} for s in ['l','r']}))
        subprocess.run(['godot','--headless','--path',str(GAME),'--script',str(HERE/'bake_wire.gd'),'--',str(path)],check=True)
