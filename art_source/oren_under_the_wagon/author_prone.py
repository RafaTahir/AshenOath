"""Oren lies in the yard dust with his right hand still on the actual brush.

Authored in yard.tscn coordinates, metres. The complete original brush hand
and its long turned sleeve already exist in the scene. This mesh joins them
at the shoulder and contains neither a second forearm nor a second brush.
"""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "oren_porch"))
import author_porch as oren
from author_oren_wash_hand import Hand
from paint_and_expression import paint_nose, smile
from brush_mouth import add_brush_mouth, brow_points, gathered_lips

V, X, Y, Z = np.asarray, oren.SIDE, oren.UP, oren.FRONT
unit, transfer, turn, SCALE = oren.unit, oren.transfer, oren.turn, oren.SCALE
FLOOR = -.0235
CROW = V([.0,.004,.0])
SELLA = V([-.815,.853,.765])
CUT = -.236


def sleeve_spine(hand, x):
    return hand.rest + hand.frame @ V([x,.15*x,-.10*x])


def cloth_ring(hand, x, angle):
    # Edge profile from the existing brush insert, including its uneven warp.
    s=np.clip((x-.020)/.325,0,1)
    fold=.0016*math.cos(5.*angle+6*x)+.0010*math.sin(9*angle-8*x)
    return sleeve_spine(hand,x)+hand.frame@V([0.,
             .0012*math.sin(2*angle)+(.023+.018*s+fold)*math.cos(angle),
             (.031+.017*s+fold)*math.sin(angle)])


