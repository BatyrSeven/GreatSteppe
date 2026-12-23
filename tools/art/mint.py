"""Build and light original engraved menu lettering, with no external media.

blender -b --factory-startup --threads 1 --python-exit-code 1 --python tools/art/mint.py -- title
"""
import argparse
from math import cos, sin, tau, pi
from pathlib import Path
import sys
import bpy
from mathutils import Vector

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parent))
from letters import paths, TYPE

ROOT=Path(__file__).resolve().parents[2]
STAFF=50.
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene


def pigment(name,rgb,metal=.68,rough=.38,relief=.04):
    mat=bpy.data.materials.new(name)
    tree=mat.node_tree
    shader=tree.nodes.get("Principled BSDF")
    def n(kind,x,y):
        node=tree.nodes.new("ShaderNode"+kind)
        node.location=(x,y)
        return node
    shader.inputs["Metallic"].default_value=metal
    shader.inputs["Roughness"].default_value=rough
    shader.inputs["IOR"].default_value=1.48
    uv=n("TexCoord",-1200,500)
    grain=n("TexNoise",-1000,500)
    grain.inputs["Scale"].default_value=14.
    grain.inputs["Detail"].default_value=5.
    grain.inputs["Roughness"].default_value=.69
    tree.links.new(uv.outputs["Object"],grain.inputs["Vector"])
    gold=n("ValToRGB",-630,500)
    gold.color_ramp.elements[0].position=.22
    gold.color_ramp.elements[1].position=.83
    gold.color_ramp.elements[0].color=tuple(c*.486 for c in rgb)+(1.,)
    gold.color_ramp.elements[1].color=tuple(c*1.22 for c in rgb)+(1.,)
    tree.links.new(grain.outputs["Fac"],gold.inputs["Fac"])
    tree.links.new(gold.outputs["Color"],shader.inputs["Base Color"])
    bump=n("Bump",-460,-190)
    bump.inputs["Distance"].default_value=.025
    bump.inputs["Strength"].default_value=relief
    tree.links.new(grain.outputs["Fac"],bump.inputs["Height"])
    tree.links.new(bump.outputs["Normal"],shader.inputs["Normal"])
    return mat


GOLD=pigment("Hammered leaf",(1.,.476,.09),.718,.355,.234)
PALE=pigment("Newly cut gold",(1.,.682,.281),.703,.34,.135)
EDGE=pigment("Old brass",(.409,.17,.044),.74,.375,.21)
BASE=pigment("Cast bronze",(.099,.036,.012),.47,.469,.182)
LAKE=pigment("Glazed stone",(.003,.131,.148),.52,.295,.155)
JADE=pigment("Aquamarine",(.055,.617,.456),.49,.222,.134)
PITCH=pigment("Dark enamel",(.003,.021,.023),.1,.43,.205)
RED=pigment("Carnelian",(.57,.054,.018),.33,.221,.086)


def point(x,y,z):
    return Vector((x,-y,z))/STAFF


def shape(name,contours,material,z=0.,depth=.73,edge=.31,expand=0.,stroke=False):
    mesh=bpy.data.curves.new(name,type='CURVE')
    mesh.dimensions='3D' if stroke else '2D'
    mesh.fill_mode='FULL' if stroke else 'BOTH'
    mesh.bevel_depth=edge/STAFF
    mesh.bevel_resolution=4
    mesh.resolution_u=1
    if not stroke:
        mesh.extrude=depth/STAFF
        mesh.offset=expand/STAFF
    mesh.use_fill_caps=True
    obj=bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(obj)
    obj.location.z=z/STAFF
    for contour in contours:
        path=list(contour)
        if not stroke and path[-1]==path[0]:
            path.pop()
        chain=mesh.splines.new('POLY')
        chain.points.add(len(path)-1)
        for p,(x,y) in zip(chain.points,path):
            p.co=(x/STAFF,-y/STAFF,0.,1)
        chain.use_cyclic_u=not stroke
        chain.use_smooth=True
    mesh.materials.append(material)
    return obj


def text(msg,y,height,width,gap,material=GOLD):
    advance=sum(TYPE[c][0] for c in msg)+gap*(len(msg)-1)
    sx=width/advance
    sy=height/100.
    x=-width/2
    for c in msg:
        length,path=TYPE[c]
        loops=[[(x+sx*px,y+sy*py) for px,py in curve] for curve in paths(path)]
        bevel=min(sx,sy)
        shape(c+" dark rim",loops,BASE,0,1.18*bevel,1.*bevel,(.88 if c=='К' else 1.42)*bevel)
        shape(c+" burnish",loops,EDGE,.72*bevel,1.58*bevel,.79*bevel,(.58 if c=='К' else .87)*bevel)
        shape(c+" face",loops,material,2.73*bevel,1.07*bevel,.98*bevel,-.32*bevel)
        x+=sx*(length+gap)


