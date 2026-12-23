"""River woods, orchards, upland conifers and steppe plants in Blender 5.3."""
from pathlib import Path
from random import Random
from math import sin, cos, tau
import sys

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parent))
from atelier import bpy, Sculpt, Vector, UP, ORIGIN, begin, export, uv, scale_tint, DEST, frame, unit_circle, RIGHT
from grove_maps import (BARK, BOUGH, BRUSH, UPRIGHT, CASCADE, WISP, TWIG, BLOSSOM,
                        SCRUB, REED, POPPY, PLUME, SPRUCE, SPIRE, CURTAIN, ORCHARD)


def direction(angle):
    return Vector((cos(angle),0.,sin(angle)))


def preview():
    mat=begin()
    mat.name="River woods"
    tree=mat.node_tree
    for node in list(tree.nodes):
        if node.type not in ("OUTPUT_MATERIAL","BSDF_PRINCIPLED"): tree.nodes.remove(node)
    bsdf=tree.nodes.get("Principled BSDF")
    def image(title, height):
        n=tree.nodes.new("ShaderNodeTexImage")
        n.location=(-730,height)
        n.image=bpy.data.images.load(str(DEST/(title+".png")),check_existing=True)
        n.image.alpha_mode="CHANNEL_PACKED"
        return n
    leaves=image("thicket",350)
    veins=image("veins",0)
    veins.image.colorspace_settings.name="Non-Color"
    normal=tree.nodes.new("ShaderNodeNormalMap")
    normal.location=(-365,-68)
    link=tree.links.new
    channels=tree.nodes.new("ShaderNodeSeparateColor")
    packed=tree.nodes.new("ShaderNodeCombineColor")
    packed.inputs["Blue"].default_value=1.
    link(veins.outputs["Color"],channels.inputs["Color"])
    for channel in ("Red","Green"):
        link(channels.outputs[channel],packed.inputs[channel])
    link(packed.outputs["Color"],normal.inputs["Color"])
    link(normal.outputs["Normal"],bsdf.inputs["Normal"])
    link(channels.outputs["Blue"],bsdf.inputs["Roughness"])
    link(leaves.outputs["Color"],bsdf.inputs["Base Color"])
    link(leaves.outputs["Alpha"],bsdf.inputs["Alpha"])
    return mat


