"""The borrowed shawl, in the seated child's board frame, metres and +Z forward."""
import numpy as np

TAU = 2 * np.pi
KNOTS = np.array([0, .09, .20, .34, .49, .73, 1.])


def ease(lo, hi, value):
    t = np.clip((value-lo)/(hi-lo), 0, 1)
    return t*t*(3-2*t)


def pose(points, stage):
    p = np.array(points, dtype=float)
    x, y, z = np.moveaxis(np.asarray(points, dtype=float), -1, 0)
    if stage == "held":
        roll = -.207 * ease(.08, .42, y)
        h = y-.090
        p[..., 0] = x*np.cos(roll) - h*np.sin(roll) + .008*ease(.12, .55, y)
        p[..., 1] = x*np.sin(roll) + h*np.cos(roll) + .090
        p[..., 2] = z - .012*ease(.18, .60, y)
    elif stage == "shiver":
        # One caught breath, shoulders drawing in and up, the chin tucking.
        shoulders = np.exp(-((y-.453)/.109)**2)*ease(.035,.146,np.abs(x))
        upper = ease(.25,.53,y)
        p[..., 0] = x - .005*np.sign(x)*shoulders
        p[..., 1] = y + .0075*shoulders - .002*upper*ease(.52,.65,y)
        p[..., 2] = z + .004*upper + .003*shoulders
    return p


def panel(u, t):
    """u runs from Oren's left front selvedge (+X) across his back to the right."""
    gap = .18 + .355*ease(.20,.78,t)
    a = gap + u*(TAU-2*gap)
    sn, cs = np.sin(a), np.cos(a)
    height = np.interp(t,KNOTS,[.547,.518,.483,.444,.367,.238,.108])
    rx = np.interp(t,KNOTS,[.065,.115,.167,.192,.209,.207,.185])
    rz = np.interp(t,KNOTS,[.068,.090,.114,.145,.158,.173,.177])
    center = np.interp(t,KNOTS,[-.034,-.032,-.030,-.024,-.016,.002,.022])
    front = max(0.,cs)
    fold = (.010*np.sin(8*a+1.17*t)+.005*np.sin(15*a-1.8*t))*ease(.06,.74,t)
    # Two falls break differently over his arms; the lower edge rests over
    # his lap at the front. The nape is high and well clear of his face.
    height += (.019*np.cos(a*.5+1.1)+.010*np.sin(4*a-.7))*t**2
    height += (.047*front - .012*abs(sn))*t**2
    height -= .026*front*(1-t)**1.5
    return np.array([.004+(rx+fold)*sn, height, center+(rz+fold)*cs+.018*front*t])


def normal(u, t):
    h=.0001
    du=panel(u+h,t)-panel(u-h,t)
    dt=panel(u,min(1.,t+h))-panel(u,max(0.,t-h))
    n=np.cross(du,dt)
    return -n/np.linalg.norm(n)


def outer(u,t, stage="rest"):
    return pose(panel(u,t), stage)


# The camera-side yellow pickets belong to the hem, not the hand contact.
# u≈.743 is at the outside of his right shoulder; lower u is farther back.
SHOULDER = (.744, .206)


def cloth(fig):
    ts=np.unique(np.r_[KNOTS,np.linspace(0,1,36),SHOULDER[1]])
    us=np.unique(np.r_[np.linspace(0,1,87),SHOULDER[0]])
    for name,start,end in (("ShawlWool",.020,.980),("OchreSelvedge",0,.020),("OchreSelvedge",.980,1.)):
        strip=us[(us>start)&(us<end)]
        strip=np.r_[start,strip,end]
        points=[panel(u,t) for t in ts for u in strip]
        faces=[]
        uv=[(u*5,t*2.1) for t in ts for u in strip]
        n=len(strip)
        for i in range(len(ts)-1):
            for j in range(n-1):
                a=i*n+j
                faces.extend(((a,a+n,a+1),(a+1,a+n,a+n+1)))
        fig.add(name,points,faces,uv)
    for u in (.008,.016,.985,.993):
        path=[panel(u,t)+normal(u,t)*.00055 for t in ts]
        fig.cord("BoundEdge",path,[.00068]*len(path),.62,5)
    # Short soft ends issuing from the actual hem across his lap, some
    # paired, most rubbed down. No cord or tassels added around the neck.
    for j in range(41):
        u=(j+.49)/41
        tip=panel(u,1)
        strand=np.array([.002*np.sin(j*2.7),-.006-.0035*np.cos(j*1.8),.0015*np.cos(j)])
        fig.cord("ShawlWool",[tip,tip+.43*strand,tip+strand],
                 [.0012,.00091,.00023],.60,5)