def disk(x,y,r,count=128):
    return [(x+r*cos(tau*t/count),y+r*sin(tau*t/count)) for t in range(count)]


def bead(x,y,z,r,material,tall=.84,steps=16):
    # Batch smooth beads per metal in one mesh.
    vs,fs=parts.setdefault(material,([],[]))
    num=len(vs)
    vs.append(point(x,y,z+r*tall))
    for k in range(1,7):
        for j in range(steps):
            tilt=pi*k/7
            dx=r*sin(tilt)
            vs.append(point(x+dx*cos(tau*j/steps),y-dx*sin(tau*j/steps),z+r*cos(tilt)*tall))
    vs.append(point(x,y,z-r*tall))
    for j in range(steps):
        a=num+1+j
        b=num+1+(j+1)%steps
        fs.append((num,a,b))
        for _ in range(5):
            fs.append((a,a+steps,b+steps,b))
            a+=steps
            b+=steps
        fs.append((b,a,len(vs)-1))


def beads():
    for material,(vs,fs) in parts.items():
        mesh=bpy.data.meshes.new(material.name+" beads")
        mesh.from_pydata(vs,[],fs)
        mesh.update()
        obj=bpy.data.objects.new(mesh.name,mesh)
        mesh.materials.append(material)
        for face in mesh.polygons:
            face.use_smooth=True
        scene.collection.objects.link(obj)


parts={}


def crown(x,y,small=False):
    def ring(r,mat,z,d,e):
        shape("Seal", [disk(x,y,r)],mat,z,d,e)
    ring(45,BASE,0,1,1.36)
    ring(43.6,GOLD,1.64,.91,.8)
    ring(39.7,PITCH,3.15,.7,.64)
    ring(32.2,PALE,4.12,.7,.88)
    ring(28.74,LAKE,5.19,.66,.63)
    for i in range(32 if not small else 20):
        a=tau*i/(32 if not small else 20)
        highlight=i%4==0 and not small
        u=x+36*cos(a)
        v=y+36*sin(a)
        if highlight:
            shape("Stone socket", [[(u+3.4*cos(a+pi*j/2),v+3.4*sin(a+pi*j/2)) for j in range(4)]],GOLD,4.63,.3,.31)
            bead(u,v,5.26,1.86,JADE)
        else:
            bead(u,v,4.09,1.48 if not small else 2.01,GOLD)
    for k in range(2):
        a=pi*(.25+k*.5)
        arcs=[]
        for j in (-1,0,1):
            arc=[]
            for t in range(47):
                u=t/23-1
                v=j*(6.8+4.2*u*u)
                h=u*(29.1 if not j else 26.9)
                arc.append((x+h*cos(a)-v*sin(a),y+h*sin(a)+v*cos(a)))
            arcs.append(arc)
        shape("Shanyrak",arcs,PALE if k else GOLD,6.67+k*1.3,edge=1.84 if not small else 2.22,stroke=True)


def mirror(y,path,z,mat,thickness,dx=0):
    curves=[]
    for stroke in paths(path):
        for side in [1,-1]:
            curves.append([(side*(x+dx),v+y) for x,v in stroke])
    shape("Scroll",curves,mat,z,.82,thickness)


def inlay(y):
    mirror(y,"""M 46 0 Q 58 -12 72 -14 C 93 -17 92 6 78 3 C 71 2 72 -6 77 -6
        Q 77 -4 80 -4 C 86 -4 84 -12 74 -10 Q 63 -7 55 0 Q 64 6 74 9
        C 87 12 86 1 95 1 Q 90 16 75 14 Q 63 12 46 0""",2.,GOLD,.35)
    mirror(y,"""M 73 -17 C 102 -37 111 -9 96 -5 Q 103 -11 96 -16 Q 91 -20 73 -17
        M 91 -1 Q 104 -2 119 -16 Q 129 -26 143 -19 Q 134 -20 129 -13
        Q 118 -2 105 -1 C 132 0 135 -17 163 -11 Q 146 -12 137 -5
        Q 119 7 91 1""",1.,PALE,.32)
    mirror(y,"""M 101 4 Q 142 5 151 19 Q 129 9 101 4
        M 122 4 Q 147 0 173 4 240 5 173 6 Q 155 6 152 10 Q 149 5 122 4""",1.3,EDGE,.31)
    mirror(y,"""M 155 -1 183 -1 191 -5 199 -1 247 0 199 1 191 5 183 1 155 1
        M 247 0 256 -3 264 -0.6 264 0.6 256 3""",1.7,GOLD,.46)
    for side in [-1,1]:
        for p,q,r in [(63,0,2.45),(94,6,1.3),(155,0,2.3),(256,0,1.5),(175,-6,1.18)]:
            bead(side*p,y+q,3.3,r,PALE)
        bead(side*191,y,3.1,2.46,JADE)
    for t in [0,pi]:
        bead(0,y+49*cos(t),2.,2.2,PALE)


