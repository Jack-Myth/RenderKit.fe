"""Build Sunshower's indexed meshes. Python 3, standard library only, Y up.
The runtime reads the packed RenderKit layout directly. UV1 holds surface ID and animation weight.
"""
from math import sin,cos,pi,sqrt,atan2,tau
from random import Random
from pathlib import Path
from contextlib import contextmanager
import struct,json

DIR=Path(__file__).resolve().parents[2]/'examples/Sunshower/assets/models'
rng=Random(1627)
R=rng.uniform
pick=rng.choice
X,Y,Z=(1,0,0),(0,1,0),(0,0,1)
O=(0,0,0)
def add(a,b):return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b):return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,s):return (a[0]*s,a[1]*s,a[2]*s)
def dot(a,b):return sum(i*j for i,j in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def unit(a):return mul(a,1/max(1e-10,sqrt(dot(a,a))))
def mix(a,b,t):return add(a,mul(sub(b,a),t))
def rot(p,y=0,x=0,z=0):
    a,b,c=p
    a,b=a*cos(z)-b*sin(z),a*sin(z)+b*cos(z)
    b,c=b*cos(x)-c*sin(x),b*sin(x)+c*cos(x)
    return (a*cos(y)+c*sin(y),b,c*cos(y)-a*sin(y))

origin=O
axes=(X,Y,Z)
group='land'
kind='solid'
parts={}
def direction(p):return add(add(mul(axes[0],p[0]),mul(axes[1],p[1])),mul(axes[2],p[2]))
def world(p):return add(origin,direction(p))
@contextmanager
def place(o=O,y=0,x=0,z=0,name=None,mode=None):
    global origin,axes,group,kind
    old=origin,axes,group,kind
    origin=world(o)
    axes=tuple(direction(rot(axis,y,x,z)) for axis in (X,Y,Z))
    if name:group=name
    if mode:kind=mode
    try:yield
    finally:origin,axes,group,kind=old

def rgb(c):
    if isinstance(c,str):return tuple(v/255 for v in bytes.fromhex(c))
    return c
def tint(c,v):return tuple(min(1,k*v) for k in rgb(c))
def verts(positions,normals,colors,tag,uvs,weights,indices):
    verts,idx=parts.setdefault((group,kind),(bytearray(),bytearray()))
    start=len(verts)//72
    for p,n,col,uv,w in zip(positions,normals,colors,uvs,weights):
        verts.extend(struct.pack('<18f',*world(p),*direction(n),*uv,tag,w,0,0,0,0,*rgb(col),1))
    idx.extend(struct.pack('<%dI'%len(indices),*(i+start for i in indices)))
def face(ps,c,tag=0,n=None,uv=None,w=1):
    if n is None:n=unit(cross(sub(ps[1],ps[0]),sub(ps[2],ps[0])))
    if uv is None:uv=[(0,1),(1,1),(1,0),(0,0)]
    count=len(ps)
    verts(ps,[n]*count,[c]*count,tag,uv,w if isinstance(w,list) else [w]*count,[0,1,2] if count==3 else [0,1,2,0,2,3])
def panel(p,a,b,c,tag=0,uv=None,w=1):
    face([add(p,add(mul(a,i/2),mul(b,j/2))) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],c,tag,uv=uv,w=w)
def box(p,s,c,tag=0):
    a,b,d=s
    for side in (-1,1):
        panel(add(p,(0,0,d*side/2)),(a*side,0,0),(0,b,0),c,tag)
        panel(add(p,(0,b*side/2,0)),(a,0,0),(0,0,-d*side),c,tag)
        panel(add(p,(a*side/2,0,0)),(0,0,-d*side),(0,b,0),c,tag)
def sign(p,a,b,num):
    col,row=num%4,num//4
    panel(p,a,b,'ffffff',9,[((col+u)/4,(row+v)/8) for u,v in [(0,1),(1,1),(1,0),(0,0)]])
def grid(ps,ns,cs,tag,cols,rows,wt=None):
    indices=[]
    for j in range(rows-1):
        for i in range(cols-1):
            k=j*cols+i
            indices.extend((k,k+1,k+cols,k+cols,k+1,k+cols+1))
    verts(ps,ns,cs,tag,[(i/(cols-1),1-j/(rows-1)) for j in range(rows) for i in range(cols)],wt or [1]*len(ps),indices)
def ball(p,s,c,tag=0,n=9,m=6):
    if isinstance(s,(int,float)):s=(s,s,s)
    ps=[];ns=[]
    for j in range(m+1):
        phi=(j/m-.5)*pi
        for i in range(n+1):
            a=tau*i/n
            d=sin(a)*cos(phi),sin(phi),cos(a)*cos(phi)
            ps.append(add(p,tuple(u*v for u,v in zip(d,s))))
            ns.append(unit(tuple(u/v for u,v in zip(d,s))))
    grid(ps,ns,[c]*len(ps),tag,n+1,m+1)
def basis(axis):
    z=unit(axis)
    x=unit(cross(Y if abs(z[1])<.95 else Z,z))
    return x,cross(z,x),z
def rod(a,b,r,c,tag=0,n=7,r2=None,caps=True):
    if r2 is None:r2=r
    x,y,z=basis(sub(b,a))
    ring=[add(mul(x,cos(i*tau/n)),mul(y,sin(i*tau/n))) for i in range(n+1)]
    ps=[add(p,mul(d,v)) for p,v in [(a,r),(b,r2)] for d in ring]
    slope=(r-r2)/max(1e-6,dot(sub(b,a),z))
    ns=[unit(add(d,mul(z,slope))) for d in ring]
    grid(ps,ns*2,[c]*len(ps),tag,n+1,2)
    if caps:
        ix=[k for i in range(1,n-1) for k in (0,i,i+1)]
        for pts,h in [(ps[:n][::-1],-1),(ps[n+1:-1],1)]:
            verts(pts,[mul(z,h)]*n,[c]*n,tag,[(0,0)]*n,[1]*n,ix)
def post(x,y,z,h,r,c,tag=0,n=10,r2=None):rod((x,y,z),(x,y+h,z),r,c,tag,n,r2)
def rope(path,r,c,tag=0,n=6):
    ps=[];ns=[];cs=[]
    for j,p in enumerate(path):
        d=unit(sub(path[min(len(path)-1,j+1)],path[max(0,j-1)]))
        if j==0:x,y,_=basis(d)
        else:
            x=unit(cross(y,d));y=cross(d,x)
        for i in range(n+1):
            q=add(mul(x,cos(i*tau/n)),mul(y,sin(i*tau/n)))
            ps.append(add(p,mul(q,r)));ns.append(q)
            cs.append(c(j) if callable(c) else c)
    grid(ps,ns,cs,tag,n+1,len(path))
def sag(a,b,depth,r,c,tag=0,k=16):
    rope([add(mix(a,b,i/k),(0,-4*depth*i*(k-i)/k**2,0)) for i in range(k+1)],r,c,tag,5)
def hoop(p,axis,r,t,c,tag=0,n=20):
    x,y,z=basis(axis)
    rope([add(p,add(mul(x,r*cos(a*tau/n)),mul(y,r*sin(a*tau/n)))) for a in range(n+1)],t,c,tag,7)
def write():
    table=[]
    with (DIR/'Port.bin').open('wb') as f:
        for (name,mode),(vb,ib) in parts.items():
            table.append(dict(name=name,mode=mode,start=f.tell(),vertices=len(vb),indices=len(ib)))
            f.write(vb);f.write(ib)
        print(len(table),'parts,',sum(t['indices'] for t in table)//12,'triangles,',f.tell(),'bytes')
    (DIR/'Port.json').write_text(json.dumps(table,indent=1),encoding='utf8')

ink='273e4a';steel='607d84';dark='24333b';milk='fff9e5';white='f9ffff'
orange='f55924';gold='ffbb34';rust='b55e36';brass='d79046';red='ed4535'
sea='288b9a';navy='235575';blue='2386c4';wood='ba7950';tan='dfb779'
cement='c5c7bf';shade='97a6a3';light='ffefab';mint='54cab9'
def glass(p,s,c='a8e4ee'):
    with place(mode='glass'):box(p,s,c,16)
def droplet(p,r=.024):
    ball(p,(r,r*1.4,r),'fffcca',6,5,3)
def rails(a,b,height=.61,k=4,c=milk):
    for i in range(k+1):
        p=mix(a,b,i/k);rod(p,add(p,(0,height,0)),.022,c)
    for h in [height,height*.49]:rod(add(a,(0,h,0)),add(b,(0,h,0)),.021,c)
def lifering(p,axis,size=.215):
    hoop(p,axis,size,size*.255,lambda j:milk if j%6 in [0,1] else orange,0,24)
    hoop(p,axis,size*1.4,.009,tan)
def tire(p,axis,r=.23):
    hoop(p,axis,r,.36*r,dark)
    hoop(p,axis,r*1.25,.112*r,'45555a')
def crate(p,c=white,w=.77,d=.51,h=.36):
    x,y,z=p
    box((x,y+.035,z),(w,.07,d),c)
    for j in [-1,1]:
        box((x+j*(w-.043)/2,y+h*.5,z),(.043,h,d),c)
        box((x,y+h*.47,z+j*(d-.04)/2),(w,h*.87,.04),c)
        box((x,y+h,z+j*d/2),(w+.05,.05,.046),c)
        box((x+j*w/2,y+h,z),(.05,.05,d),c)
        for k in [-.4,-.24,.24,.4]:
            box((x+k*w,y+h*.5,z+j*d/2),(.024,h,.034),c)
        box((x,y+h*.7,z+j*(d/2+.001)),(w*.24,.042,.006),steel)
def pot(p,scale=1):
    x,y,z=p
    post(x,y,z,.34*scale,.13*scale,'bd6344',0,10,.19*scale)
    for i in range(16):
        d=i*2.4;r=R(.09,.29)*scale
        a=(x,y+.31*scale,z); b=(x+r*sin(d),y+R(.39,.87)*scale,z+r*cos(d))
        rod(a,b,.008,'519b56',0,4,caps=False)
        with place(b,d,x=R(.3,1.6)):ball(O,(.08*scale,.14*scale,.028*scale),pick(['459954','589e46','9ed459']),4,6,4)

def quay():
    # The water top is at y=0. All edges terminate on the same 20 by 20 plinth.
    box((0,-2.19,0),(20.08,.34,20.08),'2c5862')
    box((0,-2.025,0),(20.03,.075,20.03),'d7b46c')
    box((0,-1.92,0),(20,.18,20),'80aca0',2)
    for x,z,w,d in [(0,7.55,20,4.9),(-7.25,-2.46,5.5,15.12)]:
        box((x,-.56,z),(w,2.55,d),'758b89',2)
        box((x,.845,z),(w,.31,d),cement,1)
    for i in range(10):
        for j in range(3):
            box((-9+i*2,.998,5.92+j*1.63),(1.993,.018,1.624),tint('cdd0c9',R(.95,1.04)),1)
    for j in range(8):
        box((-7.25,.998,4.15-j*1.88),(5.49,.018,1.867),tint(cement,R(.98,1.07)),1)
    for pos,yaw,L,N in [((10,0,5.1),pi,14.5,13),((-4.5,0,5.1),pi/2,15.1,14),((-10,0,10),0,20,18),((10,0,10),pi/2,4.9,5),((-10,0,-10),-pi/2,20,18),((-4.5,0,-10),pi,5.5,5)]:
        with place(pos,yaw):
            for i in range(N):
                for row in range(5):
                    box(((i+.5)*L/N,.48-row*.51,.04+R(-.01,.01)),(L/N-.016,.498,.134),tint('acb6b0',R(.9,1.06)),2)
                box(((i+.5)*L/N,.869,.043),(L/N-.012,.258,.19),'d2d2c7',1)
    for x in [-4,-2.65,-1.3,2.65,4.1,5.55,9.25]:
        box((x,1.115,5.32),(1.19,.23,.28),gold,17)
    for z in [3,1.55,-.4,-1.85,-4.1]:
        box((-4.74,1.115,z),(.28,.23,1.22),gold,17)
    for i in range(5):
        box((.71,.44-.102*i,4.93-i*.27),(2.16,1.07,.29),'c3c9bf',1)
    box((.7,.13,3.28),(2.51,.5,.94),shade,2)
    for x in [-.3,1.7]:post(x,-1.75,3.25,2.24,.088,steel)
    for x,z,yaw in [(3.87,4.89,pi),(-3.85,4.89,pi),(-4.27,-1,pi/2)]:
        with place((x,0,z),yaw):
            for side in (-.27,.27):
                rope([(side,-1.64,0),(side,1.12,0),(side,1.32,-.12),(side,1.32,-.42),(side,1,-.52)],.043,rust,5)
            for i in range(10):rod((-.27,.9-i*.26,0),(.27,.9-i*.26,0),.031,'c58255',5)
    for x in [-3.52,-1.13,2.12,4.46,6.23,9.45]:
        hoop((x,.58,4.9),Z,.126,.028,rust)
        box((x,.69,4.94),(.14,.15,.09),steel)
    # Breached ramp at the right end of the quay.
    with place((7.8,.54,3.35),x=-.28):
        box(O,(2.54,.2,4.12),'b2b7aa',1)
        for side in [-.72,.72]:
            box((side,.12,0),(.12,.1,4.14),'845b46',5)
        for i in range(12):box((0,.1,-1.83+i*.34),(2.32,.028,.06),shade)
    for i in range(800):
        x,z=R(-4.3,9.84),R(-9.88,4.9);r=R(.035,.17)
        ball((x,-1.8,z),(r,r*.57,r*.77),pick(['829e91','96bdac','568783','e1d8b7','75aaa0']),0,5,3)
    for i in range(130):
        x,z=R(-4.3,9.85),R(4.79,4.93)
        if i%2:x,z=R(-4.35,-4.24),R(-9,4.72)
        y=R(-.72,-.12)
        for j in range(4):
            ball((x+R(-.08,.08),y+R(-.09,.09),z+R(-.06,.06)),(.049,.074,.058),pick(['d9d7b4','78918b','96a9a0']),0,5,3)
    for i in range(46):
        x,z=R(-4.1,9.76),R(-9.3,4.6)
        if i<13:x=R(9.1,9.8)
        for j in range(5):
            a=R(0,tau);h=R(.32,1.1)
            q=(x,-1.82,z)
            r=(x+sin(a)*.27,-1.82+h,z+.24*cos(a))
            face([q,add(q,(.07,0,.025)),r],pick(['348e72','5ab864','a7ce69']),7,w=[0,0,h])
    for p in [(8.8,-1.67,.18),(5.3,-1.69,-4.4),(-3.4,-1.7,2.8)]:tire(p,Y,.39)
    for j in range(34):
        hoop((9.38+.23*sin(j*.34),-1.67+.015*cos(j*.43),-4.4+j*.188),(j%2,1-j%2,0),.114,.024,'814a32',5,10)
    # Transparent sides; water and puddles are different mirror planes.
    with place(mode='section'):
        panel((10,-.91,-2.45),(0,0,-15.1),(0,1.82,0),sea)
        panel((2.75,-.91,-10),(-14.5,0,0),(0,1.82,0),sea)
    with place(mode='water'):
        ps=[(-4.5+i*14.5/128,0,5.1-j*15.1/128) for j in range(129) for i in range(129)]
        grid(ps,[Y]*len(ps),[sea]*len(ps),28,129,129)
    with place(mode='pools'):
        for x,z,rx,rz in [(.6,6.41,1.47,.49),(-3.7,6.5,.8,.34),(5,7.66,1.71,.5),(-5.67,2.24,.79,1.1),(2.15,8.75,.84,.29),(-7.2,2,.52,.41)]:
            pts=[]
            for i in range(40):
                a=tau*i/40;d=.88+.1*sin(3*a+x)+.09*cos(7*a+z)
                pts.append((x+rx*cos(a)*d,0,z+rz*sin(a)*d))
            for i in range(40):face([(x,0,z),pts[i],pts[(i+1)%40]],sea,n=Y)

def pier():
    for x,z,w,d in [(-1.53,-7.46,6.1,1.62),(7.22,-8.856,5.54,.62)]:
        far=x>3
        h=.48 if far else 1
        box((x,(h-1.85)/2,z),(w,h+1.85,d),shade,2)
        box((x,h,z),(w+.12,.15,d+.12),cement,1)
        box((x,h+.25,z-d*.41),(w,.42,.22),shade,1)
        for i in range(10):
            box((x-w/2+(i+.5)*w/10,h*.5,z+d*.5),(w/10-.014,h,.094),tint(cement,R(.8,1)),2)
    for x,z in [(1.9,-7.86),(1.93,-7.21),(1.84,-6.68),(-1.2,-8.59),(-2.3,-8.78),(-3.3,-8.85),(9.21,-8.5),(8.78,-8.47),(9.36,-8.04)]:
        with place((x,.18,z),R(0,6),R(-.6,.7),R(-.8,.8)):
            for j in range(3):
                a=tau*j/3
                rod(O,(.65*sin(a),-.26,.65*cos(a)),.255,'c6cbc7',1,7,.149)
            rod(O,(0,.69,0),.255,'d3d5d1',1,7,.149)
    with place((.62,1.07,-7.46)):
        post(0,0,0,.24,.869,shade,1,24)
        for i in range(5):
            post(0,.24+i*.59,0,.59,.657-.047*i,red if i%2==0 else white,5,28,.657-.047*(i+1))
        post(0,3.19,0,.15,.72,red,5,28)
        post(0,3.34,0,.62,.365,navy,0,16)
        post(0,3.44,0,.41,.381,light,11,16)
        for j in range(12):
            a=tau*j/12
            post(.687*cos(a),3.3,.687*sin(a),.44,.019,red)
            if not j%2:post(.38*cos(a),3.35,.38*sin(a),.59,.03,ink)
        for h in [3.55,3.74]:hoop((0,h,0),Y,.695,.024,red)
        post(0,3.95,0,.32,.518,red,0,24,.08)
        post(0,4.25,0,.51,.026,steel)
        box((0,.76,.636),(.44,1.03,.065),ink)
        sign((0,.86,.674),(.36,0,0),(0,.18,0),12)
        for j in [1.56,2.53]:
            for i in range(4):
                with place(y=i*pi/2):
                    box((0,j,.666-j*.077),(.19,.31,.062),milk)
                    box((0,j,.704-j*.077),(.127,.227,.032),navy)
    rails((-4.46,1.09,-6.78),(-.22,1.09,-6.78),.48,7,steel)
    for x in [4.57,9.77]:post(x,.5,-8.856,.83,.067,red)

def hull(length,beam,paint=white,trim=sea,openboat=False):
    # Rounded keel, flaring sheer, raised stem and inset gunwales.
    stations=[(-.5,.73,.02),(-.44,.94,0),(-.22,1,0),(.07,.98,0),(.27,.85,.04),(.41,.56,.12),(.48,.24,.18),(.52,.025,.245)]
    def point(t,w,h):
        z,k,l=stations[t]
        return w*k*beam/2,h+l*max(0,h*2),z*length
    profile=[(0,-.34),(.57,-.255),(.84,-.092),(.93,.056),(.953,.117),(.993,.34),(1,.435),(1,.498),(.878,.498),(.85,.27),(0,.27)]
    colors=['914835','ab4a39',trim,navy,paint,paint,trim,paint,'c6dbd8','cddbd4']
    if openboat:
        profile=[(0,-.29),(.81,-.08),(1,.33),(1,.4),(.89,.4),(.77,.12),(0,.12)]
        colors=[wood,'c98c4d','734d31',tan,wood,'926747']
    for side in [-1,1]:
        for i,c in enumerate(colors):
            for j in range(len(stations)-1):
                quad=[point(t,profile[k][0]*side,profile[k][1]) for t,k in [(j,i),(j,i+1),(j+1,i+1),(j+1,i)]]
                face(quad[::side],c,3 if openboat else 5)
        for j in [0,len(stations)-1]:
            for k in range(len(profile)-2):
                p,q=[point(j,profile[t][0]*side,profile[t][1]) for t in [k,k+1]]
                face([p,q,(0,q[1],q[2]),(0,p[1],p[2])],paint,5,n=(0,0,-1 if not j else 1))
        rope([point(i,side,.408 if openboat else .5) for i in range(len(stations))],.025,ink)
    if openboat:
        for z in [-.82,0,.82]:box((0,.31,z),(beam*.83,.08,.185),tan,3)

def thermos(p):
    x,y,z=p
    post(x,y,z,.247,.056,'b7d4d3',0,14)
    post(x,y+.245,z,.053,.058,ink)
    post(x+.147,y,z,.116,.056,milk)
    post(x+.147,y+.115,z,.008,.057,navy)
    post(x+.147,y+.12,z,.006,.046,'784832')
    hoop((x+.199,y+.07,z),Z,.036,.01,milk,0,12)

def oilskin(p):
    with place(p):
        rod((0,.24,0),(0,.28,.065),.017,brass)
        hoop((0,.21,.07),X,.045,.009,ink)
        ball((0,.142,.075),(.105,.114,.089),'ffdf48')
        post(0,-.48,.092,.64,.178,'ffc42b',0,10,.122)
        for s in [-1,1]:
            rod((s*.11,.09,.103),(s*.205,-.308,.16),.065,'ffca34',0,7,.046)
            rod((s*.185,-.229,.15),(s*.198,-.272,.153),.056,milk)
        rod((0,-.44,.269),(0,.15,.208),.01,'b78325')
        for i in range(4):ball((0,-.33+i*.12,.268-i*.012),.013,steel,0,5,3)
def helm():
    # Viewed from the stern. The rear opening stays free of glass.
    box((0,.62,.51),(1.18,.63,.35),'34607a',5)
    box((0,.95,.462),(1.23,.048,.455),wood,3)
    for i in [-1,1]:
        with place((i*.281,1.099,.498),x=.13):
            box(O,(.396,.261,.134),ink)
            sign((0,0,-.069),(-.345,0,0),(0,.212,0),4 if i<0 else 5)
            for k in range(4):ball((-.14+k*.09,-.118,-.072),.009,orange if k==0 else milk,6,5,3)
    rod((-.229,.865,.315),(-.229,.887,.131),.055,brass)
    hoop((-.229,.893,.117),Z,.167,.023,ink)
    for i in range(6):
        a=i*pi/3
        rod((-.229,.893,.117),(-.229+cos(a)*.191,.893+sin(a)*.191,.117),.013,'bd8154')
    thermos((.404,.975,.304))
    with place((-.576,1.22,-.051),pi/2):
        box(O,(.43,.389,.022),wood)
        sign((0,.055,.017),(.384,0,0),(0,.211,0),6)
        sign((.082,-.102,.018),(.211,0,0),(0,.098,0),7)
        box((0,.16,.03),(.081,.031,.018),steel)
    with place((.51,1.15,-.347),-pi/2):oilskin(O)
    sign((.38,1.409,.673),(-.168,0,0),(0,.114,0),8)
    rod((.074,1.68,.58),(.074,1.485,.58),.005,red)
    box((.074,1.445,.58),(.066,.118,.019),red)
    sign((.074,1.445,.569),(-.06,0,0),(0,.092,0),13)
    post(.203,.3,-.254,.31,.045,steel)
    box((.203,.642,-.254),(.34,.105,.326),'26637a')
    box((.203,.79,-.408),(.34,.37,.078),'428699')

def fishing(index,L,B,trim):
    with place(name='boat'+str(index)):
        hull(L,B,white,trim)
        for s in [-1,1]:
            for z in [-1.37,-.39,.65]:
                t=z*L/5.1
                sag((s*B*.472,.51,t-.103),(s*B*.534,.325,t),.035,.017,tan)
                tire((s*B*.529,.23,t),X,.159)
            for z in [-1.7,1.14]:
                post(s*B*.413,.484,z,.118,.038,steel)
            path=[(s*B*ratio,.51+h,z*L) for ratio,h,z in [(.46,0,.04),(.451,.054,.217),(.36,.14,.324),(.22,.26,.44),(.015,.439,.512)]]
            rope([add(p,(0,.313,0)) for p in path],.018,milk)
            for p in path:rod(p,add(p,(0,.313,0)),.016,milk)
            with place((s*B*.5,.257,.041),s*pi/2):
                sign((0,0,.008),(.693,0,0),(0,.17,0),14+index)
            for j in range(9):droplet((s*B*.49,.484,-1.45+j*.25),.013)
        if index==0:
            for z in [-1.24,-.59,.41,1.1]:box((0,.47,z),(1.38,.076,.22),wood,3)
            box((0,.489,-1.99),(.49,.588,.372),ink)
            for side in [-1,1]:
                for z in [-.91,.58]:post(side*.631,.36,z,1.144,.029,milk)
            box((0,1.53,-.154),(1.45,.063,1.72),'47aeb6')
            crate((0,.277,-.177),blue)
            lifering((.79,.64,-.61),X,.19)
            post(-.462,.412,-1.65,1.66,.024,ink)
        else:
            # Separate sill, corner posts, transoms and lintels, never a sealed cube.
            for s in [-1,1]:
                box((s*.623,.613,.02),(.072,.68,1.437),white,5)
                for z in [-.659,.12,.708]:
                    box((s*.622,1.314,z),(.061,.8,.065),milk)
                box((s*.62,1.627,.022),(.084,.126,1.439),white)
                for z,d in [(-.279,.69),(.408,.518)]:
                    box((s*.626,.978,z),(.069,.049,d),ink)
                    glass((s*.627,1.277,z),(.009,.54,d))
                lifering((s*.7,.884,-.13),X,.208)
                post(s*.476,1.75,.397,.38,.021,steel)
                rod((s*.477,2.132,.399),(s*.19,2.132,.399),.019,steel)
            box((0,.635,.712),(1.28,.722,.057),white)
            for x in [-.303,.303]:
                glass((x,1.294,.715),(.572,.576,.01))
                rod((x-.16,1.017,.727),(x+.086,1.39,.727),.012,ink)
            box((0,1.307,.717),(.049,.74,.052),ink)
            box((.419,.655,-.673),(.413,.749,.061),milk)
            glass((.426,1.31,-.679),(.354,.538,.008))
            box((.214,.986,-.676),(.053,1.393,.07),ink)
            box((-.538,1,-.676),(.156,1.355,.064),white)
            box((0,1.642,-.677),(1.36,.13,.086),white)
            box((0,1.722,0),(1.52,.101,1.698),trim,5)
            box((0,1.664,0),(1.432,.031,1.604),milk,8)
            helm()
            with place(mode='rays'):
                for x in [-.26,.24]:face([(x-.1,1.58,.696),(x+.12,1.58,.696),(x+.34,.4,-.54),(x-.01,.4,-.54)],light,19)
            for s in [-1,1]:
                post(s*.753,.427,-1.874,1.248,.022,steel)
                rod((s*.753,1.677,-1.874),(s*.753,1.677,-.571),.026,milk)
                rails((s*.865,.472,-1.95),(s*.865,.472,-.846),.27,3)
            rod((-.77,1.67,-1.864),(.77,1.67,-1.864),.023,milk)
            if index==2:box((0,1.696,-1.272),(1.573,.053,1.281),'ffc359')
            post(0,1.771,.22,1.152,.041,white)
            post(.46,1.766,.4,1.438,.01,ink)
            post(-.39,1.769,.27,.971,.014,ink)
            ball((-.285,1.913,-.237),(.218,.164,.218),white)
            box((0,2.515,.22),(.737,.089,.114),milk)
            post(0,2.923,.22,.104,.042,orange,6)
            flag((0,2.827,.218),orange if index==1 else mint,.58,.346)
            for j in range(2):crate((-.27,.29+j*.306,-1.57),white if j else blue,.643,.447,.29)
            box((.503,.49,-1.61),(.369,.402,.67),trim)
            sign((0,.36,-L/2-.008),(-.889,0,0),(0,.207,0),14+index)
        # A soft waterline skirting each hull.
        with place(mode='foam'):
            for s in [-1,1]:
                for j in range(28):
                    q=R(-.46,.464)
                    x=s*(B*.463*(1-max(0,q-.14)**2*5)+R(.01,.16))
                    ball((x,.039,q*L),(R(.025,.078),.011,R(.047,.14)),milk,20,5,3)
def flag(p,c,length=.67,h=.42):
    with place(p):
        for i in range(9):
            a=i/9;b=(i+1)/9
            face([(a*length,-h,0),(b*length,-h,0),(b*length,0,0),(a*length,0,0)],c,12,w=[a,b,b,a])

def roof(w,d,h,rise,c,tiles=True):
    for side in [-1,1]:
        span=sqrt(rise**2+(d/2)**2)
        with place((0,h+rise/2,side*d/4),x=side*atan2(rise,d/2)):
            box(O,(w,.124,span),c)
            box((0,.012,side*span/2),(w,.157,.081),milk)
            for i in range(int(w/.174)):
                x=-w/2+.083+i*.174
                rod((x,.064,-span*.506),(x,.064,span*.506),.035,tint(c,R(1.08,1.25)),0,5,caps=False)
            if tiles:
                for i in range(int(span/.222)):
                    box((0,.065,-span/2+i*.222),(w,.034,.023),tint(c,.71))
    rod((-w/2,h+rise+.085,0),(w/2,h+rise+.085,0),.095,tint(c,1.22))
    for side in [-1,1]:
        face([(side*(w/2-.21),h,-d/2),(side*(w/2-.21),h,d/2),(side*(w/2-.21),h+rise,0)],cement,n=(side,0,0))
def home(x,y,z,w,d,h,c):
    with place((x,y,z),pi*.21):
        box((0,h/2,0),(w,h,d),pick(['f7edd1','e6dbba','fff5e4']))
        box((0,.13,0),(w+.03,.26,d+.03),shade,2)
        for i in [-1,1]:
            for j in [-1,1]:box((i*w/2,h/2,j*d/2),(.064,h,.064),wood)
        for side in range(4):
            with place(y=side*pi/2):
                depth=d if side%2==0 else w
                box((0,h*.57,depth/2),(.842,.58,.059),ink)
                for s in [-1,1]:
                    box((s*.198,h*.57,depth/2+.027),(.355,.465,.028),'8ec2cb')
                box((0,h*.57+.35,depth/2+.074),(1.009,.068,.276),c)
                box((0,h*.57-.286,depth/2+.038),(.971,.063,.092),wood)
        roof(w+.42,d+.41,h,.642,c)
        post(.57,h+.45,.05,1.102,.019,steel)
        for i in range(3):rod((.357,h+1.25+i*.11,.047),(.769,h+1.25+i*.11,.047),.016,steel)
def hill():
    with place(name='hill'):
        for i in range(22):
            a=R(-8.96,-5.66);z=R(-8.87,-5.86)
            ball((a,1.31,z),(R(.78,1.28),R(.78,1.156),R(.71,1.14)),pick(['749851','83a84b','718b58']),0,8,5)
        home(-7.89,2.261,-8.11,2.11,1.8,1.651,'456782')
        home(-5.858,2.188,-8.62,1.695,1.491,1.282,'bd6042')
        home(-7.307,2.076,-5.983,1.918,1.552,1.294,'47757a')
        for i in range(14):
            box((-5.37-.156*i,1.024+i*.066,-4.92-.049*i),(.18,.128,.84),cement,1)
        for i in range(30):
            x=R(-9.36,-4.88);z=R(-9.33,-5.33)
            if (-8.91<x<-5 and z< -7.39) or (-8.38<x<-6.1 and z> -7.3):continue
            tree(x,1.51,z,R(.92,1.88))
        for x,z in [(-9.15,-5.23),(-9.22,-5.04),(-9.12,5.91),(-5.032,-6.17),(-4.95,-7.28),(-8.97,6.64),(-9.14,8.89)]:
            tree(x,1,z,R(1.95,2.91)*(.61 if x>-6 else 1))
def tree(x,y,z,h):
    rod((x,y,z),(x,y+h*.9,z),.11,'694f42',3,7,.047)
    for i in range(13):
        a=i*2.4
        r=R(.14,.38)*h
        p=(x+cos(a)*r*.72,y+h*R(.65,1.13),z+sin(a)*r*.72)
        size=h*R(.182,.276)
        color=pick(['619f46','71b54d','429857','418453','8cbc47','a4bf43','499858'])
        ball(p,(size,size*R(.86,1.35),size),color,4,7,5)
        for j in range(9):
            q=add(p,(R(-size,size),R(-.12,size),R(-size,size)))
            face([q,add(q,(.108,.088,.052)),add(q,(-.028,.162,.121))],tint(color,R(1,1.28)),4,n=(0,1,0))

def building(warehouse):
    w=4.44 if warehouse else 3.45
    h=2.74 if warehouse else 2.211
    d=2.77
    wall='e3e1ce' if warehouse else 'fff1d3'
    edge='3e7e85' if warehouse else '558da0'
    box((0,.044,0),(w,.088,d),'99aaa9' if warehouse else 'deb584',1 if warehouse else 3)
    box((0,h/2,-d/2),(w,h,.094),wall)
    for s in [-1,1]:
        box((s*w/2,.83,0),(.095,1.66,d),wall)
        box((s*w/2,h-.154,0),(.095,.31,d),wall)
        for z in [-1.206,.0,1.206]:
            box((s*w/2,h/2,z),(.113,h,.242),edge)
        glass((s*w/2,(1.66+h-.31)/2,0),(.015,h-1.966,d-.21))
        for z in [-1.36,1.36]:box((s*w/2,h/2,z),(.163,h,.163),edge)
        for z in [-1.401,1.401]:box((s*(w/2-.161),h*.51,z),(.394,h,.11),wall)
    for j in range(6):
        x=j*w/5-w/2
        box((x,h-.086,0),(.081,.151,d),wood,3)
    box((0,h-.015,0),(w,.047,d),milk,8)
    roof(w+.59,d+.55,h,.59 if warehouse else .482,edge,False)
    box((0,h-.157,1.435),(w,.37,.16),edge)
    for s in [-1,1]:
        box((s*(w/2-.342),h/2,1.459),(.096,h,.118),ink)
        post(s*(w/2+.127),.09,1.49,h,.052,steel)
    if warehouse:
        for i in range(9):
            box((0,1.623+i*.113,1.382),(w-.7,.102,.08),tint('9fb0ad',R(.97,1.06)))
        box((0,1.552,1.413),(w-.635,.088,.133),ink)
        sign((0,2.475,1.524),(2.546,0,0),(0,.539,0),0)
        for i in range(3):
            for j in range(3-i):
                crate((-1.59+i*.708,.095+j*.332,.354-i*.485),white if j%2==0 else blue,.654,.464,.314)
        box((1.238,.552,-.679),(1.39,.89,.856),milk)
        box((1.238,1.007,-.679),(1.442,.089,.878),'9dd6d9')
        box((1.238,.89,-.232),(.441,.066,.091),steel)
        sign((1.24,.618,-.237),(.436,0,0),(0,.212,0),18)
        box((.896,.155,.643),(.636,.135,.59),sea)
        post(.89,.215,.419,.751,.049,steel)
        rod((.89,.899,.37),(.89,.899,.554),.222,sea)
        rod((.89,.899,.549),(.89,.899,.561),.194,milk)
        rod((.89,.899,.573),(.791,1.012,.573),.014,red)
        for j in range(12):
            a=tau*j/12
            rod((.89+.163*cos(a),.899+.163*sin(a),.567),(.89+.14*cos(a),.899+.14*sin(a),.567),.008,ink)
        box((-.205,1.347,-1.285),(2.06,1.215,.066),wood)
        sign((-.205,1.347,-1.241),(1.982,0,0),(0,1.122,0),2)
        for j in range(2):
            x=-1.683+j*.212
            post(x,1.082,-1.132,.456,.092,gold)
            box((x,1.09,-1.066),(.184,.15,.299),gold)
            hoop((x,1.543,-1.138),X,.068,.018,steel)
        for i in range(37):
            with place((R(-.618,.23),.137,R(-.662,.831)),R(0,4),R(0,1)):
                box(O,(.087,.092,.109),pick(['bbf1f4','dcffff','9fd5df']))
        with place(mode='rays'):
            for j in range(3):
                x=2.17
                face([(x,2.33,-1+j*.673),(x,2.33,-.59+j*.673),(-.4,.12,.074+j*.673),(-.4,.12,-.63+j*.673)],light,19)
    else:
        for x in [-1.314,-.54,.49,1.309]:box((x,1,1.431),(.064,2.006,.086),edge)
        for x in [-.92,.914]:glass((x,1.027,1.432),(.741,1.863,.014))
        sign((0,2.055,1.533),(1.657,0,0),(0,.372,0),1)
        for i in range(5):
            box((-.55,.502,-.87+i*.089),(1.673,.083,.082),tan,3)
            box((-.55,.628+i*.083,-.91),(1.673,.079,.071),wood,3)
        for x in [-1.232,.114]:box((x,.287,-.731),(.094,.41,.378),ink)
        sign((-.628,1.416,-1.32),(1.25,0,0),(0,.746,0),3)
        with place((.809,1.612,-1.289),z=-.129):
            rod(O,(0,0,.047),.278,'a76341',0,32)
            rod((0,0,.047),(0,0,.062),.243,milk,0,32)
            for i in range(12):
                a=tau*i/12
                rod((.21*sin(a),.21*cos(a),.068),(.185*sin(a),.185*cos(a),.068),.009,ink)
            rod((0,0,.074),(.17,.082,.074),.011,ink)
            rod((0,0,.074),(-.08,.112,.074),.014,ink)
        box((.983,.391,-.774),(.927,.598,.665),wood,3)
        box((.78,.865,-.715),(.419,.348,.228),'db9159')
        sign((.78,.865,-.599),(.396,0,0),(0,.27,0),10)
        rod((.678,1.019,-.729),(.577,1.281,-.729),.008,ink)
        post(1.188,.69,-.69,.397,.11,white)
        post(1.188,1.085,-.69,.088,.089,sea)
        hoop((1.289,.928,-.69),Z,.096,.017,ink)
        pot((1.23,.09,.67),1.35)
        pot((-1.394,.09,.317),1.05)
    for j in [-1,1]:
        z=.465*j
        rod((0,h,z),(0,h-.266,z),.01,ink)
        post(0,h-.302,z,.066,.184,light,6)
def booth():
    with place((-7.77,1.013,2.26),pi/2):building(True)
    with place((-7.77,1.013,-1.978),pi/2):building(False)
    with place((-7.678,1.01,5.446),.53):
        box((0,1.077,0),(1.223,2.154,.766),'cb3e32',5)
        box((0,1.59,.39),(1.105,.794,.041),'b4f2f6',6)
        for i in range(3):
            y=1.309+i*.263
            box((0,y-.055,.457),(1.093,.058,.164),milk)
            for j in range(8):
                x=j*.131-.46
                post(x,y,.462,.156,.044,pick([mint,red,gold,blue,white]),0,7)
                post(x,y+.147,.462,.018,.042,white,6,7)
        sign((-.118,.915,.396),(.764,0,0),(0,.295,0),11)
        box((.411,.921,.412),(.211,.34,.055),ink)
        box((.411,1,.446),(.112,.049,.027),light,6)
        box((0,.419,.401),(.871,.254,.038),dark)
        with place((0,2.409,.318),x=.163):
            for i in range(13):box((i*.13-.78,0,0),(.127,.058,1.399),rust if i%3==0 else steel,5)
        for i in [-.757,.757]:post(i,0,-.065,2.419,.038,steel)
    for i in range(3):
        for j in range(1+i):
            crate((-5.733,1.019+j*.363,3.441+.615*i),blue if (i+j)%2==1 else white)
    with place((-6.146,1.023,4.367),z=-.185):
        post(0,0,0,1.947,.026,tan)
        hoop((0,2.228,0),Z,.32,.029,sea)
        for j in range(10):
            a=tau*j/10
            sag((.32*cos(a),2.228+.32*sin(a),0),(.152,1.94,.26),.134,.008,'9bcac3')
    for j in range(3):
        with place((-5.197+j*.427,1.011,4.537)):
            post(0,0,0,.361,.142,[red,white,sea][j],0,14,.182)
            post(0,.359,0,.009,.162,navy)
            hoop((0,.346,0),Z,.172,.014,steel)

def promenade():
    for x in [-3.35,-.56,1.96,3.48,6.29,8.52]:
        with place((x,1.012,5.47)):
            post(0,0,0,.073,.23,dark)
            post(0,.07,0,.358,.123,dark,0,14,.153)
            post(0,.416,0,.086,.189,ink,0,14)
            for j in range(4):hoop((0,.12+.068*j,0),Y,.152,.033,orange if x<0 else tan,10)
            if x in [-3.35,6.29]:
                rope([(.14,.31,0),(.21,.263,-.27),(.26,.24,-.61),(.28,.1,-.77),(.33,-.5,-.78),(.44,-1.5,-.63)],.04,tan,10)
            if x!=8.52:
                rope([(.47+(.115+.004*i)*cos(i*.31),.044+i*.00024,.419+(.165+.006*i)*sin(i*.31)) for i in range(61)],.031,tan,10)
    lamps=[(-9.41,6.21),(-2.37,5.84),(5.92,5.81)]
    for i,(x,z) in enumerate(lamps):
        post(x,1,z,.67,.148,steel)
        post(x,1.07,z,4.34,.082,ink,0,10,.051)
        post(x,5.41,z,.174,.086,gold)
        rod((x-.417,5.16,z),(x+.454,5.16,z),.041,ink)
        for s in [-.36,.36]:post(x+s,5.18,z,.142,.051,milk)
        rope([(x,4.21,z),(x,4.529,z),(x+.16,4.71,z),(x+.42,4.71,z),(x+.63,4.56,z),(x+.63,4.326,z)],.041,steel)
        post(x+.63,4.261,z,.176,.312,sea,0,20,.112)
        ball((x+.63,4.235,z),(.182,.121,.182),light,6)
        hoop((x+.63,4.235,z),Y,.312,.027,ink)
        for j in range(6):droplet((x+.63+.304*cos(j),4.21,z+.314*sin(j)),.015)
        if i:
            a,b=lamps[i-1]
            for s in [-.36,.36]:sag((a+s,5.27,b),(x+s,5.27,z),.535+s*.18,.012,ink)
    sag((-9.41,5.28,6.21),(-9.75,4.86,-5.46),.941,.016,ink)
    for j in range(2):
        with place((-.31+j*1.365,1.034,7.465-j*.22),.13+j*.157):
            L=1.13-j*.14
            for y,h,c in [(.146,.22,'a9b6c2'),(.3,.077,'cfdae1'),(.252,.021,ink),(.343,.015,white)]:
                box((0,y,0),(L,h,.414),c)
            for s in [-1,1]:
                box((s*L*.404,.192,0),(.039,.32,.427),milk)
                box((s*L*.306,.24,.219),(.074,.102,.027),steel)
                box((s*L*.306,.251,.237),(.061,.046,.011),light,6)
                for k in [-1,1]:
                    post(s*L*.47,.011,k*.179,.339,.043,steel)
                    ball((s*L*.47,.34,k*.179),.044,'f8f2d9')
            rope([(-.127,.166,.212),(-.126,.166,.317),(.126,.166,.317),(.126,.166,.212)],.027,dark)
            sign((.11,.354,.024),(.38,0,0),(0,0,-.167),20+j)
    with place((1.444,1.345,5.72),-.92,x=1.13):
        post(0,-.26,0,1.21,.014,steel)
        rope([(0,-.24,0),(0,-.36,0),(.043,-.423,0),(.108,-.426,0),(.16,-.363,0),(.16,-.31,0)],.025,orange)
        def rib(i,f):return (.831*f*cos(i*tau/10),.837-.47*f*f,.831*f*sin(i*tau/10))
        for i in range(10):
            rope([rib(i,j/8) for j in range(9)],.008,steel)
            rod((0,.258,0),rib(i,.62),.009,milk)
            sag(rib(i,1),rib(i+1,1),.038,.014,'7bcddd')
            droplet(rib(i,1),.021)
            for k in range(9):
                droplet(add(rib(i+R(.1,.88),R(.22,1)),(0,.012,0)),R(.006,.016))
            with place(mode='glass'):
                for j in range(8):
                    face([rib(i,j/8),rib(i+1,j/8),rib(i+1,(j+1)/8),rib(i,(j+1)/8)],'9ae9ec',16)
    with place((-3.84,1.013,7.736),.31):
        for x in [-.894,.894]:post(x,0,0,1.734,.063,wood)
        box((0,1.215,0),(2.115,.884,.09),'995734',3)
        sign((0,1.211,.051),(2.046,0,0),(0,.809,0),19)
    with place((-7.157,1.016,7.86),.22):
        for x in [-1.84,1.84]:
            post(x,0,0,2.72,.051,steel)
            rod((x,0,.464),(x,1.417,0),.044,rust)
        rod((-1.84,2.5,0),(1.84,2.5,0),.044,steel)
        for j in range(30):
            x=-1.79+j*.122
            rope([(x,2.487-i*.199,.146*sin(.34*i+x)+.17*sin(.39*i)) for i in range(11)],.01,sea,13,4)
        for i in range(11):
            rope([(-1.79+j*.122,2.487-i*.199,.146*sin(.34*i-1.79+j*.122)+.17*sin(.39*i)) for j in range(30)],.01,sea,13,4)
        sag((-1.83,2.45,.433),(1.83,2.45,.433),.618,.017,tan,13)
        for j in range(18):ball((-1.79+j*.211,1.839+.592*(j/8.5-1)**2,.433),(.094,.079,.081),orange if j%3 else milk,13)
        post(-1.84,2.711,0,1.424,.025,ink)
        for i in range(7):
            rod((-1.84+i*.218,4.043-.069*i,0),(-1.84+(i+1)*.218,3.974-.069*i,0),.243-i*.023,orange if i%2==0 else white,12,12,.22-i*.023,False)
    for x in [-2.6,3.36,8.78]:
        for i in range(5):box((x+i*.224,1.013,9.536),(.145,.009,.296),milk)
    for x in [-1,2.6,5.08]:
        box((x,1.014,9.851),(1.713,.015,.061),gold)
    for i in range(5):crate((-6.3+i*.912,1.017,9.014),white if i%2 else blue)
    with place((4.796,1.019,6.281),-.36):
        post(0,0,0,.143,.371,steel)
        post(0,.136,0,1.536,.121,rust,5)
        rod((0,1.103,0),(0,2.276,-1.986),.082,gold,5)
        rod((0,.64,0),(0,1.91,-1.376),.046,rust)
        rod((-.294,.87,.073),(.294,.87,.073),.175,tan,10)
        for x in [-.231,.231]:hoop((x,.87,.073),X,.214,.045,ink)
        rod((.29,.87,.073),(.29,1.124,.226),.033,steel)
        rod((.29,1.124,.226),(.52,1.124,.226),.046,wood)
        hoop((0,2.263,-1.986),X,.15,.047,ink)
        rope([(0,.87,.253),(0,1.68,.094),(0,2.451,-2),(0,2.331,-2.171),(0,1.291,-2.171)],.021,dark)
        hoop((0,1.214,-2.171),Z,.1,.022,rust)
    with place((7.893,2.118,7.122),.257):
        for z in [-1.283,.35]:
            box((0,-.49,z),(1.884,.144,.146),wood)
            for s in [-1,1]:box((s*.609,-.817,z),(.116,.627,.145),tan)
        with place(x=pi):hull(3.631,1.74,wood,wood,True)
        for i in [-1,1]:rod((i*.474,.132,-1.382),(i*.47,.134,.774),.039,tan)
        rod((0,.287,-1.623),(0,.287,1.38),.043,'965138')
    for j in range(5):
        with place(name='float'+str(j)):
            ball(O,(.191,.252,.191),orange if j%2 else gold)
            post(0,.035,0,.085,.199,milk)
            hoop((0,.271,0),Z,.052,.016,ink)
            sign((0,.087,.201),(.174,0,0),(0,.099,0),22+j)

def friends():
    for j in range(6):
        with place(name='bird'+str(j)):
            ball(O,(.089,.093,.213),white)
            ball((0,.093,.144),.085,milk)
            rod((0,.087,.204),(0,.074,.328),.038,gold,0,7,.005)
            for s in [-1,1]:
                ball((s*.073,.106,.164),.014,dark)
                rod((s*.048,-.047,0),(s*.048,-.151,.018),.013,orange)
                ball((s*.048,-.146,.039),(.029,.011,.054),gold)
                with place(name='wing'+str(j*2+(s+1)//2)):
                    face([(0,0,.093),(s*.33,.11,.071),(s*.36,.067,-.113),(0,0,-.167)],'daebef')
                    face([(s*.33,.11,.071),(s*.49,.04,-.021),(s*.36,.067,-.113)],white)
                    face([(s*.47,.045,-.014),(s*.645,-.05,-.239),(s*.335,.083,-.113)],ink)
    ginger='eb913f'
    with place(name='cat'):
        ball((0,.209,0),(.142,.151,.302),ginger)
        ball((0,.18,.125),(.127,.121,.202),milk)
        rope([(0,.201,-.167),(0,.195,-.317),(.128,.19,-.419),(.241,.29,-.462),(.247,.379,-.483),(.181,.426,-.471)],.039,lambda j:milk if j>3 else ginger)
        for j in range(4):
            with place(name='paw'+str(j)):
                post(0,-.125,0,.156,.046,ginger)
                ball((0,-.134,.021),(.056,.049,.077),milk)
    with place(name='face'):
        ball(O,(.176,.156,.148),ginger,0,14,10)
        for s in [-1,1]:
            rod((s*.098,.079,0),(s*.149,.247,.02),.092,ginger,0,6,.009)
            face([(s*.049,.115,.075),(s*.146,.221,.038),(s*.151,.119,.072)],'f5a482')
            ball((s*.072,.026,.131),(.026,.037,.021),ink)
            ball((s*.065,.043,.151),.009,white,6)
            ball((s*.046,-.038,.129),(.055,.048,.042),milk)
            for j in range(3):rod((s*.071,-.044,.159),(s*.246,-.071+j*.041,.136),.004,milk,0,4)
            for j in range(3):rod((s*(.009+j*.034),.131,.066),(s*(.011+j*.031),.073,.142-j*.007),.011,'a84b27')
        ball((0,-.024,.166),.023,'b25344')
        hoop((0,-.126,0),Y,.114,.022,red)
        ball((0,-.149,.099),.034,gold)
    for j in range(3):
        with place(name='school'+str(j)):
            for k in range(7):
                with place((R(-.303,.303),R(-.243,.243),R(-.63,.63)),R(-.27,.27)):
                    ball(O,(.04,.064,.178),pick([mint,blue,'b7ebe2',gold]),0,7,4)
                    face([(0,-.073,-.257),(0,.073,-.257),(0,0,-.113)],sea)
                    ball((.037,.021,.083),.014,ink)
    with place(name='far'):
        hull(2,.718)
        box((0,.627,0),(.54,.35,.564),white)
        box((0,.687,0),(.556,.173,.579),navy)
        box((0,.818,0),(.64,.041,.69),orange)
        post(0,.832,0,.463,.021,ink)
    with place(mode='rain'):
        for x,y,z in [(-8.46,4.21,6.21),(-1.426,4.21,5.84),(6.864,4.21,5.81),(1.94,1.52,5.42)]:
            panel((x,y,z),(.034,0,-.024),(0,.065,0),light,23,w=R(0,1))
        for b in [0,1,2]:
            with place(name='boat'+str(b)):
                panel((.904,.49,.283),(.028,0,-.02),(0,.057,0),light,23,w=R(0,1))
    with place(mode='rain'):
        for i in range(2080):
            p=R(-9.91,9.91),R(0,10),R(-9.91,9.91)
            panel(p,(.009,0,-.005),(.037,R(.122,.218),.017),light,21,w=R(0,1))
    with place(mode='rainbow'):
        for i in range(64):
            def arc(k,r):return (4.96+cos(k*pi/64)*r,sin(k*pi/64)*r,-6.3)
            for j,c in enumerate(['a596df','77bff5','8be6ae','fff8af','ff9e87']):
                a=4.131+j*.079
                face([arc(i,a),arc(i+1,a),arc(i+1,a+.082),arc(i,a+.082)],c,22)
    with place(mode='foam'):
        for i in range(154):
            x,z=pick([(1.95,-7.46),(-2.42,-8.82),(9.2,-8.2)])
            ball((x+R(-1,1),.043,z+R(-.85,.85)),(R(.028,.155),.022,R(.046,.126)),white,20,5,3)

if __name__=='__main__':
    quay()
    pier()
    hill()
    booth()
    promenade()
    fishing(0,4.25,1.58,sea)
    fishing(1,5.05,1.87,navy)
    fishing(2,5.14,1.94,red)
    friends()
    for j,(a,b) in enumerate([((-3.35,1.321,5.47),(-3.167,.561,3.271)),((-.56,1.32,5.47),(-.76,.541,1.73)),((3.48,1.321,5.47),(4.059,.54,3.692))]):
        with place(name='line'+str(j)):
            sag(a,b,.442,.035,tan,25+j)
    with place(mode='pools',name='inside'):
        ball((-7.516,0,2.359),(.641,.003,.685),sea,0,23,4)
    with place(mode='sky'):ball(O,140,white,24,40,24)
    write()
