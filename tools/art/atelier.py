"""Local modelling tools for the Great Steppe Blender scenes.

All modelling calls use the game's right-handed X/Y-up/Z coordinates. Convert to
Blender's Z-up exactly once and let the exporter restore the runtime convention.
"""
from contextlib import contextmanager
from functools import lru_cache
from math import cos, sin, sqrt, tau, pi
import json
import struct

import bmesh
import bpy
from mathutils import Vector, Matrix

from materials import ROOT, DEST, SIDE, SPAN, CELL, BORDER, CEDAR, CLOTH, STEEL

UP = Vector((0, 1, 0))
RIGHT = Vector((1, 0, 0))
BACK = Vector((0, 0, 1))
ORIGIN = Vector((0, 0, 0))
M = Matrix.Identity(3)
OUTPUT = ROOT / "builds/workshop"


def rx(angle):
    return Matrix.Rotation(angle, 3, 'X')


def ry(angle):
    return Matrix.Rotation(angle, 3, 'Y')


def rz(angle):
    return Matrix.Rotation(angle, 3, 'Z')


def frame(direction, ref=RIGHT):
    y = Vector(direction).normalized()
    if abs(ref.dot(y)) > .97:
        ref = BACK if abs(y.z) < .96 else UP
    z = ref.cross(y).normalized()
    return Matrix((y.cross(z), y, z)).transposed()


@lru_cache(maxsize=None)
def tint(value):
    if isinstance(value, str):
        rgb = [c/255 for c in bytes.fromhex(value.lstrip('#'))]
        return tuple((c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4) for c in rgb)+(1.,)
    if isinstance(value, (float, int)):
        return (value, value, value, 1.)
    return value if len(value)==4 else (*value, 1.)


def scale_tint(color, value):
    r, g, b, a = tint(color)
    return (min(1., r*value), min(1., g*value), min(1., b*value), a)


