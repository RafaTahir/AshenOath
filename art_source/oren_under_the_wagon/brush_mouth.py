"""The crow painter holds the very tip of his tongue between his teeth.

All surfaces sample the real lips in the existing posed head. The contact is
on Oren's left, the side we can see from Sella's place beside the wagon.
"""
import math
import numpy as np


def gathered_lips(raw, child, attention):
    result = child.copy()
    x,y,z = raw.T
    front = np.clip((z-.049)/.023,0.,1.)
    place = np.exp(-((x-.0156)/.012)**4)
    seam = 1.6237-.0016*(x-.016)/.016
    v = y-seam
    # Ease his two real lip rolls around the tongue. The mouth remains
    # together across the other side and at the corners.
    lip = place*front*attention
    result[:,1] += lip*(.00112*np.exp(-((v-.0034)/.0032)**2)
                      -.00205*np.exp(-((v+.0032)/.0041)**2))
    result[:,2] += lip*(.00058*np.exp(-((v+.004)/.0040)**2)
                       -.00220*np.exp(-(v/.0023)**2))
    cheek = front*np.exp(-((x-.036)/.021)**2-((y-1.637)/.017)**2)
    inner_brow = front*np.exp(-((abs(x)-.021)/.013)**2-((y-1.700)/.009)**2)
    result[:,1] += attention*(.00077*cheek-.00127*inner_brow)
    return result


def brow_points(posed, part, pose, attention):
    raw = part["POSITION"]
    inner = np.exp(-((abs(raw[:,0])-.021)/.014)**2)
    return posed - (attention*.00135*inner)[:,None]*pose.rotation("Head")[:,1]


def add_brush_mouth(fig, surface, amount):
    # Once he smiles, all three small surfaces slide behind his closed lips.
    # Corresponding vertices remain present for normalized native pose blending.
    withdraw = (1.-amount)*.013
    def lip(x,y,depth):
        xyz,n,_ = surface.chin(float(x),float(y))
        return xyz+n*(depth-withdraw)
    def part(rows, tint):
        colors,points,uv,faces = [],[],[],[]
        for iy,row in enumerate(rows):
            for ix,(x,y,z,color) in enumerate(row):
                u=ix/(len(row)-1)
                v=iy/(len(rows)-1)
                points.append(lip(x,y,z))
                colors.append((np.asarray(tint)*color).clip(0.,1.))
                uv.append((u,v))
                if ix and iy:
                    k=iy*len(row)+ix
                    faces.extend(((k-len(row)-1,k-len(row),k),(k-len(row)-1,k,k-1)))
        fig.add("BrushMouth",points,faces,uv)
        fig.surfaces["BrushMouth"].setdefault("color",[]).extend(np.asarray(colors).round(5).ravel().tolist())

    # In the narrow shadow of his upper lip, two worn incisor edges catch
    # the morning light. Only a sliver of each clears the pink tongue.
    uvals=np.linspace(0,1,15)
    seam=lambda x: 1.6237-.0016*(x-.016)/.016
    shadow=[]
    for v in (0.,.44,1.):
        row=[]
        for u in uvals:
            x=.0025+.025*u; h=.0023*math.sin(math.pi*u)**.78+.00014
            row.append((x,seam(x)+(v*2-1)*h,.00023,.61+.16*v))
        shadow.append(row)
    part(shadow,(.45,.225,.217))
    for x0,x1 in ((.0060,.0139),(.0144,.0197)):
        tooth=[]
        for v in (0.,.32,.84,1.):
            row=[]
            for u in np.linspace(0,1,7):
                x=x0+(x1-x0)*u; edge=math.sin(math.pi*u)**.63
                y=seam(x)+.00120-.0014*edge*(1-v)-.00025*u
                row.append((x,y,.00048+.00037*edge,.87+.10*edge-.08*v))
            tooth.append(row)
        part(tooth,(.84,.79,.70))

    # A short rounded wedge, slightly flattened against the incisor. Six
    # curved cross sections carry the warmer lower edge and a faint sulcus.
    tongue=[]
    for v in np.linspace(0,1,8):
        row=[]
        for u in np.linspace(-1,1,15):
            shoulder=(max(0.,1-u*u))**.64
            x=.0172+(.0080-.0014*v)*u+.0023*(1-v)
            base=seam(x)+.00041
            y=base-.00032-(1-v)*(.0010+.0052*shoulder)
            z=.00059+.00255*shoulder*(1-.39*v)+.00133*math.sin(math.pi*v)*shoulder
            z-=.00027*math.exp(-((u+.10)/.17)**2)*math.sin(math.pi*v)
            shade=.73+.19*shoulder+.052*math.sin(math.pi*v)-.033*math.exp(-((u+.10)/.17)**2)
            row.append((x,y,z,shade))
        tongue.append(row)
    part(tongue,(.78,.465,.415))
