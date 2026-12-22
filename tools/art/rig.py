"""Blender helper for animated map figures. Vectors are in the same frame as Sculpt."""
from contextlib import contextmanager
from math import cos, pi, sin, sqrt, tau

import bpy
from mathutils import Vector, Matrix

from atelier import Sculpt, ORIGIN, RIGHT, BACK, UP, M, rx, ry, rz

XYZ = Matrix.Rotation(pi * .5, 4, 'X')


def saturate(x):
    return max(0., min(1., x))


def offset(delta):
    return Matrix.Translation(Vector(delta))


def bend(p, rotation):
    """World-space transformation about a rest joint."""
    return offset(p) @ rotation.to_4x4() @ offset(-Vector(p))


def rotate_to(a, b, next_a, next_b):
    direction = (b-a).rotation_difference(next_b-next_a).to_matrix()
    return offset(next_a) @ direction.to_4x4() @ offset(-a)


def mid_joint(a, b, d1, d2, side):
    axis = b-a
    distance = axis.length
    assert .0001 < distance < d1 + d2 + .0003, (a, b, distance, d1+d2)
    axis.normalize()
    length = (distance**2+d1**2-d2**2)/(2*distance)
    rise = sqrt(max(0., d1**2-length**2))
    return a+axis*length+BACK.cross(axis).normalized()*(side*rise)


def stride(t, length, planted, lift):
    """Foot fixed on the ground, then an eased flight with matching takeoff and landing speeds."""
    if t < planted:
        return length*(.5*planted-t), 0., 0.
    u = (t-planted)/(1.-planted)
    travel = planted*((3.-2.*u)*u*u-.5) - (1.-planted)*u*(u-1.)*(2.*u-1.)
    return length*travel, lift*sin(u*pi)**1.47, u


def mix(left, right, r):
    if r <= .001: return left
    if r >= .999: return right
    return {left:1.-r, right:r}


def by_height(stops):
    """A vertical chain. Centrelines of joints are shared by the adjacent weights."""
    def sample(p):
        last, name = stops[0]
        for y, key in stops[1:]:
            if p.y <= y:
                return name if name == key else mix(name, key, (p.y-last)/(y-last))
            last, name = y, key
        return name
    return sample


class Skin(Sculpt):
    def __init__(self):
        super().__init__()
        self.group = "Trunk"
        self.blends = {}

    @contextmanager
    def bind(self, group):
        previous = self.group
        self.group = group
        yield
        self.group = previous

    def point(self, position):
        i = super().point(position)
        group = self.group
        if callable(group):
            x, minus_z, y = self.points[i]
            group = group(Vector((x, y, -minus_z)))
        if isinstance(group, str):
            self.pins.setdefault(group, []).append(i)
        else:
            assert 0 < len(group) <= 4 and abs(sum(group.values())-1.) < 1e-6
            for key, w in group.items():
                assert .0 < w <= 1.
                self.blends.setdefault(key, {}).setdefault(round(w,5), []).append(i)
        return i

    def attach(self, rig, name, budget, mat):
        obj = self.finish(name, budget, mat)
        for joint, weights in self.blends.items():
            group = obj.vertex_groups.get(joint) or obj.vertex_groups.new(name=joint)
            for w, ids in weights.items():
                group.add(ids, w, 'REPLACE')
        assert all(g.name in rig.joints for g in obj.vertex_groups)
        assert all(len(v.groups) and abs(sum(g.weight for g in v.groups)-1.) < .0001
                   for v in obj.data.vertices)
        obj.parent = rig.armature
        mod = obj.modifiers.new(name="Skin", type="ARMATURE")
        mod.object = rig.armature
        return obj