class Prone(oren.Pose):
    def __init__(self, donor, hand, look):
        self.base=oren.Bind(donor)
        self.p=self.base.pivots
        self.at={"pelvis":np.zeros(3)}
        heading=unit(V([-.98,0,-.23]))
        across=unit(np.cross(Y,heading)-.04*Y)
        def torso(rise, twist=0.):
            up=unit(heading+rise*Y)
            return transfer(Y,X,up,turn(up,twist)@across)
        self.r={"pelvis":torso(.30,.025)}
        for bone,incline,twist in [("spine_01",.32,.01),("spine_02",.34,-.01),
                                   ("spine_03",.38,-.035)]:
            self.orient(bone,torso(incline,twist))
        # Place the original right shoulder using the full native child upper-
        # and lower-arm lengths, along the axis of the already painted sleeve.
        axis=unit(sleeve_spine(hand,.30)-hand.rest)
        lower=SCALE*np.linalg.norm(self.p["hand_r"]-self.p["lowerarm_r"])
        upper=SCALE*np.linalg.norm(self.p["lowerarm_r"]-self.p["upperarm_r"])
        shoulder=hand.rest+(lower+upper)*axis
        move=shoulder-self.origin("upperarm_r")
        self.at={k:v+move for k,v in self.at.items()}
        self.orient("upperarm_r",transfer(self.p["lowerarm_r"]-self.p["upperarm_r"],Y,-axis,hand.frame[:,1]))
        self.at["lowerarm_r"]=hand.rest+axis*lower
        self.orient("lowerarm_r",transfer(self.p["hand_r"]-self.p["lowerarm_r"],Y,-axis,hand.frame[:,1]))
        self.at["hand_r"]=hand.rest
        self.orient("hand_r",hand.frame)
        # The free elbow bears on the dust. The forearm runs inward toward
        # the board, clear of the held brush. His shoulder rises above it.
        shoulder=self.origin("upperarm_l")
        lower=self.p["lowerarm_l"]-self.p["upperarm_l"]
        distal=self.p["hand_l"]-self.p["lowerarm_l"]
        length=SCALE*np.linalg.norm(lower)
        down=max(-length+.002,.009-shoulder[1])
        elbow=shoulder+V([0.,down,0.])+unit(V([.29,0,.95]))*math.sqrt(max(.00001,length*length-down*down))
        fore=unit(V([-.927,.018,-.374]))
        self.orient("upperarm_l",transfer(lower,Y,elbow-shoulder,[-.78,-.25,-.48]))
        self.orient("lowerarm_l",transfer(distal,Y,fore,[.035,.998,-.02]))
        hand_direction=unit(V([-.945,-.083,-.313]))
        self.orient("hand_l",transfer(X,Y,hand_direction,[.0,.99,-.08]))
        for digit,bend in zip(oren.DIGITS,(.085,.061,.079,.106,.17)):
            for j,w in enumerate((1.,.76,.48),1):
                key=f"{digit}_0{j}_l"
                self.orient(key,self.rotation(self.base.parent[key])@turn(Z,-bend*w))
        # The small boy lies on his front with one boot turned out a little.
        # The knees remain under the breeches and both boots are the same
        # cut as his porch boots. Feet do not point straight up behind him.
        for side,sign,knee_y,ankle_y,splay in (("r",-1,.034,.055,.085),("l",1,.041,.091,.185)):
            thigh,calf,foot=(f"{b}_{side}" for b in ("thigh","calf","foot"))
            backward=-heading
            trail=unit(backward+sign*splay*across)
            for a,b,y,drift in ((thigh,calf,knee_y,trail),(calf,foot,ankle_y,unit(backward+sign*(splay+.075)*across))):
                start=self.origin(a)
                length=SCALE*np.linalg.norm(self.p[b]-self.p[a])
                dy=y-start[1]
                direction=unit(V([drift[0],0,drift[2]]))*math.sqrt(max(.00001,length*length-dy*dy))+dy*Y
                self.orient(a,transfer(self.p[b]-self.p[a],X,direction,across))
            self.orient(foot,transfer(Z,X,unit(trail+sign*.19*across-.32*Y),across+.14*sign*Y))
        # Neck extension and a small side inclination do the gross turn. The
        # two real globes make the remaining convergence on the crow or Sella.
        target=SELLA if look else CROW
        neck=self.origin("neck_01")
        estimate=neck+heading*.068+.105*Y
        aim=unit(target-estimate)
        eye_level=unit(aim + (-.17 if look else .12)*Y)
        head_up=unit(Y+.32*heading+(.22 if look else .09)*across)
        self.orient("neck_01",transfer(Y,Z,unit(.62*heading+.86*Y+.04*across),eye_level))
        head=self.origin("Head")
        eyes=donor.parts["Eyes"]
        self.target=target
        for _ in range(4):
            self.orient("Head",transfer(Z,Y,eye_level,head_up))
            centres=self.skin(eyes,oren.young(eyes["POSITION"]))
            eye_center=(centres.min(0)+centres.max(0))*.5
            aim=unit(target-eye_center)
            eye_level=unit(aim + (-.17 if look else .12)*Y)
        self.eye_centre=eye_center
        self.head_forward=self.rotation("Head")@Z

    def dressed(self,bone,p):
        return self.place(bone,oren.young(p))

    def eyes(self,donor):
        part=donor.parts["Eyes"]
        raw=part["POSITION"]
        result=self.skin(part,oren.young(raw))
        front_points=[]
        for side in (-1,1):
            use=raw[:,0]*side>0
            points=result[use]
            center=(points.min(0)+points.max(0))*.5
            gaze=unit(self.target-center)
            old=unit(self.head_forward)
            axis=np.cross(old,gaze)
            if np.linalg.norm(axis)>1e-8:
                rotation=turn(unit(axis),math.acos(np.clip(old@gaze,-1.,1.)))
                result[use]=(points-center)@rotation.T+center
            front_points.append(center+gaze*np.max((result[use]-center)@gaze))
        self.eyes_mark=np.mean(front_points,axis=0)
        return result


class FaceFigure(oren.Figure):
    def __init__(self, eyes, brows, pose, attention):
        super().__init__()
        self.eye_vertices=eyes
        self.brows=brows
        self.pose=pose
        self.attention=attention
        self.nail_count=0

    def add(self,name,points,triangles,uv):
        if name in ("ChinGrease","BlackUnderThumbnail"):
            return
        if name=="Nails":
            self.nail_count+=1
            if self.nail_count>5: return
        if name=="WarmEyes": points=self.eye_vertices
        if name=="Brows": points=brow_points(points,self.brows,self.pose,self.attention)
        super().add(name,points,triangles,uv)


class LeftSleeve(oren.Figure):
    def __init__(self,fig):
        super().__init__()
        self.surfaces=fig.surfaces
        self.side=0

    def add(self,name,p,i,uv):
        if name=="GoodShirt": self.side+=1
        if self.side==2: super().add(name,p,i,uv)


