"""
Batch-optimize raw Meshy/Tripo GLBs for mobile (Godot).

For each model listed in asset_targets.json:
  1. import GLB
  2. join meshes, merge duplicate vertices
  3. decimate to the target triangle count; if the mesh's topology blocks that,
     voxel-remesh + re-UV + bake the original colors onto a new texture
  4. scale to a real-world height (meters), origin at bottom-center
  5. downscale textures
  6. export GLB (no Draco, because Godot can't import Draco)

Usage (from the repo root):
  /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/optimize_glb.py -- \
      --src assets/3d --out game/assets/models [--only fren robot] [--force] [--shard 0/3]
"""
import bpy, bmesh, json, os, sys, time, argparse, struct
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
VOXEL_STEPS = 160   # remesh grid along the longest side; higher = more detail, much slower


def glb_generator(path):
    """Read the 'generator' string from a GLB header without importing it."""
    with open(path, "rb") as f:
        f.read(12)
        clen, _ = struct.unpack("<II", f.read(8))
        return json.loads(f.read(clen)).get("asset", {}).get("generator", "")


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--src", default="assets/3d")
    p.add_argument("--out", default="game/assets/models")
    p.add_argument("--targets", default=os.path.join(HERE, "asset_targets.json"))
    p.add_argument("--only", nargs="*", help="output names (e.g. fren robot_2) to process")
    p.add_argument("--force", action="store_true", help="re-export even if output exists")
    p.add_argument("--shard", default="0/1", help="i/n: process every n-th model (for parallel runs)")
    return p.parse_args(argv)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def tri_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def select_only(*objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[0]


def load_merged(src_path):
    """Import a GLB and return one joined mesh object with duplicate verts merged."""
    reset()
    bpy.ops.import_scene.gltf(filepath=src_path)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        raise RuntimeError("no mesh in file")
    select_only(*meshes)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    for o in list(bpy.context.scene.objects):
        if o is not obj:
            bpy.data.objects.remove(o, do_unlink=True)
    select_only(obj)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    # AI exports are split at every UV seam; weld so decimation sees connected surfaces
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def collapse(obj, target):
    """Collapse-decimate toward target; repeats because messy meshes stop short."""
    select_only(obj)
    current = tri_count(obj)
    for _ in range(5):
        if current <= target * 1.1:
            break
        mod = obj.modifiers.new("decimate", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = target / current
        bpy.ops.object.modifier_apply(modifier=mod.name)
        new = tri_count(obj)
        stalled = new > current * 0.9
        current = new
        if stalled:
            break
    return current


def remesh_and_bake(hi, target, tex):
    """Fallback for meshes full of holes/handles that collapse can't simplify:
    voxel-remesh a copy into a clean surface, decimate it, unwrap it, and bake
    the original's colors onto a single new texture."""
    size = max(hi.dimensions)
    lo = hi.copy()
    lo.data = hi.data.copy()
    lo.data.materials.clear()
    bpy.context.scene.collection.objects.link(lo)

    select_only(lo)
    rm = lo.modifiers.new("remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = size / VOXEL_STEPS
    bpy.ops.object.modifier_apply(modifier=rm.name)
    collapse(lo, target)

    while lo.data.uv_layers:
        lo.data.uv_layers.remove(lo.data.uv_layers[0])
    lo.data.uv_layers.new(name="UVMap")
    select_only(lo)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")

    img = bpy.data.images.new("albedo", tex, tex)
    mat = bpy.data.materials.new("baked")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.85
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = img
    nt.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    nt.nodes.active = node
    lo.data.materials.append(mat)

    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 1
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "METAL"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = True
        sc.cycles.device = "GPU"
    except Exception:
        pass
    select_only(hi, lo, active=lo)
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, use_selected_to_active=True,
                        cage_extrusion=size * 0.01, max_ray_distance=size * 0.05, margin=8)
    img.pack()
    bpy.data.objects.remove(hi, do_unlink=True)
    return lo


def process(src_path, out_path, cfg):
    target, tex = cfg["tris"], cfg["tex"]
    obj = load_merged(src_path)
    before = tri_count(obj)
    method = "collapse"
    # Tripo meshes are full of tiny holes that block collapse every time, so skip the attempt.
    if "Tripo" in glb_generator(src_path):
        obj = remesh_and_bake(obj, target, tex)
        method = "remesh+bake"
    elif collapse(obj, target) > target * 1.5:
        # topology blocked decimation: start over from the source and rebuild
        obj = remesh_and_bake(load_merged(src_path), target, tex)
        method = "remesh+bake"
    else:
        for img in bpy.data.images:
            w, h = img.size
            if w > tex or h > tex:
                img.scale(min(w, tex), min(h, tex))
    after = tri_count(obj)

    # Real-world scale (Blender is Z-up after glTF import), origin at bottom-center
    select_only(obj)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    xs, ys, zs = zip(*(v.co for v in obj.data.vertices))
    height = max(zs) - min(zs)
    if height > 0:
        s = cfg["height_m"] / height
        center_bottom = Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, min(zs)))
        for v in obj.data.vertices:
            v.co = (v.co - center_bottom) * s
    obj.location = (0, 0, 0)
    obj.name = cfg["out"]

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_image_format="AUTO",
        export_draco_mesh_compression_enable=False,
        export_apply=True,
    )
    return before, after, method


def main():
    a = parse_args()
    targets = json.load(open(a.targets))
    done, failed = 0, []
    shard_i, shard_n = map(int, a.shard.split("/"))
    for k, (fname, cfg) in enumerate(targets.items()):
        if k % shard_n != shard_i:
            continue
        if a.only and cfg["out"] not in a.only:
            continue
        src = os.path.join(a.src, fname)
        out = os.path.join(a.out, cfg["out"] + ".glb")
        if not os.path.exists(src):
            print(f"[skip] missing source {src}")
            continue
        if os.path.exists(out) and not a.force:
            print(f"[skip] exists {out} (use --force)")
            continue
        t0 = time.time()
        try:
            before, after, method = process(src, out, cfg)
            mb = os.path.getsize(out) / 1e6
            print(f"[ok] {cfg['out']}: {before:,} -> {after:,} tris ({method}), {mb:.1f} MB, {time.time()-t0:.0f}s")
            done += 1
        except Exception as e:
            print(f"[FAIL] {fname}: {e}")
            failed.append(fname)
    print(f"done={done} failed={len(failed)} {failed}")


main()