class Plant(Sculpt):
    def __init__(self,level,seed):
        super().__init__()
        self.level=level
        self.rand=Random(1465+seed).uniform
        self.sheets=[]
        self.flowers=[]

    def spray(self,tile,base,axis,side,width,bow=ORIGIN,fold=0.,tone=1.,divs=None):
        # Fan the sides of a shoot away from its midrib. Fold and sag differ
        # both between species and between the shaded and sunlit whorls.
        columns,rows=divs or ((2,2),(1,1),(1,1))[self.level]
        side=side.normalized()*(.5*width)
        assert axis.cross(side).length>.0001
        grid=[]
        for j in range(rows+1):
            t=j/rows
            mid=base+axis*t+bow*(4.*t*(1.-t))
            line=[]
            for i in range(columns+1):
                k=2.*i/columns-1.
                spread=.067+.933*(1.-(1.-t)**3.) if tile==REED else 1.
                p=mid+side*k*spread-UP*(fold*k*k*(.27+.73*t))
                if tile==REED: p-=axis.cross(side)*(.317*k*k*t)
                line.append((p,uv(tile,(k+1.)*.5,t),scale_tint(tone,.574+.48*t)))
            grid.append(line)
        self.sheets.append(grid)

    def flower(self,centre,stem,radius,turn):
        # A shallow five-petalled cup at a real shoot tip. The alpha channel
        # distinguishes the blossom from its host leaves in the same draw.
        y=stem.normalized()
        side=y.cross(UP).normalized()
        tip=y.cross(side)
        origin=uv(BLOSSOM,.5,.5)
        color=(1.,.793,.85,.625)
        ring=[]
        for i in range(10):
            angle=turn+tau*i/10
            size=.738 if i%2 else 1.
            x,z=cos(angle)*size,sin(angle)*size
            p=centre+radius*(side*x+tip*z+y*(.157+.306*size))
            ring.append((p,uv(BLOSSOM,.5+.45*x,.5+.45*z)))
        self.flowers.append((centre,origin,ring,color))

    def build(self,name,mat,budget):
        start=len(self.faces)
        for grid in self.sheets:
            rows=[[(self.point(p),coord,c) for p,coord,c in row] for row in grid]
            for a,b in zip(rows,rows[1:]):
                for i in range(len(a)-1):
                    ids,coords,colors=zip(a[i],a[i+1],b[i+1],b[i])
                    self.face(ids,coords,1.,smooth=True)
                    self.palette[-4:]=colors
        for centre,origin,ring,color in self.flowers:
            heart=self.point(centre)
            petals=[self.point(pos) for pos,_ in ring]
            for i in range(len(petals)):
                self.face((heart,petals[i-1],petals[i]),(origin,ring[i-1][1],ring[i][1]),color,True)
        self.finish(name,budget,mat,sheets_from=start)

    def far(self,tile,width,height,top,cap):
        for i in range(3):
            axis=direction(i*tau/3.)
            self.spray(tile,-UP*.093,UP*(height+.093)+axis*.087,axis.cross(UP),width)
        # The camera can look nearly vertically down at the crown.
        for i in range(4):
            arm=direction(i*tau/4.+.22)
            self.spray(top,UP*(height*.624),arm*(width*.423)+UP*(height*cap),arm.cross(UP),width*.623)

    def limb(self,path,radii,color,n,steps):
        # A parallel-transport frame follows each stem. Interpolate the
        # centreline through the real fork points, avoiding a kink at the crotch.
        if self.level:
            return self.pipe(path,radii,BARK,color,n)
        points=[]
        widths=[]
        for i in range(len(path)-1):
            start,end=path[i:i+2]
            left=path[max(0,i-1)]
            right=path[min(len(path)-1,i+2)]
            length=(end-start).length
            m0=(end-left).normalized()*length
            m1=(right-start).normalized()*length
            for j in range(steps):
                t=j/steps
                centre=start.lerp(end,t*t*(3.-2.*t))
                points.append(centre+t*(1.-t)*((1.-t)*m0-t*m1))
                widths.append(radii[i]+t*(radii[i+1]-radii[i]))
        points.append(path[-1])
        widths.append(radii[-1])
        axis=RIGHT
        rings=[]
        arc=[0.]
        for i,p in enumerate(points):
            tangent=points[min(len(points)-1,i+1)]-points[max(0,i-1)]
            mat=frame(tangent,axis)
            axis=mat@RIGHT
            ring=[]
            if i: arc.append(arc[-1]+(p-points[i-1]).length)
            for j,(x,z) in enumerate(unit_circle(n)):
                a=tau*j/n
                ridge=.058*sin(4.*a+p.y*2.26)+.049*sin(3.*a-p.y+2.*p.z)+.048*cos(7.*a-.74*p.y)
                w=widths[i]*(1.+ridge)
                ring.append(p+mat@Vector((x*w,0.,z*w)))
            rings.append(ring)
        self.skin(rings,BARK,color,heights=[i/arc[-1] for i in arc])

    def roots(self,radius,x=0.,z=0.):
        if self.level: return
        for i in range(5):
            arm=direction(i*2.4)
            foot=Vector((x,0,z))
            reach=arm*radius*self.rand(1.9,3.3)
            self.pipe([foot+UP*radius*1.21,foot+arm*radius*1.251+UP*.043,
                       foot+reach-UP*.112,foot+reach*1.07-UP*.378],
                      [radius*.66,radius*.56,radius*.273,radius*.117],BARK,.75,5)


def pine(m):
    if m.level==2:
        return m.far(SPRUCE,2.15,3.48,BOUGH,-.071)
    rnd=m.rand
    m.limb([UP*h for h in [-.44,.16,1.11,2.47,3.11]],[.157,.124,.082,.039,.016],.78,6 if m.level else 11,3)
    m.roots(.102)
    for layer in range(10):
        h=.874+layer*.239
        length=1.087-layer*.092
        count=8-layer//4
        for j in range(count):
            theta=(j+rnd(-.191,.178))*tau/count+1.77*layer
            arm=direction(theta)
            side=arm.cross(UP)
            start=UP*(h+rnd(-.118,.067))
            span=length*rnd(.827,1.141)
            bend=arm*span+UP*(-span*rnd(.36,.615)+.04)
            bow=UP*(.042+span*.085)+side*rnd(-.062,.062)
            tip=start+bend
            if not m.level and layer<7:
                m.pipe([start,start+bend*.391+bow*.68,tip-bend*.15],[.025,.017,.004],BARK,.731,4)
            hue=.77+layer*.019+rnd(-.127,.165)
            m.spray(BOUGH if (j+layer)%3 else BRUSH,start,bend,side,span*.94,bow,.216*span,hue)
            for sign in (-1,1):
                if m.level and sign<0: continue
                offset=(.26 if sign<0 else .415)
                axis=bend*(.77-offset)+side*sign*.321*span+UP*rnd(-.143,.116)
                m.spray(BRUSH if sign<0 else BOUGH,start+bend*offset+bow*.81,axis,
                        side-arm*sign*.541+UP*rnd(-.38,.38),.61*span,bow*.4,.097*span,hue,
                        (1,1) if m.level else (2,1))
    for j in range(5):
        arm=direction(j*1.25)
        m.spray(BRUSH,UP*2.84,UP*rnd(.401,.65)+arm*.156,arm.cross(UP),.404,arm*.084,.057)