def retain_free_skin(fig,body):
    # Match the original colour pass's compact vertex order. Only the donor
    # head and free left arm survive; the working hand lives on the board.
    raw=body["POSITION"]; tris=body["tri"]
    mask=(abs(raw[:,0])>.306)|((abs(raw[:,0])<.163)&(raw[:,1]>1.491))
    ids=np.unique(tris[np.all(mask[tris],axis=1)])
    skin=fig.surfaces["OrenSkin"]
    faces=V(skin["i"]).reshape(-1,3)
    keep=raw[ids,0]>-.17
    faces=faces[np.all(keep[faces],axis=1)]
    used,indices=np.unique(faces,return_inverse=True)
    for key,dim in (("p",3),("n",3),("color",3),("uv",2)):
        skin[key]=V(skin[key]).reshape(-1,dim)[used].ravel().tolist()
    skin["i"]=indices.ravel().tolist()


def shirt_cap(fig,part,pose,hand):
    p=part["POSITION"].copy()
    low=np.clip((1.075-p[:,1])/.15,0,1)
    p[:,1]+=.058*low*low; p[:,0]*=1.+.024*np.sin(low*math.pi)
    points=pose.skin(part,oren.young(p)); uvs=part["TEXCOORD_0"]
    vals=part["POSITION"][:,0]-CUT
    faces=[]; verts=[]; tex=[]; contacts={}
    cache={}
    def add(token,position,uv):
        if token not in cache:
            cache[token]=len(verts);verts.append(position);tex.append(uv)
        return cache[token]
    for tri in part["tri"]:
        loop=[]
        for j,k in zip(tri,np.roll(tri,-1)):
            if vals[j]>=0:
                loop.append(add((int(j),),points[j],uvs[j]))
            if (vals[j]>=0)!=(vals[k]>=0):
                t=vals[j]/(vals[j]-vals[k])
                edge=points[j]+t*(points[k]-points[j]);uv=uvs[j]+t*(uvs[k]-uvs[j])
                n=add(tuple(sorted((int(j),int(k)))),edge,uv)
                loop.append(n)
                contacts[tuple(edge.round(7))]=edge
        for a in range(1,len(loop)-1): faces.append((loop[0],loop[a],loop[a+1]))
    fig.add("GoodShirt",verts,faces,tex)
    # The new cloth begins under the final course of the original sleeve.
    # Its other boundary consists of the actual clipped shoulder faces,
    # leaving neither a capped hole nor another arm behind the hand.
    cut=V(list(contacts.values()));center=cut.mean(0)
    inside=(cut-center)@hand.frame
    angles=np.arctan2(inside[:,2],inside[:,1])
    order=np.argsort(angles)
    cut=cut[order];angles=angles[order]
    cut=np.vstack([cut,cut[0]])
    angles=np.r_[angles,angles[0]+math.tau]
    rows=[]
    for t in (0.,.22,.48,.76,1.):
        row=[]
        for end,a in zip(cut,angles):
            x=.340+.0011*math.sin(a*3.)
            at=cloth_ring(hand,x,a)
            curve=.0014*math.sin(math.pi*t)*math.cos(5*a+1.5*t)
            radial=hand.frame[:,1]*math.cos(a)+hand.frame[:,2]*math.sin(a)
            row.append(at+(end-at)*t+radial*curve)
        rows.append(row)
    fig.rings("ShoulderJoin",rows,3)


def clothes(fig,donor,pattern,pose,hand):
    shirt_cap(fig,pattern.parts["Male_Peasant_Body"],pose,hand)
    for key,mat in (("Legs","Breeches"),("Feet","Boots")):
        part=pattern.parts["Male_Peasant_"+key]
        fig.add(mat,pose.skin(part,oren.young(part["POSITION"])),part["tri"],part["TEXCOORD_0"])
    for sign in (-1,1):
        rows=[]
        for t in np.linspace(0,1,10):
            rows.append([pose.dressed("spine_03",[sign*(.010+.018*t+.0105*w),1.528-.095*t,.044+.066*t+.001*w]) for w in np.linspace(0,1,4)])
        fig.rings("TurnedCuffs",rows if sign<0 else rows[::-1])
    oren.Tailor(LeftSleeve(fig),donor,pose).both()