class Rig:
    """Pose a rig by defining motion in the local map frame of a complete figure."""
    def __init__(self):
        self.joints = {}
        self.armature = None
        self.actions = []

    def add(self, name, p, end, parent=None):
        assert name not in self.joints and (parent is None or parent in self.joints)
        self.joints[name] = (Vector(p), Vector(end), parent)

    def build(self, label):
        data = bpy.data.armatures.new(label)
        arm = bpy.data.objects.new(label, data)
        bpy.context.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm
        arm.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        for name, (p, end, parent) in self.joints.items():
            b = data.edit_bones.new(name)
            b.head = XYZ @ p
            b.tail = XYZ @ end
            if parent:
                b.parent = data.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        data.display_type = "STICK"
        arm.show_in_front = True
        self.armature = arm
        self.basis = {k:data.bones[k].matrix_local.inverted() @ XYZ for k in self.joints}
        arm.animation_data_create()
        bpy.context.scene.render.fps = 30
        bpy.context.scene.frame_start = 0

    def clip(self, title, frames, motion):
        arm = self.armature
        action = bpy.data.actions.new(title)
        action.use_fake_user = True
        self.actions.append(action)
        arm.animation_data.action = action
        last = {}
        first = None
        for frame in range(frames+1):
            transforms = motion(frame/frames)
            for key, (_, _, parent) in self.joints.items():
                previous = transforms[parent] if parent else Matrix.Identity(4)
                world = transforms.setdefault(key, previous)
                basis = self.basis[key]
                local = basis @ previous.inverted() @ world @ basis.inverted()
                q = local.to_quaternion()
                if key in last and last[key].dot(q) < 0.: q.negate()
                last[key] = q
                joint = arm.pose.bones[key]
                joint.rotation_mode = 'QUATERNION'
                joint.rotation_quaternion = q
                joint.location = local.to_translation()
                joint.keyframe_insert(data_path="location", frame=frame, group=key)
                joint.keyframe_insert(data_path="rotation_quaternion", frame=frame, group=key)
            if first is None: first = transforms
        for k, p in first.items():
            assert max(abs(x) for row in p-transforms[k] for x in row) < .0002, (title, k, "open loop")
        bpy.context.scene.frame_end = frames
        bpy.context.scene.frame_set(0)
        print("Action", title, frames, "intervals", len(self.joints), "joints, closed loop")


class Leg:
    """Shoulder to elbow, knee, fetlock, toe. A rear leg folds in the other direction."""
    def __init__(self, name, side, front, points):
        self.name, self.side, self.front = name, side, front
        self.a, self.b, self.c, self.d, self.toe = [Vector((x,y,z*side)) for x,y,z in points]
        self.bones = [name+key for key in ("Upper", "Fore", "Cannon", "Foot")]
        self.lengths = ((self.b-self.a).length, (self.c-self.b).length, (self.d-self.c).length)
        self.fold = 1.-(self.d-self.b).length/(self.lengths[1]+self.lengths[2])
        self.fold *= (self.lengths[1]+self.lengths[2])/(sum(self.lengths)-(self.d-self.a).length)

    def setup(self, rig, parent="Trunk"):
        for i, (start, end) in enumerate(zip([self.a,self.b,self.c,self.d],[self.b,self.c,self.d,self.toe])):
            rig.add(self.bones[i], start, end, parent)
            parent = self.bones[i]

    def weights(self):
        upper, lower, shin, foot = self.bones
        return by_height([(self.d.y-.029,foot),(self.d.y+.039,shin),
                          (self.c.y-.047,shin),(self.c.y+.047,lower),
                          (self.b.y-.068,lower),(self.b.y+.064,upper),
                          (self.a.y-.109,upper),(self.a.y+.087,"Trunk")])

    def animate(self, out, trunk, foot, pitch=0., fold=0.):
        d1,d2,d3 = self.lengths
        a = trunk @ self.a
        slack = sum(self.lengths)-(foot-a).length
        assert slack > .00001, (self.name, slack, foot, a)
        # Split shortening between both bends. Segment lengths never change.
        span = d2+d3-slack*max(.015,min(.97,self.fold+fold))
        b = mid_joint(a, foot, d1, span, -self.front)
        c = mid_joint(b, foot, d2, d3, self.front)
        p,q,r,s = self.bones
        out[p] = rotate_to(self.a,self.b,a,b)
        out[q] = rotate_to(self.b,self.c,b,c)
        out[r] = rotate_to(self.c,self.d,c,foot)
        out[s] = offset(foot-self.d) @ bend(self.d, rz(pitch))
        assert abs((b-a).length-d1)<.00005 and abs((c-b).length-d2)<.00005
        assert abs((c-foot).length-d3)<.00005


def contour(m, sections, tile, color, samples, **opts):
    """Swept YZ contours with explicit angle for the local growth direction in XY."""
    from atelier import unit_circle
    rings = []
    for x, y, v, w, theta in sections:
        # v is the radius in the sagittal plane, w the transverse one.
        rings.append([(x+v*sin(theta)*r, y-v*cos(theta)*r, w*s) for r,s in unit_circle(samples)])
    m.skin(rings,tile,color,**opts)


def strand(m, start, middle, end, width, tile, color, sides=5):
    m.pipe([start,middle,end],[width*.693,width,width*.116],tile,color,sides)


def retain(profile,level):
    if not level: return profile
    skip = level + 1
    return [point for i,point in enumerate(profile) if i in (0,len(profile)-1) or i%skip==1]