def poplar(m):
    if m.level==2:
        return m.far(SPIRE,1.33,4.29,UPRIGHT,.16)
    rnd=m.rand
    m.limb([Vector(p) for p in [(0,-.38,0),(0,.2,0),(.074,1.6,-.019),(.056,2.24,.037),(-.025,3.96,.07)]],
           [.155,.108,.071,.053,.016],(.88,.939,.984),6 if m.level else 11,3)
    m.roots(.082)
    for j in range(37):
        f=j/37.
        start=Vector((.068*sin(f*3.97),.532+2.75*f,.067*f))
        if j==36: start.y=3.42
        arm=direction(j*2.4+rnd(-.17,.27))
        side=arm.cross(UP)
        length=(.411+sin(f*3.14)*.158-f*.22)*rnd(.81,1.073)
        axis=arm*length+UP*rnd(.739,1.051)
        bow=arm*.113+side*rnd(-.066,.092)
        joint=start+axis*.506+bow*.63
        tint=rnd(.694,1.076)
        if not m.level:
            m.limb([start,joint,start+axis*.87],[.032,.018,.004],.95,4,2)
        m.spray(UPRIGHT,start,axis,side,.653,bow,.101,tint)
        for s in (-1,1):
            if m.level and s<0: continue
            m.spray(UPRIGHT,joint-.123*UP,arm*.043+side*.192*s+UP*rnd(.381,.632),
                    side+arm*.93*s,.447,arm*.073,.085,tint,(1,1) if m.level else (2,1))


