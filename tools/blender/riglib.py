"""
Shared rigging/animation helpers for Blender scripts (rig_fren.py, rig_characters.py).

POSES
  A Pose maps bone name -> list of (axis, degrees), rotations around the WORLD axes
  as if the bone were at rest. Applied in order; children follow parents (FK).
    X = left-right axis (pitch)   Y = front-back axis (roll)   Z = up axis (yaw)
  Characters face -Y (Blender), which becomes +Z (forward) in Godot.
  Pose["hips_offset"] = (x, y, z) moves the hips in world meters.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Quaternion, Matrix

AXIS = {"X": Vector((1, 0, 0)), "Y": Vector((0, 1, 0)), "Z": Vector((0, 0, 1))}


class Pose(dict):
    def r(self, bone, axis, deg):
        self.setdefault(bone, []).append((axis, deg))
        return self

    def copy(self):
        return Pose({k: (list(v) if isinstance(v, list) else v) for k, v in self.items()})


# ------------------------------------------------------------------ pose blending
def lerp_pose(a, b, t):
    out = Pose()
    for bone in set(a) | set(b):
        if bone == "hips_offset":
            va, vb = Vector(a.get(bone, (0, 0, 0))), Vector(b.get(bone, (0, 0, 0)))
            out[bone] = tuple(va.lerp(vb, t))
            continue
        ra, rb = a.get(bone, []), b.get(bone, [])
        n = max(len(ra), len(rb))
        ra = ra + [(ax, 0) for ax, _ in rb[len(ra):]]
        rb = rb + [(ax, 0) for ax, _ in ra[len(rb):]]
        out[bone] = [(ra[i][0], ra[i][1] + (rb[i][1] - ra[i][1]) * t) if ra[i][0] == rb[i][0]
                     else (ra[i][0], ra[i][1] * (1 - t)) for i in range(n)]
    return out


def keyed(keys):
    """Frame function from {frame: Pose}, eased between keys."""
    frames = sorted(keys)

    def fn(f):
        if f <= frames[0]:
            return keys[frames[0]]
        for i in range(len(frames) - 1):
            f0, f1 = frames[i], frames[i + 1]
            if f0 <= f <= f1:
                t = (f - f0) / (f1 - f0)
                return lerp_pose(keys[f0], keys[f1], t * t * (3 - 2 * t))
        return keys[frames[-1]]
    return fn


# ------------------------------------------------------------------ mesh + skeleton
def load_mesh(src, rotate_z_deg=0.0):
    """Import a GLB as one joined mesh with transforms applied (optionally turned around Z)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=src)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if len(meshes) > 1:
        bpy.ops.object.join()
    mesh = bpy.context.view_layer.objects.active
    for o in list(bpy.context.scene.objects):
        if o is not mesh:
            bpy.data.objects.remove(o, do_unlink=True)
    if rotate_z_deg:   # (glTF objects use quaternion rotation, so rotate the matrix directly)
        mesh.matrix_world = Matrix.Rotation(math.radians(rotate_z_deg), 4, "Z") @ mesh.matrix_world
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return mesh


def build_armature(bones, name="Rig"):
    """bones: {name: (head, tail, parent)}"""
    arm_data = bpy.data.armatures.new(name)
    arm = bpy.data.objects.new(name, arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for n, (h, t, _) in bones.items():
        b = arm_data.edit_bones.new(n)
        b.head, b.tail = Vector(h), Vector(t)
        b.roll = 0
        eb[n] = b
    for n, (h, _, parent) in bones.items():
        if parent:
            eb[n].parent = eb[parent]
            eb[n].use_connect = (Vector(eb[parent].tail) - Vector(h)).length < 1e-4
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def _seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (p - (a + ab * t)).length


def bind(mesh, arm, bones, rigid=False, static_below=None, feet=(), feet_radius=0.0):
    """Weld seams, auto-weight, then optional fixes:
    rigid        - each vertex follows one bone only (machines: metal doesn't bend)
    static_below - vertices below this height follow the non-moving 'root' bone (ground bases),
                   except those within feet_radius (horizontally) of the `feet` bones"""
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(mesh.data)
    bm.free()

    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")

    def vg(name):
        return mesh.vertex_groups.get(name) or mesh.vertex_groups.new(name=name)

    # Bone-heat often fails on remeshed AI models. Missed vertices get soft weights from
    # the bones closest to them (inverse-distance blend), so joints still bend smoothly.
    segs = {n: (Vector(h), Vector(t)) for n, (h, t, _) in bones.items() if n != "root"}
    fixed = 0
    for v in mesh.data.vertices:
        if sum(g.weight for g in v.groups) > 1e-3:
            continue
        ds = sorted((_seg_dist(v.co, a, b), n) for n, (a, b) in segs.items())
        near = [(d, n) for d, n in ds[:3] if d <= ds[0][0] * 1.5 + 1e-4]
        ws = [1.0 / (d + 1e-4) ** 3 for d, _ in near]
        tot = sum(ws)
        for (d, n), w in zip(near, ws):
            vg(n).add([v.index], w / tot, "REPLACE")
        fixed += 1

    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    if not rigid:
        bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
        bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5, repeat=2)
        bpy.ops.object.vertex_group_normalize_all(lock_active=False)
        bpy.ops.object.mode_set(mode="OBJECT")
    else:
        names = {g.index: g.name for g in mesh.vertex_groups}
        for v in mesh.data.vertices:
            if not v.groups:
                continue
            top = max(v.groups, key=lambda g: g.weight).group
            for g in list(v.groups):
                if g.group != top:
                    mesh.vertex_groups[names[g.group]].remove([v.index])
            mesh.vertex_groups[names[top]].add([v.index], 1.0, "REPLACE")

    pinned = 0
    if static_below is not None:
        root = vg("root")
        foot_segs = [segs[n] for n in feet if n in segs]

        def near_foot(co):
            flat = Vector((co.x, co.y, 0))
            return any(_seg_dist(flat, Vector((a.x, a.y, 0)), Vector((b.x, b.y, 0))) < feet_radius
                       for a, b in foot_segs)
        for v in mesh.data.vertices:
            if v.co.z < static_below and not near_foot(v.co):
                for g in list(v.groups):
                    mesh.vertex_groups[g.group].remove([v.index])
                root.add([v.index], 1.0, "REPLACE")
                pinned += 1
    print(f"[rig] bound {len(mesh.data.vertices)} verts ({fixed} soft-weighted by nearby bones, "
          f"{pinned} pinned to ground{', rigid' if rigid else ''})")