def support_ground(fig):
    for key in ("Breeches","GoodShirt","Boots","WornLinen","OrenSkin","TurnedCuffs","CuffThread","Nails"):
        surface=fig.surfaces.get(key)
        if not surface: continue
        points=V(surface["p"]).reshape(-1,3)
        # Only the weight-bearing fronts of the boots, breeches, elbow and
        # fingertips reach the real native yard surface. Round the transition
        # just above the contact so cloth doesn't pass into the hard ground.
        height=points[:,1]-FLOOR
        at=height<.006
        if not at.any():continue
        t=np.clip(height[at]/.006,0,1)
        points[at,1]=FLOOR+.006*(2*t*t-t**3)+.00015*(1.-t)**2
        pts=V(surface["i"]).reshape(-1,3)[:,[0,2,1]]
        ns=np.zeros_like(points);a,b,c=points[pts].transpose(1,0,2)
        cross=np.cross(b-a,c-a)
        for i in range(3):np.add.at(ns,pts[:,i],cross)
        ns/=np.maximum(1e-12,np.linalg.norm(ns,axis=1))[:,None]
        surface["p"]=points.round(6).ravel().tolist()
        surface["n"]=ns.round(6).ravel().tolist()


def sculpt(donor,pattern,hand,stage):
    pose=Prone(donor,hand,stage!="rest")
    part=donor.parts["SuperHero_Male"]
    attention={"rest":1.0,"look":.77,"smile":0.0}[stage]
    raw=part["POSITION"]
    young=gathered_lips(raw,oren.young(raw),attention)
    final=pose.skin(part,smile(raw,young,float(stage=="smile")))
    surface=oren.SkinSurface(part,final)
    fig=FaceFigure(pose.eyes(donor),donor.parts["Eyebrows"],pose,attention)
    oren.skin_and_nails(fig,donor,pose,surface,final)
    retain_free_skin(fig,part)
    oren.hair(fig,pose,surface)
    clothes(fig,donor,pattern,pose,hand)
    support_ground(fig)
    add_brush_mouth(fig,surface,{"rest":1.0,"look":.96,"smile":0.0}[stage])
    nose,normal=paint_nose(fig,surface)
    mouth=surface.chin(0.,1.623)[0]
    grip=hand.rest+hand.frame@(hand.pose[hand.fingers["thumb"]["chain"][-1]][:3,:3]@hand.fingers["thumb"]["pad"]+
                               hand.pose[hand.fingers["thumb"]["chain"][-1]][:3,3])
    marks={"eyes_"+stage:pose.eyes_mark,"gaze_"+stage:unit(pose.target-pose.eyes_mark),
           "mouth_"+stage:mouth,"nose_"+stage:nose,"nose_out_"+stage:normal,
           "elbow_r":pose.origin("lowerarm_r"),"elbow_l":pose.origin("lowerarm_l"),
           "sella_eye":SELLA,"brush_grip":grip,"crow":CROW}
    return fig.surfaces,marks


def main():
    donor=oren.Source(oren.SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
    pattern=oren.Source(oren.SOURCE/"Male_Peasant.gltf")
    hand=Hand("yard");hand.fit()
    parts,marks=sculpt(donor,pattern,hand,"rest")
    targets={}
    for stage,label in (("look","LookUp"),("smile","Smile")):
        shaped,samples=sculpt(donor,pattern,hand,stage)
        marks.update(samples)
        targets[label]={k:{"p":v["p"],"n":v["n"]} for k,v in shaped.items()}
    with tempfile.TemporaryDirectory(prefix="oren-in-the-yard-") as tmp:
        folder=Path(tmp)
        (folder/"project.godot").write_text("config_version=5\n")
        (folder/"palette.gd").write_bytes((HERE.parent/"oren_porch/bake_porch.gd").read_bytes())
        (folder/"cook.gd").write_bytes((HERE/"cook_prone.gd").read_bytes())
        (folder/"figure.json").write_text(json.dumps(dict(parts=parts,targets=targets,
            marks={k:v.round(7).tolist() for k,v in marks.items()}),separators=(",",":")))
        oren.images(folder)
        out=oren.GAME/"assets/narrative_props/prologue/oren_under_the_wagon.res"
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(folder),
                        "--script","res://cook.gd","--",str(out)],check=True)
    oren.finish_portraits()


if __name__=="__main__":
    main()
