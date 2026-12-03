"""
Build simple low-poly hand-held weapons (placeholders until proper isolated models exist).
The generated Meshy/Tripo weapons are fused into rock dioramas: those are used as world pickups.

  /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/make_weapons.py

Convention (so Godot can attach them to Fren's hand): the grip is at the origin,
the blade/barrel points along Blender -Y (= +Z "forward" in Godot), and up is +Z (= +Y in Godot).
"""
import bpy, os

OUT = "game/assets/models"


def mat(name, color, metal=0.0, rough=0.6, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 3.0
    return m


def box(name, size, loc, material, taper=None):
    """Box with size (x, y, z) centered at loc. taper scales the -Y end (for blade tips)."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if taper:
        for v in o.data.vertices:
            if v.co.y < 0:
                v.co.x *= taper[0]
                v.co.z *= taper[1]
    o.data.materials.append(material)
    return o


def cyl(name, r, depth, loc, material, axis="Y"):
    rot = {"Y": (1.5708, 0, 0), "X": (0, 1.5708, 0), "Z": (0, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=r, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(material)
    return o


def export(name, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    bpy.ops.object.shade_flat()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                              use_selection=True)
    print("[weapons] exported", name)
    bpy.data.objects.remove(o, do_unlink=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
steel = mat("steel", (0.62, 0.65, 0.7), metal=0.9, rough=0.3)
leather = mat("leather", (0.25, 0.13, 0.07), rough=0.8)
gold = mat("gold", (0.85, 0.65, 0.2), metal=1.0, rough=0.35)
spirit = mat("spirit_blade", (0.75, 0.95, 1.0), metal=0.6, rough=0.2, emit=(0.35, 0.85, 1.0))
gunmetal = mat("gunmetal", (0.12, 0.13, 0.15), metal=0.8, rough=0.45)
grip = mat("grip", (0.18, 0.12, 0.08), rough=0.9)

# Dagger: 0.3 m
export("weapon_dagger", [
    cyl("handle", 0.016, 0.09, (0, 0.0, 0), leather),
    box("guard", (0.08, 0.016, 0.02), (0, -0.05, 0), gold),
    box("blade", (0.035, 0.2, 0.008), (0, -0.155, 0), steel, taper=(0.35, 0.8)),
    box("pommel", (0.028, 0.02, 0.028), (0, 0.05, 0), gold),
])

# Sword of the Spirit: 0.75 m, glowing blade
export("weapon_sword", [
    cyl("handle", 0.018, 0.13, (0, 0.0, 0), leather),
    box("guard", (0.16, 0.022, 0.03), (0, -0.075, 0), gold),
    box("blade", (0.05, 0.56, 0.01), (0, -0.365, 0), spirit, taper=(0.35, 0.8)),
    box("pommel", (0.035, 0.03, 0.035), (0, 0.075, 0), gold),
])

# Handgun: 0.2 m, grip at origin, barrel forward
export("weapon_handgun", [
    box("slide", (0.03, 0.19, 0.04), (0, -0.065, 0.055), gunmetal),
    box("frame", (0.028, 0.15, 0.025), (0, -0.05, 0.025), gunmetal),
    box("grip", (0.028, 0.045, 0.1), (0, 0.0, -0.02), grip),
    box("trigger_guard", (0.008, 0.04, 0.025), (0, -0.04, 0.0), gunmetal),
])

# Hunting rifle: ~1.05 m, grip at origin, barrel forward (-Y), stock back (+Y), scope on top.
wood = mat("rifle_wood", (0.32, 0.18, 0.09), rough=0.7)
tape = mat("tape", (0.55, 0.5, 0.4), rough=0.95)
export("weapon_rifle", [
    box("stock", (0.04, 0.32, 0.09), (0, 0.2, -0.01), wood, taper=(1.0, 1.3)),
    box("grip", (0.035, 0.05, 0.09), (0, 0.02, -0.02), wood),
    box("receiver", (0.045, 0.22, 0.06), (0, -0.1, 0.04), gunmetal),
    box("forend", (0.045, 0.28, 0.045), (0, -0.33, 0.025), wood),
    box("wrap", (0.05, 0.06, 0.05), (0, -0.3, 0.025), tape),
    box("wrap2", (0.045, 0.05, 0.1), (0, 0.15, -0.01), tape),
    cyl("barrel", 0.011, 0.55, (0, -0.48, 0.055), gunmetal),
    cyl("scope", 0.018, 0.24, (0, -0.1, 0.1), gunmetal),
    cyl("scope_lens", 0.024, 0.04, (0, -0.22, 0.1), gunmetal),
])