def orchard(m,willow):
    if m.level==2:
        return m.far(CURTAIN,2.731,2.718,WISP,.052) if willow else m.far(ORCHARD,2.22,2.31,BLOSSOM,.144)
    rnd=m.rand
    buds=Random(16537).uniform
    k=1. if willow else .837
    trunk=[Vector(p)*k for p in [(.042,-.454,.064),(0,.114,0),(-.145,.566,.013),
                                  (-.068,.864,-.058),(.097,1.231,.039),(-.081,1.805,.066)]]
    m.limb(trunk,[i*k for i in [.232,.189,.135,.118,.085,.035]],.95,6 if m.level else 13,3)
    m.roots(.116*k)
    for i in range(10):
        angle=2.399*i+rnd(-.23,.211)
        arm=direction(angle)
        side=arm.cross(UP)
        root=trunk[2+i//4]
        reach=(1.183-i*.054)*rnd(.904,1.115)*k
        high=(1.887+i*.082+rnd(-.21,.124))*k
        if not willow:
            # Leave light between scaffolds. A fruit tree carries individual
            # heavy fans at different heights, with a more open centre.
            reach*=.943+.206*sin(i*4.748)
            high*=.931+.108*cos(i*1.724)
        elbow=root+arm*(reach*.47)+UP*rnd(.381,.754)*k+side*.145
        tip=arm*reach+UP*high
        joint=tip.lerp(elbow,.393)+side*rnd(-.213,.055)+UP*.156
        if m.level:
            m.pipe([root,elbow,tip],[.072*k,.052*k,.011*k],BARK,.81,4)
        else:
            m.limb([root,elbow,joint,tip],[.074*k,.052*k,.031*k,.012*k],.912,6,3)
        for j in (-1,0,1):
            limb=tip if j==0 else joint+side*j*rnd(.17,.338)+UP*rnd(-.13,.175)
            if j and not m.level: m.pole(joint,limb,.034*k,BARK,.89,4,.009)
            hue=rnd(.731,1.044)
            axis=(arm*.51+UP*rnd(.338,.61)+side*j*.23)*k
            tile=BLOSSOM if (i+j)%3 else TWIG
            if willow:
                origin=limb-axis*.874+UP*.246
                m.spray(WISP if j else CASCADE,origin,axis+UP*rnd(-.417,.03),
                        side+arm*j*.587,.927*k,UP*.271,.123,hue)
                m.spray(CASCADE,limb-axis*.41+UP*.241,arm*.211+side*j*.176-UP*.827,
                        side-arm*j*.772,.733,arm*.159,.031,hue,
                        (1,1) if m.level else (1,2))
                drift=arm*rnd(.043,.324)+side*rnd(-.26,.232)
                length=rnd(.67,.957)*min(limb.y-.21,1.727)
                m.spray(CASCADE,limb,drift-UP*length,side+arm*j*.66,.934,
                        arm*.141+side*.097,.0,hue,(1,1) if m.level else (2,3))
                if not m.level or j==0:
                    m.spray(WISP,limb,drift*.21-UP*length*.834,arm+side*j*.11,.784,
                            arm*.095-side*.073,.0,hue)
            else:
                rake=sin(3.141*i+.836*j+angle)
                start=limb-axis*.674
                rise=axis+UP*(.163+.103*rake)
                m.spray(tile,start,rise,side+arm*.39*j+UP*.576*rake,.726*k,UP*.104,.063,hue)
                normal=(arm+side*j*.538+UP*buds(.348,1.294)).normalized()
                # The middle level keeps the ten largest flowers. The distant
                # silhouette carries its pink through the seasonal atlas.
                end=start+rise*.883+UP*.041
                size=buds(.047,.071) if j else .077
                turn=buds(0.,tau)
                if not m.level or not j: m.flower(end,normal,size,turn)
                bud=end+side*buds(.095,.162)-UP*buds(.061,.147)
                size,turn=buds(.031,.063),buds(0.,tau)
                if not m.level and (i+j)%5: m.flower(bud,normal-side*.431,size,turn)
                for s in (-1,1):
                    drift=side*s*(.256+.069*rake)+arm*.34+UP*rnd(-.034,.492)
                    blade=side-arm*.48*s+UP*(rake*.389+s*.212)
                    m.spray(tile,limb-axis*.436,drift,blade,.532,UP*.053,.058,hue,
                            (1,1) if m.level else (2,1))
        if i<7:
            m.spray(WISP if willow else BLOSSOM,elbow,joint-elbow+UP*.471,side,.784 if willow else .523,arm*.067,.078,.838)
    if willow:
        for i in range(12):
            arm=direction(i*2.4)
            mid=UP*rnd(2.302,2.734)+arm*.074
            m.spray(CASCADE,mid,arm*rnd(.536,.854)-UP*rnd(.212,.587),arm.cross(UP),
                    rnd(.675,.97),UP*.201,.107,.976)


def shrub(m):
    rnd=m.rand
    for i in range([13,8,3][m.level]):
        arm=direction(i*2.4)
        axis=UP*rnd(.434,.79)+arm*rnd(.181,.647)
        m.spray(SCRUB,-UP*.159+arm*.031,axis,arm.cross(UP)+arm*.135,.579,UP*.087,.144,rnd(.806,1.07))


def tuft(m,tile):
    rush=tile==REED
    for i in range(([6,4,2] if rush else [4,3,2])[m.level]):
        arm=direction(i*2.402)
        base=-UP*(.372 if rush else .108)+arm*(.003+i*(.005 if rush else .023))
        high=m.rand(1.162,1.572) if rush else m.rand(.389,.653)
        axis=UP*high+arm*high*(m.rand(.096,.353) if rush else .466)
        span=m.rand(.64,1.09) if rush else .788
        bow=-arm*.063 if rush else UP*.092
        m.spray(tile,base,axis,arm.cross(UP),span,bow,.082 if rush else 0.,m.rand(.858,1.079),
                ((2,4),(1,3),(1,1))[m.level] if rush else (1,1))


def author():
    mat=preview()
    shapes=[("Pine",pine),("Poplar",poplar),("Willow",lambda m:orchard(m,True)),
            ("Apple",lambda m:orchard(m,False)),("Shrub",shrub),("Rush",lambda m:tuft(m,REED)),
            ("Flowers",lambda m:tuft(m,POPPY)),("Grass",lambda m:tuft(m,PLUME))]
    for level,grade in enumerate(("Near","Village","Far")):
        for idx,(label,fn) in enumerate(shapes):
            m=Plant(level,idx)
            fn(m)
            budget=(3250,620,16) if idx<4 else (125,26,6)
            m.build(label+grade,mat,budget[level])
    export("woods")


if __name__=="__main__": author()
