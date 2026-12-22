"""Original procedural bark, botanical cutouts and tangent-space relief for Blender/Godot."""
from math import pi, sin, cos, tau, sqrt
from random import Random
from pathlib import Path
import sys
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parent))

import numpy as np
from materials import png, DEST, noise, u, v, SPAN, SIDE, BORDER, CELL

BARK, BOUGH, BRUSH, UPRIGHT, CASCADE, WISP, TWIG, BLOSSOM = range(8)
SCRUB, REED, POPPY, PLUME, SPRUCE, SPIRE, CURTAIN, ORCHARD = range(8,16)
BASE=(101,77,46)
GREEN=(117,153,51)
NEEDLE=(60,106,74)
GOLD=(169,184,68)
WILLOW=(144,178,56)
APPLE=(104,144,48)
HEATHER=(132,159,65)
STRAW=(217,181,103)


def along(a,dx,dy):
    return (a[0]+dx,a[1]+dy)


def blend(a,b,t):
    return (a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t)


def tone(c,v):
    return tuple(x*v for x in c)


class Garden:
    def __init__(self,kind):
        self.kind=kind
        self.rng=Random(6051+kind*157)
        self.mask=np.zeros((SIDE,SIDE,4),dtype='f')
        self.bump=np.zeros((SIDE,SIDE),dtype='f')
        self.branches=np.zeros((SIDE,SIDE),dtype='f')
        self.branch=True

    def stroke(self,a,b,rad,c,end=None,leaf=False,vein=True):
        # Local distance to a tapered branch or a pointed leaf. All coordinates
        # are in the atlas cell. V runs from the branch attachment towards its tip.
        margin=rad+.004
        sx=max(0,int((min(a[0],b[0])-margin)*SIDE))
        ex=min(SIDE,int((max(a[0],b[0])+margin)*SIDE)+2)
        sy=max(0,int((1.-max(a[1],b[1])-margin)*SIDE))
        ey=min(SIDE,int((1.-min(a[1],b[1])+margin)*SIDE)+2)
        if sx>=ex or sy>=ey: return
        area=np.s_[sy:ey,sx:ex]
        dx,dy=b[0]-a[0],b[1]-a[1]
        length=sqrt(dx*dx+dy*dy)
        if length<.000001: return
        x=u[area]-a[0]
        y=v[area]-a[1]
        t=(x*dx+y*dy)/(length*length)
        perp=(x*dy-y*dx)/length
        if leaf:
            shape=np.maximum(0.,t*(1.-t)*4.)
            perp=perp+.187*shape*rad
            radius=rad*shape**.714*(.854+.292*t)
            if rad>.014:
                radius*=1.+.046*np.sin(45.9*t)
        else:
            radius=rad if end is None else rad+(end-rad)*np.clip(t,0.,1.)
        inside=np.minimum((radius-np.abs(perp)),np.minimum(t,1.-t)*length)
        alpha=np.clip(.63+inside*SIDE,0.,1.)
        if not leaf and self.branch and (end is not None or self.kind>=SPIRE):
            # Save the branch even where the summer pass will cover it in leaves.
            bark=np.clip(.57+(inside+.00121)*SIDE,0.,1.)
            np.maximum(self.branches[area],bark,out=self.branches[area])
        patch=self.mask[area]
        full=alpha+patch[:,:,3]*(1.-alpha)
        amount=alpha/np.maximum(.0001,full)
        side=perp/rad
        shade=.914+.266*t-.129*side*side+.066*side
        if leaf and vein and rad>.007:
            shade+=.146*np.exp(-abs(side)*11.)
            shade+=np.sin(t*33.-abs(side)*5.)*.025
        for channel in range(3):
            patch[:,:,channel]+=amount*(c[channel]*shade-patch[:,:,channel])
        patch[:,:,3]=full
        height=(.127+.351*(1.-np.abs(side))+.223*t) if leaf else (.16+.47*(1.-side**2))
        self.bump[area]+=amount*(height-self.bump[area])

    def blade(self,origin,direction,length,width,c):
        end=along(origin,cos(direction)*length,sin(direction)*length)
        self.stroke(origin,end,width,c,leaf=True)
        return end

    def petals(self,center,r,c):
        x,y=center
        for i in range(5):
            a=tau*i/5.+x*8.
            self.blade(center,a,r,self.rng.uniform(.26,.49)*r,tone(c,self.rng.uniform(.769,1.214)))
        self.stroke((x,y-r*.132),(x,y+r*.169),.182*r,(253,189,49))

    def twig(self,a,b,r,style,flowers=False,scale=1.):
        rnd=self.rng
        c=HEATHER if style==SCRUB else (GOLD if style==UPRIGHT else APPLE)
        self.stroke(a,b,r,BASE,end=r*.367)
        count=rnd.randint(8,14)
        for i in range(count):
            root=blend(a,b,(i+.187)/count)
            s=1. if i%2 else -1.
            size=scale*rnd.uniform(.059,.127)
            if style==UPRIGHT:
                ang=pi*.5+s*rnd.uniform(.289,1.321)
                width=rnd.uniform(.021,.038)
            else:
                ang=pi*.5+s*rnd.uniform(.517,2.039)
                width=rnd.uniform(.023,.036)
            tip=self.blade(root,ang,size,width*scale,tone(c,rnd.uniform(.496,1.051)+root[1]*.227))
            if flowers and rnd.random()<.31: self.petals(tip,.036*scale,(255,216,219))
        if flowers and rnd.random()<.76: self.petals(b,rnd.uniform(.032,.057)*scale,(255,223,228))

    def deciduous(self):
        rnd=self.rng
        flowers=self.kind==BLOSSOM
        kind=self.kind
        straight=kind==UPRIGHT
        pos=(.506,.0)
        main=[pos]
        for i in range(7):
            p=(pos[0]+rnd.uniform(-.046,.047),pos[1]+.125)
            self.stroke(pos,p,.015-i*.00135,tone(BASE,.926+i*.041),end=.014-i*.00136)
            main.append(p)
            pos=p
        for i in range(17):
            self.branch=(i%3==0)
            t=i/17.
            base=blend(main[1+int(t*5)],main[2+int(t*5)],(t*5)%1.)
            side=1. if i%2 else -1.
            span=rnd.uniform(.26,.37)*(1.-.36*t)
            if not straight: span*=.821+.316*sin(t*pi)
            joint=along(base,span*side*.61,rnd.uniform(.044,.142))
            tip=(max(.106,min(.894,base[0]+side*span)),min(.884,joint[1]+rnd.uniform(.043,.213)))
            self.stroke(base,joint,.008,BASE,end=.005)
            for j in range(2):
                s=blend(base,joint,.32+.388*j)
                high=rnd.uniform(.027,.178) if straight or j else rnd.uniform(-.097,.052)
                self.twig(s,along(s,.115*side,min(.93-s[1],high)),.004,kind,flowers,rnd.uniform(.676,1.024))
            self.twig(joint,tip,.005,kind,flowers,1.071)
        self.branch=True
        self.twig(main[-2],(.493,.918),.006,kind,flowers)


    def tassel(self,a,b,hue,w=.01):
        rnd=self.rng
        self.stroke(a,b,.0033,BASE,end=.0017)
        for j in range(22):
            t=(j+.5)/22.
            side=1 if j%2 else -1
            start=blend(a,b,t)
            self.blade(start,pi*.5+side*rnd.uniform(.296,.849),
                       rnd.uniform(.067,.131)*(1.-.292*t),w*rnd.uniform(.605,1.183),
                       tone(hue,rnd.uniform(.682,1.271)))

    def willow(self):
        rnd=self.rng
        count=14 if self.kind==CASCADE else 8
        for j in range(count):
            self.branch=(j%4==0 or j==5)
            t=((j*5)%count-rnd.uniform(.05,.86))/count
            start=(.5+(t-.5)*.392,rnd.uniform(-.052,.126))
            end=(.113+t*.811,rnd.uniform(.614,.925))
            ctrl=(.5*(start[0]+end[0])+rnd.uniform(-.132,.111),end[1]*.53)
            base=tone(WILLOW,rnd.uniform(.614,1.127))
            self.stroke((.51,0.),start,.007,BASE,end=.0033)
            self.tassel(start,ctrl,tone(base,.727),.0127)
            self.tassel(ctrl,end,tone(base,1.137),.0114)
            self.branch=False
            self.tassel(blend(start,ctrl,.74),blend(ctrl,end,.684),base,.0121)

    def needles(self,a,b,hue,s=1.):
        rnd=self.rng
        self.stroke(a,b,.0031*s,tone(BASE,.714),end=.0016)
        dx=b[0]-a[0]
        dy=b[1]-a[1]
        axis=pi*.5-np.arctan2(dx,dy)
        for i in range(29):
            k=i/29.
            side=1 if i%2 else -1
            start=blend(a,b,k)
            length=rnd.uniform(.036,.067)*(1.1-.39*k)*s
            self.blade(start,axis+rnd.uniform(.226,1.224)*side,length,rnd.uniform(.0021,.0053)*s,
                       tone(hue,rnd.uniform(.601,1.273)+k*.153))

    def spruce(self):
        rnd=self.rng
        p=(.487,-.011)
        main=[p]
        c=NEEDLE if self.kind==BOUGH else (88,131,82)
        for i in range(9):
            q=along(p,rnd.uniform(-.023,.024),.102)
            self.stroke(p,q,.014-.001*i,BASE)
            main.append(q)
            p=q
        for i in range(24):
            t=i/24.
            side=1 if i%2 else -1
            root=blend(main[1+int(t*7)],main[2+int(t*7)],t*7%1.)
            dx=rnd.uniform(.341,.434)*(1.-t*.673)*side
            tip=along(root,dx,min(.906-root[1],rnd.uniform(.134,.277)))
            hue=tone(c,rnd.uniform(.741,1.159))
            self.stroke(root,tip,.0086,tone(BASE,.638),end=.0026)
            for j in range(8):
                z=j/8.
                a=blend(root,tip,z)
                b=along(a,dx*.136+rnd.uniform(.044,.091)*side,
                        rnd.uniform(.013,.136)*(1 if j%2 else -.541))
                b=min(.946,max(.062,b[0])),min(.936,max(.05,b[1]))
                self.needles(a,b,tone(hue,rnd.uniform(.714,1.091)+z*.132),rnd.uniform(.91,1.361))
            self.needles(blend(root,tip,.72),tip,hue)
        self.needles(main[-3],(.524,.963),c)

    def bulrush(self):
        # Separate waxy green blades, upright fruit spikes and old bent straw.
        # Gaps remain between shoots when viewed in front of darker water.
        rnd=self.rng
        stalks=[(.248,.149,.78),(.359,.306,.922),(.586,.694,.839),(.681,.824,.734)]
        for start,tip,h in stalks:
            low=(start,.009)
            top=(tip,h)
            self.stroke(low,top,.0095,tone((169,164,65),rnd.uniform(.694,1.134)),end=.0045)
            d=tip-start
            head=along(top,-d*.18,-.128)
            self.stroke(head,top,.019,(125,69,41),end=.015)
            self.stroke(top,along(top,d*.073,.048),.0045,(134,103,61),end=.001)
            self.stroke(along(head,.009,.0),along(top,.006,.0),.004,(194,138,72),end=.001)
        for i in range(32):
            foot=(rnd.uniform(.152,.848),.012)
            angle=(foot[0]-.5)*.56+rnd.uniform(-.128,.128)
            span=rnd.uniform(.373,.81)
            bend=rnd.uniform(.025,.215)*(1. if angle>0. else -1.)
            green=(199,164,82) if i%5==0 else (117,156,55)
            hue=tone(green,rnd.uniform(.375,1.08))
            width=rnd.uniform(.008,.021)
            a=foot
            for j in range(1,7):
                u=j/6.
                x=foot[0]+u*angle*(.61+.27*u)+bend*u*u
                x=min(.973,max(.024,x))
                b=(x,foot[1]+span*u-.66*abs(bend)*u**4)
                w=width*(1.-u**2.54)
                self.stroke(a,b,width*(1.-((j-1)/6.)**2.54)*1.045,
                            tone(hue,.633+.436*u),end=max(.00035,w))
                a=blend(a,b,.928)

    def grass(self):
        rnd=self.rng
        for i in range(85 if self.kind!=POPPY else 48):
            x=rnd.uniform(.128,.871)
            low=(x,.018)
            high=(min(.958,max(.041,x+rnd.uniform(-.279,.279))),rnd.uniform(.357,.814))
            mid=blend(low,high,.491)
            mid=along(mid,(x-high[0])*.337,.047)
            color=tone(GREEN if self.kind!=PLUME else (164,142,49),rnd.uniform(.391,1.151)+high[1]*.117)
            w=rnd.uniform(.005,.018)
            self.stroke(low,mid,w,tone(color,.831),end=w*.69)
            self.stroke(mid,high,w*.74,color,end=.0002)
            if i%4==0 and self.kind==POPPY:
                self.petals(high,rnd.uniform(.038,.061),(203,54,31) if i%3 else (245,207,81))
            if i%3==0 and self.kind==PLUME:
                self.blade(high,pi*.5+(x-high[0])*2.73,rnd.uniform(.046,.151),.011,tone(STRAW,rnd.uniform(.919,1.327)))

    def distant(self):
        # More coherent masses for sub-pixel twigs on the atlas. The bole
        # is drawn into the profile so the final crossed sprays can stand alone.
        rnd=self.rng
        k=self.kind
        hue={SPIRE:GOLD,SPRUCE:NEEDLE,ORCHARD:APPLE,CURTAIN:WILLOW}[k]
        self.stroke((.5,.007),(.5,.871),.032,BASE,end=.006)
        for i in range(132):
            v0=rnd.uniform(.222,.926)
            f=(v0-.221)/.706
            w=.396*(1.-f*.952) if k==SPRUCE else .377*sin(f*pi)**(.54 if k==SPIRE else .235)
            side=1 if i%2 else -1
            dx=w*(1. if i<54 else rnd.random())*side
            tip=(.5+dx,v0)
            foot=(.5,v0+(abs(dx)*.224 if k==SPRUCE else -.131))
            self.stroke(foot,tip,.012,tone(hue,.506))
            for j in range(9):
                p=blend(foot,tip,(j+.5)/9.)
                sat=rnd.uniform(.61,1.095)+.132*f
                col=tone(hue,sat)
                q=along(p,side*rnd.uniform(.034,.111),rnd.uniform(-.106,.035) if k in (CURTAIN,SPRUCE) else rnd.uniform(-.039,.111))
                self.stroke(p,q,rnd.uniform(.017,.057),col,end=.006,leaf=True)
                if k==ORCHARD and rnd.random()<.078: self.petals(q,.021,(244,199,204))

    def build(self):
        if self.kind in (UPRIGHT,TWIG,BLOSSOM,SCRUB): self.deciduous()
        elif self.kind in (CASCADE,WISP): self.willow()
        elif self.kind in (BOUGH,BRUSH): self.spruce()
        elif self.kind in (POPPY,PLUME): self.grass()
        elif self.kind==REED: self.bulrush()
        elif self.kind in (SPIRE,SPRUCE,CURTAIN,ORCHARD): self.distant()
        else:
            loops=noise(u,v,8,4,61)*.013+noise(u,v,27,17,7)*.004
            striae=noise(u+loops,v,39,6,708)
            cracks=np.clip(.616-abs(striae+.446),0.,1.)
            self.bump=noise(u+loops,v,131,22,48)*.167+striae*.323-cracks
            self.mask[:,:,:3]=np.array(BASE)*(.971+.319*self.bump)[:,:,None]
            self.mask[:,:,3]=1.
        dx=(np.roll(self.bump,1,1)-np.roll(self.bump,-1,1))*.421
        dy=(np.roll(self.bump,-1,0)-np.roll(self.bump,1,0))*.421
        n=np.dstack((dx,dy,np.ones_like(dx)))/np.sqrt(dx*dx+dy*dy+1.)[:,:,None]
        rough=.744+.082*noise(u,v,19,28,self.kind+1465)
        # Reconstruct tangent Z in Godot. Keep the detailed twig mask in
        # BC3's separate alpha plane. Avoid all-zero blocks with no colour.
        branch=np.minimum(self.branches,self.mask[:,:,3])
        normal=np.dstack((n[:,:,:2]*127.5+127.5,rough*255.,8.+247.*branch))
        if self.kind in (UPRIGHT,TWIG,BLOSSOM,SCRUB,CASCADE,WISP):
            fraction=branch.mean()/self.mask[:,:,3].mean()
            print("Branch fraction",self.kind,round(float(fraction),4))
            assert .025<fraction<.65
        visible=self.mask[:,:,3].mean()
        assert visible>.128, (self.kind,visible)
        print("Cover",self.kind,round(float(visible),3))
        self.mask[:,:,3]*=255.
        return self.mask,normal


def generate():
    maps=np.zeros((2,SPAN,SPAN,4),dtype=np.uint8)
    for j in range(16):
        x,y=j%4*CELL,j//4*CELL
        for i,cell in enumerate(Garden(j).build()):
            assert np.isfinite(cell).all()
            cell=np.clip(np.rint(cell),0,255).astype(np.uint8)
            maps[i,y:y+CELL,x:x+CELL,:]=np.pad(cell,((BORDER,BORDER),(BORDER,BORDER),(0,0)),mode='reflect' if j else 'wrap')
    for i,title in enumerate(["thicket","veins"]):
        png(DEST/(title+".png"),maps[i])
        print(title,SPAN,"x",SPAN,"RGBA")


if __name__=="__main__": generate()