def uv(tile, u, v):
    assert 0<=tile<16 and -.0001<=u<=1.0001 and -.0001<=v<=1.0001, (tile,u,v)
    return ((tile%4*CELL+BORDER+u*SIDE)/SPAN,
            1.-(tile//4*CELL+BORDER+(1.-v)*SIDE)/SPAN)


@lru_cache(maxsize=None)
def unit_circle(count):
    return [(sin(i*tau/count), cos(i*tau/count)) for i in range(count)]


@lru_cache(maxsize=None)
def rectangle(tile):
    return (uv(tile, 0, 0), uv(tile, 1, 0), uv(tile, 1, 1), uv(tile, 0, 1))


class Sculpt:
    """Assemble closed solids and shared atlas coordinates in one Blender mesh."""

    def __init__(self):
        self.points = []
        self.faces = []
        self.uvs = []
        self.palette = []
        self.smooth = []
        self.anchor = ORIGIN
        self.basis = M
        self.pieces = []
        self.pins = {}
        self.bone = ""
        self.warp = None

    @contextmanager
    def local(self, p=(0, 0, 0), k=1., rotation=M):
        previous = self.anchor, self.basis
        self.anchor = self.anchor + self.basis @ Vector(p)
        self.basis = self.basis @ rotation * k
        yield
        self.anchor, self.basis = previous

    def point(self, position):
        p = self.anchor + self.basis @ Vector(position)
        if self.warp:
            p = self.warp(p)
        i = len(self.points)
        self.points.append((p.x, -p.z, p.y))
        if self.bone:
            self.pins.setdefault(self.bone, []).append(i)
        return i

    def face(self, points, uvs, color, smooth=False):
        assert len(points)==len(uvs)
        self.faces.append(points)
        self.uvs.extend(uvs)
        self.palette.extend([tint(color)]*len(points))
        self.smooth.append(smooth)

    def skin(self, rings, tile, color=1., smooth=True, repeat=1, closed=False,
             layers=None, tones=None, cap=None, hard=False, heights=None, grade=False):
        """Connect closed contours. Each contour winds from front toward the right."""
        n, count = len(rings[0]), len(rings)
        assert n%repeat==0 and n>=3 and count>=2
        self.pieces.append(len(self.faces))
        width = n//repeat
        steps = count if closed else count-1
        if grade:
            assert tones is not None and len(tones)==count
        ids = [[self.point(p) for p in ring] for ring in rings]
        if heights is None:
            heights = [i/steps for i in range(steps+1)]
        for j in range(steps):
            low, top = ids[j], ids[(j+1)%count]
            layer = layers[j] if layers is not None else tile
            dye = tones[j] if tones is not None else color
            v0, v1 = heights[j], heights[j+1]
            if layers is not None:
                v0, v1 = 0., 1.
            for i in range(n):
                f = (i+1)%n
                a, b = (i % width)/width, ((i % width)+1)/width
                coords = [uv(layer, a, v0), uv(layer, b, v0),
                          uv(layer, b, v1), uv(layer, a, v1)]
                self.face((low[i], low[f], top[f], top[i]), coords, dye,
                          smooth if isinstance(smooth, bool) else smooth[j])
                if grade:
                    self.palette[-2:]=[tint(tones[(j+1)%count])]*2
        if not closed:
            cap_layer = cap if cap is not None else tile
            for j in (0, -1):
                # Fan caps also handle slightly uneven hand-built outlines without long slivers.
                c = self.point(sum((Vector(p) for p in rings[j]), Vector())/n)
                coords = [uv(cap_layer, .5+.5*x, .5+.5*z) for x,z in unit_circle(n)]
                for i in range(n):
                    a, b = (i+1)%n, i
                    if j: a, b = b, a
                    self.face((c, ids[j][a], ids[j][b]),
                              [uv(cap_layer,.5,.5), coords[a], coords[b]], tones[j] if grade else color,
                              smooth is True and not hard)

    def lathe(self, origin, profile, tile=CEDAR, color=1., n=16, twist=0., **options):
        """A profile row is (height, radius[, depth[, x shift[, z shift]]])."""
        rings = []
        for idx, (y, r, *etc) in enumerate(profile):
            depth, dx, dz = (etc+[0., 0.])[:3] if etc else (r, 0., 0.)
            offset = Vector(origin)+Vector((dx,y,dz))
            angle = twist*idx/(len(profile)-1)
            rings.append([offset+Vector((r*(x*cos(angle)+z*sin(angle)),0.,depth*(z*cos(angle)-x*sin(angle))))
                          for x,z in unit_circle(n)])
        self.skin(rings, tile, color, **options)

    def torus(self, p, radius, cross, tile=CEDAR, color=1., n=16, sides=6, **options):
        profile = [(cross*sin(j*tau/sides), radius+cross*cos(j*tau/sides)) for j in range(sides)]
        self.lathe(p, profile, tile, color, n, closed=True, **options)

    def pole(self, a, b, radius, tile=CEDAR, color=1., n=8, end=None, **options):
        axis = Vector(b)-Vector(a)
        assert axis.length>.00001
        with self.local(a, rotation=frame(axis)):
            self.lathe(ORIGIN, [(0.,radius),(axis.length,end if end is not None else radius)],
                       tile, color, n, hard=True, **options)

    def pipe(self, path, radii, tile=CEDAR, color=1., n=8, **options):
        if isinstance(radii, (float,int)):
            radii = [radii]*len(path)
        previous = RIGHT
        path = [Vector(p) for p in path]
        rings = []
        for i, (point, radius) in enumerate(zip(path, radii, strict=True)):
            tangent = path[min(len(path)-1,i+1)] - path[max(i-1,0)]
            basis = frame(tangent, previous)
            previous = basis @ RIGHT
            rings.append([point + basis @ Vector((x*radius,0.,z*radius)) for x,z in unit_circle(n)])
        self.skin(rings, tile, color, **options)

    def egg(self, p, axes, tile=CLOTH, color=1., n=12, lat=7, rotation=M, **options):
        # Rings stop short of the poles. Caps fan to the local centre.
        angles = [pi*((i+.45)/lat-.5) for i in range(lat)]
        profile = [(axes[1]*sin(t),axes[0]*cos(t),axes[2]*cos(t)) for t in angles]
        with self.local(p, rotation=rotation):
            self.lathe(ORIGIN, profile, tile, color, n, **options)


    def block(self, p, size, tile=CEDAR, color=1., cut=0., rotation=M,
              taper=1., top=None, repeat=1, **options):
        a, b, c = (s*.5 for s in size)
        assert min(a,b,c)>0.
        bevel = min(cut, .7*min(a,b,c))
        def loop(h, w, d, k):
            if not bevel:
                xy = [(-w,d),(w,d),(w,-d),(-w,-d)]
            else:
                r = min(k, .65*w, .65*d)
                xy = [(-w+r,d),(w-r,d),(w,d-r),(w,-d+r),
                      (w-r,-d),(-w+r,-d),(-w,-d+r),(-w,d-r)]
            return [(x,h,z) for x,z in xy]
        rings = [loop(-b+bevel,a,c,bevel), loop(b-bevel,a*taper,c*taper,bevel)]
        if bevel:
            rings.insert(0, loop(-b,a-bevel*.72,c-bevel*.72,bevel*.37))
            rings.append(loop(b,(a-bevel*.72)*taper,(c-bevel*.72)*taper,bevel*.37))
        with self.local(p,rotation=rotation):
            self.skin(rings,tile,color,smooth=False,repeat=4*repeat,**options)
        # Straight-on mapping for the top (carpets, roof tiles, crates and floors).
        width = len(rings[-1])
        for j in range(width):
            a0 = rings[-1][j]
            a1 = rings[-1][(j+1)%width]
            mat = top if top is not None else tile
            f = len(self.uvs)-3*(width-j)
            self.uvs[f:f+3] = [uv(mat,.5,.5)]+[
                uv(mat,.5+x/(2.*a*taper), .5-z/(2.*c*taper)) for x,_,z in [a0,a1]]

    def rod(self, a, b, width, depth, tile=CEDAR, color=1., cut=0.):
        delta = Vector(b)-Vector(a)
        self.block((Vector(a)+Vector(b))*.5, (width,delta.length,depth), tile,
                   color, cut, frame(delta))

    def finish(self, name, budget, material=None, *, sheets_from=None):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.points, [], self.faces)
        mesh.update()
        assert len(mesh.polygons)==len(self.faces) and (self.pieces or sheets_from==0)
        assert not mesh.validate(verbose=True), name+" needed repair"
        mesh.polygons.foreach_set("use_smooth", self.smooth)
        uv_map = mesh.uv_layers.new(name="Atlas")
        uv_map.data.foreach_set("uv", [k for pair in self.uvs for k in pair])
        color = mesh.color_attributes.new(name="Tint", type="FLOAT_COLOR", domain="CORNER")
        color.data.foreach_set("color", [k for row in self.palette for k in row])
        mesh.color_attributes.active_color = color
        mesh.update()
        mesh.calc_loop_triangles()
        triangles = len(mesh.loop_triangles)
        assert triangles<=budget, (name, triangles, budget)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        # Only explicitly designated leaf sheets have open borders. Solid
        # components including the bole must still pass the closed-volume test.
        bm.faces.index_update()
        assert all((e.is_manifold and e.is_contiguous) or
                   (sheets_from is not None and e.is_boundary and e.link_faces[0].index >= sheets_from)
                   for e in bm.edges), name+" open edge"
        bm.free()
        volumes = [0.]*len(self.pieces)
        piece = 0
        for tri in mesh.loop_triangles:
            while piece+1 < len(self.pieces) and tri.polygon_index>=self.pieces[piece+1]:
                piece+=1
            assert tri.area>1e-12, (name, "degenerate", tri.polygon_index)
            i,j,k = tri.loops
            a,b,c = self.uvs[i], self.uvs[j], self.uvs[k]
            uv_area = abs((b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1]))
            assert uv_area>1e-12, (name, "degenerate UV", tri.polygon_index)
            if sheets_from is not None and tri.polygon_index >= sheets_from:
                continue
            v0,v1,v2 = (mesh.vertices[t].co for t in tri.vertices)
            volumes[piece] += v0.dot((v1-v0).cross(v2-v0))
        for index, volume in enumerate(volumes):
            assert volume>0., (name, "inverted piece", index, self.pieces[index], volume)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        if material is not None:
            obj.data.materials.append(material)
        for bone, indices in self.pins.items():
            group = obj.vertex_groups.new(name=bone)
            group.add(indices, 1., 'REPLACE')
        print("Mesh", name, "vertices", len(mesh.vertices), "triangles", triangles,
              "closed pieces", len(self.pieces))
        return obj