def apply_pose(arm, pose):
    for pb in arm.pose.bones:
        q = Quaternion()
        for axis, deg in pose.get(pb.name, []):
            q = Quaternion(AXIS[axis], math.radians(deg)) @ q
        rest = pb.bone.matrix_local.to_3x3().to_quaternion()
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = rest.inverted() @ q @ rest
        pb.location = (0, 0, 0)
    if "hips" in arm.pose.bones:
        hips = arm.pose.bones["hips"]
        off = Vector(pose.get("hips_offset", (0, 0, 0)))
        hips.location = hips.bone.matrix_local.to_3x3().inverted() @ off


def bake_actions(arm, anims):
    """anims: {name: (frames, loop, fn(frame) -> Pose)}"""
    arm.animation_data_create()
    for name, (frames, loop, fn) in anims.items():
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        arm.animation_data.action = act
        keys = list(range(0, frames + 1, 2))
        if keys[-1] != frames:
            keys.append(frames)
        for f in keys:
            apply_pose(arm, fn(0 if (loop and f == frames) else f))
            for pb in arm.pose.bones:
                pb.keyframe_insert("rotation_quaternion", frame=f)
                pb.keyframe_insert("location", frame=f)
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, act)
        arm.animation_data.action = None
    print(f"[rig] baked {len(anims)} animations: {', '.join(anims)}")


def export(mesh, arm, out):
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    arm.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True,
                              export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_skins=True, export_draco_mesh_compression_enable=False)
    print("[rig] exported", out)


# ------------------------------------------------------------------ preview
def render_preview(arm, mesh, anims, out_dir, name, tile=200):
    """Contact sheets (front 3/4 and side): one row per animation, 4 frames each."""
    import numpy as np
    arm.animation_data.use_nla = False   # baked tracks would override our poses
    pts = [mesh.matrix_world @ Vector(c) for c in mesh.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    center, size = (lo + hi) / 2, max(hi - lo)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = sc.render.resolution_y = tile
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 1.5
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = size * 1.25
    sc.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    sc.collection.objects.link(sun)
    os.makedirs(out_dir, exist_ok=True)
    tmp = os.path.join(out_dir, "_tmp.png")
    for view, d in (("front", Vector((0.55, -1, 0.25))), ("side", Vector((1, 0, 0.1)))):
        cam.location = center + d.normalized() * size * 3
        cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
        rows = []
        for anim, (frames, loop, fn) in anims.items():
            row = []
            for k in range(4):
                apply_pose(arm, fn(int(frames * k / 4) if loop else int(frames * k / 3)))
                bpy.context.view_layer.update()
                sc.render.filepath = tmp
                bpy.ops.render.render(write_still=True)
                img = bpy.data.images.load(tmp)
                row.append(np.array(img.pixels[:]).reshape(tile, tile, 4))
                bpy.data.images.remove(img)
            rows.append(np.concatenate(row, axis=1))
        sheet = np.concatenate(rows[::-1], axis=0)
        h, w = sheet.shape[:2]
        out = bpy.data.images.new("sheet", w, h)
        out.pixels[:] = sheet.ravel()
        out.filepath_raw = os.path.join(out_dir, f"{name}_{view}.png")
        out.file_format = "PNG"
        out.save()
        print("[rig] preview:", out.filepath_raw, "| rows:", ", ".join(anims))
    os.remove(tmp)
    apply_pose(arm, Pose())
    arm.animation_data.use_nla = True