def sill(y):
    mirror(y,"""M 71 0 89 -1.5 96 -6 101 -1.5 167 -1 174 -5 183 -1 239 -0.6 239 0.6
        183 1 174 5 167 1 102 1.5 96 6 89 1.5
        M 240 0 245 -2.5 260 0 245 2.5""",2.,GOLD,.37)
    mirror(y,"""M 99 -7 C 110 -8 117 -14 127 -14 C 141 -14 140 -2 130 -3
        Q 124 -4 125 -9 Q 131 -6 132 -9 Q 131 -13 119 -8 Q 109 -4 99 -7
        M 105 8 C 131 7 129 14 142 14 Q 153 13 148 9 Q 146 8 144 11
        C 135 8 145 2 151 6 C 161 14 146 23 128 15 Q 117 9 105 8""",1.86,PALE,.26)
    for side in [-1,1]:
        bead(side*96,y,3.1,2.7,RED)
        bead(side*174,y,3.1,2.,PALE)
        bead(side*64,y,1.5,1.36,PALE)


def logotype():
    crown(0,60)
    inlay(60)
    text("ВЕЛИКАЯ",122,51,455,25,PALE)
    text("СТЕПЬ",191,103,511,9.2)
    text("1465",316,33,106,29,PALE)
    sill(333)


def light(name,x,y,z,power,w,h,color,aim):
    data=bpy.data.lights.new(name,'AREA')
    data.shape='RECTANGLE'
    data.size=w
    data.size_y=h
    data.energy=power
    data.color=color
    obj=bpy.data.objects.new(name,data)
    scene.collection.objects.link(obj)
    obj.location=Vector((x,y,z))+aim
    obj.rotation_euler=(aim-obj.location).to_track_quat('-Z','Y').to_euler()


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('kind',choices=['title','seal'])
    parser.add_argument('--scale',type=int,default=4)
    parser.add_argument('--samples',type=int,default=48)
    parser.add_argument('--out',type=Path)
    parser.add_argument('--blend',type=Path)
    parser.add_argument('--preview',action='store_true')
    parser.add_argument('--gpu',action='store_true')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    icon=args.kind=='seal'
    if icon:
        crown(0,60,True)
        w,h,y,base=96,96,60,'seal'
    else:
        logotype()
        w,h,y,base=560,368,184,'logotype'
    render(args,w,h,y,base)


def render(args,w,h,y,base,lighting=None):
    beads()
    if args.preview:
        shape('Test field',[[(-1000,-1000),(1000,-1000),(1000,1000),(-1000,1000)]],PITCH,-4)
    cam=bpy.data.objects.new('Rostrum',bpy.data.cameras.new('Rostrum'))
    scene.collection.objects.link(cam)
    scene.camera=cam
    cam.location=point(0,y,1500)
    cam.data.type='ORTHO'
    cam.data.ortho_scale=w/STAFF
    aim=point(0,y,0)
    scene.world=bpy.data.worlds.new('Morning')
    scene.world.color=(.17,.195,.23)
    if lighting is not None:
        lighting(aim)
    else:
        light('Window',-1.8,3.63,7.75,690,7.2,3.4,(1,.931,.819),aim)
        light('Cool fill',5.8,-2.8,5.7,250,4.5,3,(.8,.927,1),aim)
        light('West',-7,1.4,1.85,360,1.5,5,(1,.734,.569),aim)
        light('North',5,4,3.1,355,2,2.1,(.91,.943,1),aim)
    scene.render.engine='CYCLES'
    if args.gpu:
        p=bpy.context.preferences.addons['cycles'].preferences
        p.compute_device_type='OPTIX'
        for device in p.get_devices_for_type('OPTIX'):
            device.use=device.type=='OPTIX'
        scene.cycles.device='GPU'
    scene.cycles.samples=args.samples
    scene.cycles.use_denoising=True
    scene.cycles.use_adaptive_sampling=False
    scene.cycles.max_bounces=5
    scene.render.resolution_x=w*args.scale
    scene.render.resolution_y=h*args.scale
    scene.render.resolution_percentage=100
    scene.render.film_transparent=not args.preview
    scene.render.image_settings.file_format='PNG'
    scene.render.image_settings.color_mode='RGBA'
    scene.render.image_settings.color_depth='8'
    scene.render.image_settings.compression=85
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    scene.render.filepath=str((args.out or ROOT/'valley/art'/(base+'.png')).resolve())
    if args.blend:
        args.blend.parent.mkdir(parents=True,exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(args.blend.resolve()),compress=True)
    bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    main()