def preview_material():
    """Editable PBR preview for the .blend, shared with the Godot shader by file name."""
    mat = bpy.data.materials.new("Steppe")
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    def node(kind, x, y):
        effect = tree.nodes.new(kind)
        effect.location = (x, y)
        return effect
    def image(name, y):
        tex = node("ShaderNodeTexImage", -1080, y)
        tex.image = bpy.data.images.load(str(DEST/(name+".png")), check_existing=True)
        if name!="pigment":
            tex.image.colorspace_settings.name="Non-Color"
        return tex.outputs["Color"]
    tint_node = node("ShaderNodeVertexColor", -800, 560)
    tint_node.layer_name="Tint"
    blend = node("ShaderNodeMixRGB", -490, 290)
    blend.blend_type='MULTIPLY'
    blend.inputs[0].default_value=1.
    link=tree.links.new
    link(tint_node.outputs[0], blend.inputs[2])
    link(image("pigment",310), blend.inputs[1])
    link(blend.outputs[0], bsdf.inputs["Base Color"])
    channels = node("ShaderNodeSeparateColor", -545, -17)
    link(image("orm", -36), channels.inputs["Color"])
    link(channels.outputs[1], bsdf.inputs["Roughness"])
    link(channels.outputs[2], bsdf.inputs["Metallic"])
    normals = node("ShaderNodeNormalMap", -540, -280)
    link(image("normal",-366), normals.inputs["Color"])
    link(normals.outputs[0], bsdf.inputs["Normal"])
    return mat


def begin():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    DEST.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.scene.unit_settings.system = "METRIC"
    return preview_material()


def export(name, animated=False, **extra):
    """Only model data goes in the GLB. Godot supplies the weather-dependent material."""
    path = OUTPUT/(name+".glb")
    bpy.context.view_layer.update()
    for obj in bpy.context.scene.objects:
        assert all(abs(k-1.)<.0001 for k in obj.scale), obj.name
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT/(name+".blend")), compress=True)
    status = bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", export_yup=True, export_cameras=False,
        export_lights=False, export_materials="NONE", export_texcoords=True,
        export_normals=True, export_tangents=True, export_vertex_color="ACTIVE",
        export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True,
        export_animations=animated, export_skins=animated, export_morph=False, **extra)
    assert 'FINISHED' in status
    data = path.read_bytes()
    assert data[:4]==b"glTF" and struct.unpack_from("<I",data,8)[0]==len(data)
    size = struct.unpack_from("<I",data,12)[0]
    doc = json.loads(data[20:20+size])
    assert not doc.get("images") and not doc.get("cameras")
    stats = {}
    for mesh in doc["meshes"]:
        assert len(mesh["primitives"])==1
        part = mesh["primitives"][0]
        attrs = part["attributes"]
        assert {"POSITION","NORMAL","TANGENT","TEXCOORD_0","COLOR_0"}<=set(attrs), attrs
        points = doc["accessors"][attrs["POSITION"]]
        stats[mesh["name"]] = {"vertices":points["count"],
                               "triangles":doc["accessors"][part["indices"]]["count"]//3,
                               "bounds":[[round(v,5) for v in points[key]] for key in ("min","max")]}
    if animated:
        assert doc.get("animations") and doc.get("skins")
        stats["clips"] = [c["name"] for c in doc["animations"]]
    (OUTPUT/(name+".json")).write_text(json.dumps(stats, indent=2)+"\n", encoding="utf-8")
    path.replace(DEST/(name+".glb"))
    print(name, len(data), "bytes", len(doc["meshes"]), "meshes verified")
