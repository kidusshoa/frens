"""
Procedural kit for the old city (Lowtown, later the Rust Flats): ruined concrete blocks,
the Ascendancy's Comfy Pod housing, Feed screens, rubble, barriers, walls, road and sidewalk tiles.
Low-poly, flat-colored materials, built from boxes so it stays cheap on phones.

  /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/make_city.py [-- --only name,name]

Blender Z-up meters, origin at ground center; the front of every piece faces Blender -Y (= Godot +Z).
"""
import bpy, bmesh, math, os, random, sys
from mathutils import Matrix, Vector

OUT = "game/assets/models"
ONLY = None
if "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]
    if "--only" in a:
        ONLY = set(a[a.index("--only") + 1].split(","))

# --- Materials -------------------------------------------------------------

MATS = {}


def mat(name, color, metal=0.0, rough=0.9, emit=None, strength=2.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = strength
    MATS[name] = m


def make_materials():
    mat("concrete", (0.34, 0.33, 0.31))
    mat("concrete_dark", (0.2, 0.2, 0.19))
    mat("concrete_stain", (0.26, 0.25, 0.2))
    mat("interior", (0.015, 0.015, 0.02))
    mat("feed_glow", (0.2, 0.8, 0.75), emit=(0.25, 0.95, 0.85), strength=2.5)
    mat("warm_glow", (1.0, 0.6, 0.25), emit=(1.0, 0.55, 0.2), strength=2.5)
    mat("board", (0.24, 0.17, 0.1))
    mat("moss", (0.14, 0.22, 0.08))
    mat("rust", (0.33, 0.16, 0.08), metal=0.5, rough=0.8)
    mat("pod_shell", (0.6, 0.62, 0.64), rough=0.45)
    mat("pod_dark", (0.12, 0.13, 0.15), metal=0.6, rough=0.4)
    mat("ascend_red", (0.9, 0.1, 0.08), emit=(1.0, 0.08, 0.05), strength=3.0)
    mat("screen", (0.03, 0.12, 0.12), emit=(0.05, 0.3, 0.3), strength=1.5)
    mat("asphalt", (0.07, 0.07, 0.075), rough=0.95)
    mat("asphalt_crack", (0.025, 0.025, 0.028))
    mat("paint", (0.5, 0.46, 0.3))
    mat("sidewalk", (0.27, 0.27, 0.26))


# --- Builder: everything goes into one bmesh per model --------------------

class Piece:
    def __init__(self, name, seed=0):
        self.name = name
        self.bm = bmesh.new()
        self.mat_names = []
        self.rng = random.Random(seed)

    def _mi(self, m):
        if m not in self.mat_names:
            self.mat_names.append(m)
        return self.mat_names.index(m)

    def box(self, size, center, m, rot=(0, 0, 0), taper_top=None):
        """Box of size (x, y, z) at center. rot in degrees (x, y, z). taper_top scales the top face."""
        M = (Matrix.Translation(Vector(center))
             @ Matrix.Rotation(math.radians(rot[2]), 4, "Z")
             @ Matrix.Rotation(math.radians(rot[1]), 4, "Y")
             @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
             @ Matrix.Diagonal((*size, 1)))
        r = bmesh.ops.create_cube(self.bm, size=1.0, matrix=Matrix.Identity(4))
        verts = r["verts"]
        if taper_top:
            for v in verts:
                if v.co.z > 0:
                    v.co.x *= taper_top[0]
                    v.co.y *= taper_top[1]
        bmesh.ops.transform(self.bm, matrix=M, verts=verts)
        idx = self._mi(m)
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = idx

    def cyl(self, r, depth, center, m, axis="Z", segs=10, r2=None):
        rot = {"Z": Matrix.Identity(4), "X": Matrix.Rotation(math.pi / 2, 4, "Y"),
               "Y": Matrix.Rotation(math.pi / 2, 4, "X")}[axis]
        res = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=segs, radius1=r,
                                    radius2=r if r2 is None else r2, depth=depth,
                                    matrix=Matrix.Translation(Vector(center)) @ rot)
        idx = self._mi(m)
        for f in {f for v in res["verts"] for f in v.link_faces}:
            f.material_index = idx

    def sphere(self, r, center, m, scale=(1, 1, 1)):
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=10, v_segments=6, radius=r,
                                        matrix=Matrix.Translation(Vector(center)) @ Matrix.Diagonal((*scale, 1)))
        idx = self._mi(m)
        for f in {f for v in res["verts"] for f in v.link_faces}:
            f.material_index = idx

    def export(self):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for n in self.mat_names:
            me.materials.append(MATS[n])
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, self.name + ".glb"), export_format="GLB",
                                  use_selection=True)
        print("[city] exported", self.name, len(me.polygons), "faces")
        bpy.data.objects.remove(o, do_unlink=True)


# --- Ruined apartment block -------------------------------------------------

def rubble(p, cx, cy, spread, n, base_z=0.0):
    for _ in range(n):
        s = p.rng.uniform(0.3, 1.1)
        p.box((s, s * p.rng.uniform(0.5, 1.2), s * p.rng.uniform(0.3, 0.7)),
              (cx + p.rng.uniform(-spread, spread), cy + p.rng.uniform(-spread, spread), base_z + s * 0.15),
              p.rng.choice(["concrete", "concrete_dark", "concrete_stain"]),
              rot=(p.rng.uniform(-25, 25), p.rng.uniform(-25, 25), p.rng.uniform(0, 90)))
    for _ in range(n // 3):
        p.cyl(0.02, p.rng.uniform(0.8, 1.6), (cx + p.rng.uniform(-spread, spread),
              cy + p.rng.uniform(-spread, spread), base_z + 0.4), "rust", axis=p.rng.choice("XY"), segs=4)


def apartment(name, w, d, floors, seed, broken_corner=True, shop_floor=True):
    p = Piece(name, seed)
    rng = p.rng
    fh, t = 3.2, 0.3
    # Broken corner: upper floors missing on the +X side.
    cut_floor = floors - rng.randint(1, 2) if broken_corner else floors
    cut_x = w * rng.uniform(0.05, 0.3)

    def missing(x, f):
        return f >= cut_floor and x > cut_x

    # Dark interior so open windows read as rooms, not see-through holes.
    p.box((w - 2 * t - 0.1, d - 2 * t - 0.1, cut_floor * fh - 0.2), (0, 0, cut_floor * fh / 2), "interior")
    for f in range(floors):   # floor slabs show as bands in the facade
        for x0, x1 in ((-w / 2, min(cut_x, w / 2)), (cut_x, w / 2)):
            if x1 <= x0 or missing((x0 + x1) / 2, f + 1) and f + 1 < floors:
                continue
            if f > 0 and missing((x0 + x1) / 2, f):
                continue
            p.box((x1 - x0, d, 0.25), ((x0 + x1) / 2, 0, f * fh), "concrete_dark")

    def facade(length, place, f, along_x):
        """One floor of one wall. place(u, z, size_u, size_z) -> (center, size)."""
        n = max(2, int(length / 3.2))
        ww, z0 = 1.4, f * fh
        ground = f == 0 and shop_floor

        def put(u0, u1, z_lo, z_hi, m):
            if u1 - u0 < 0.02:
                return
            c, s = place((u0 + u1) / 2, (z_lo + z_hi) / 2, u1 - u0, z_hi - z_lo)
            if along_x and missing(c[0], f):
                return
            if not along_x and missing(c[0], f):
                return
            p.box(s, c, m)

        stain = lambda: rng.choice(["concrete", "concrete", "concrete_stain", "concrete_dark"])
        if ground:   # shopfront: wide openings with rusty shutters or darkness
            put(-length / 2, -length / 2 + 0.8, z0, z0 + fh, stain())
            put(length / 2 - 0.8, length / 2, z0, z0 + fh, stain())
            put(-length / 2 + 0.8, length / 2 - 0.8, z0 + 2.5, z0 + fh, "concrete_dark")
            if rng.random() < 0.6:
                put(-length / 2 + 0.8, length / 2 - 0.8, z0 + rng.uniform(0.6, 2.4), z0 + 2.5, "rust")
            return
        put(-length / 2, length / 2, z0, z0 + 1.0, stain())          # under the windows
        put(-length / 2, length / 2, z0 + 2.6, z0 + fh, stain())      # above the windows
        edges = [-length / 2] + [x for k in range(n) for x in
                                 (-length / 2 + (k + 0.5) * length / n - ww / 2,
                                  -length / 2 + (k + 0.5) * length / n + ww / 2)] + [length / 2]
        for k in range(0, len(edges), 2):                            # piers between windows
            put(edges[k], edges[k + 1], z0 + 1.0, z0 + 2.6, stain())
        for k in range(n):                                           # what fills each window
            u0, u1 = edges[2 * k + 1], edges[2 * k + 2]
            roll = rng.random()
            if roll < 0.18:
                for b in range(3):
                    zb = z0 + 1.2 + b * 0.45
                    c, s = place((u0 + u1) / 2, zb, ww * 1.1, 0.25)
                    if not missing(c[0], f):
                        p.box((s[0], s[1] * 1.6, s[2]) if along_x else (s[0] * 1.6, s[1], s[2]), c, "board")
            elif roll < 0.25:
                c, s = place((u0 + u1) / 2, z0 + 1.8, ww, 1.6)
                if not missing(c[0], f):
                    pane = (s[0], 0.1, s[2]) if along_x else (0.1, s[1], s[2])
                    p.box(pane, c, "feed_glow" if rng.random() < 0.7 else "warm_glow")

    for f in range(floors):
        facade(w, lambda u, z, su, sz: ((u, -d / 2 + t / 2, z), (su, t, sz)), f, True)    # front
        facade(w, lambda u, z, su, sz: ((-u, d / 2 - t / 2, z), (su, t, sz)), f, True)    # back
        facade(d, lambda u, z, su, sz: ((-w / 2 + t / 2, u, z), (t, su, sz)), f, False)   # left
        if not (broken_corner and f >= cut_floor):
            facade(d, lambda u, z, su, sz: ((w / 2 - t / 2, -u, z), (t, su, sz)), f, False)

    # Roof of the intact part: parapet, moss, junk; broken part gets jagged stubs + rebar.
    top = floors * fh
    for x0, x1, z in ((-w / 2, cut_x, top), (cut_x, w / 2, cut_floor * fh)):
        if x1 <= x0:
            continue
        p.box((x1 - x0, d, 0.3), ((x0 + x1) / 2, 0, z), "concrete_dark")
        for _ in range(int((x1 - x0) * d / 12)):
            p.box((rng.uniform(1, 3), rng.uniform(0.6, 2), 0.08),
                  (rng.uniform(x0 + 1, x1 - 1), rng.uniform(-d / 2 + 1, d / 2 - 1), z + 0.18), "moss")
    for side in (-1, 1):
        p.box((cut_x + w / 2, 0.25, 0.9), ((cut_x - w / 2) / 2, side * (d / 2 - 0.12), top + 0.45), "concrete")
    if rng.random() < 0.7:   # rooftop water tank
        p.cyl(1.0, 1.8, (-w / 4, 0, top + 1.2), "rust", segs=10)
    if broken_corner:
        z = cut_floor * fh
        for _ in range(8):   # jagged stubs where the floors broke off
            p.box((0.4, 0.4, rng.uniform(0.5, 2.5)), (rng.uniform(cut_x, w / 2), rng.choice([-d / 2 + 0.2, d / 2 - 0.2]), z + 0.6),
                  "concrete", rot=(rng.uniform(-10, 10), rng.uniform(-10, 10), 0))
        for _ in range(10):
            p.cyl(0.025, rng.uniform(1, 2.5), (rng.uniform(cut_x, w / 2), rng.uniform(-d / 2, d / 2), z + 0.8),
                  "rust", segs=4)
        rubble(p, w / 2 + 1.5, -d / 4, 2.5, 18)   # fallen floors at the base
    # Moss creeping up from the ground, ivy streaks.
    for _ in range(6):
        s = rng.choice([-1, 1])
        p.box((rng.uniform(0.5, 1.5), 0.08, rng.uniform(2, 6)),
              (rng.uniform(-w / 2 + 1, w / 2 - 1), s * (d / 2 + 0.02), rng.uniform(1, 3)), "moss")
    p.export()


# --- Comfy Pod block: the Ascendancy's housing ----------------------------

def comfy_pod_block(name, cols, rows, seed):
    p = Piece(name, seed)
    rng = p.rng
    cw, ch, depth = 3.4, 2.8, 5.0
    w, h = cols * cw, rows * ch
    for c in range(cols + 1):   # concrete frame
        x = -w / 2 + c * cw
        p.box((0.4, depth, h + 0.4), (x, 0, h / 2 + 0.2), "concrete")
    for r in range(rows + 1):
        p.box((w + 0.4, depth, 0.35), (0, 0, r * ch + 0.2), "concrete_dark")
        if r > 0:   # walkway in front of each level
            p.box((w + 0.4, 1.2, 0.15), (0, -depth / 2 - 0.6, r * ch + 0.2), "rust")
            p.box((w + 0.4, 0.05, 0.9), (0, -depth / 2 - 1.18, r * ch + 0.7), "rust")
    p.box((w, 0.3, h), (0, depth / 2 - 0.15, h / 2 + 0.2), "concrete_dark")   # back wall
    for r in range(rows):
        for c in range(cols):
            x = -w / 2 + (c + 0.5) * cw
            z = r * ch + 0.37 + 1.15
            fren_pod = r == 0 and c == 0
            # Pod: a capsule lying front-to-back, its round window facing the street.
            p.cyl(1.1, depth - 1.2, (x, 0.3, z), "pod_shell", axis="Y", segs=12)
            p.sphere(1.1, (x, -depth / 2 + 0.9, z), "pod_shell", scale=(1, 0.35, 1))
            lit = rng.random()
            win = "pod_dark" if fren_pod else ("feed_glow" if lit < 0.75 else "pod_dark")
            p.cyl(0.6, 0.12, (x, -depth / 2 + 0.55, z), win, axis="Y", segs=12)
            p.box((1.6, 0.12, 0.12), (x, -depth / 2 + 0.7, z + 0.95), "ascend_red")   # status light
    # The Ascendancy's mark over the entrance: a red bar and an eye-like ring.
    p.box((w * 0.6, 0.2, 0.3), (0, -depth / 2 - 0.1, h + 0.9), "ascend_red")
    p.cyl(0.9, 0.2, (0, -depth / 2 - 0.1, h + 2.0), "ascend_red", axis="Y", segs=16)
    p.cyl(0.6, 0.25, (0, -depth / 2 - 0.15, h + 2.0), "concrete_dark", axis="Y", segs=16)
    p.box((0.3, 0.3, 2.2), (0, 0, h + 1.2), "concrete_dark")
    for side in (-1, 1):   # stairs up the side
        for s in range(int(h / 0.6)):
            p.box((1.2, 0.5, 0.2), (side * (w / 2 + 0.9), -depth / 2 + 0.4 + (s % 5) * 0.5, s * 0.6 + 0.1), "rust")
    rubble(p, w / 2 + 2, -depth, 1.5, 6)
    p.export()


# --- Street pieces ---------------------------------------------------------

def feed_screen(name, seed):
    """Billboard: posts, frame, glowing screen. Text is added in Godot (Label3D at y=6.8, z=+0.2)."""
    p = Piece(name, seed)
    for x in (-2.2, 2.2):
        p.box((0.35, 0.35, 5.0), (x, 0.3, 2.5), "rust")
    p.box((6.8, 0.4, 4.2), (0, 0.15, 6.8), "pod_dark")
    p.box((6.3, 0.1, 3.7), (0, -0.08, 6.8), "screen")
    p.box((6.8, 0.42, 0.15), (0, 0.15, 8.95), "ascend_red")
    p.box((0.5, 0.5, 0.5), (3.6, 0, 9.1), "ascend_red")   # eye-cam
    p.export()


def rubble_pile(name, seed):
    p = Piece(name, seed)
    rubble(p, 0, 0, 1.6, 26)
    for _ in range(8):   # bigger slabs leaning
        p.box((p.rng.uniform(1.5, 2.6), p.rng.uniform(1, 1.8), 0.25), (p.rng.uniform(-1, 1), p.rng.uniform(-1, 1), 0.5),
              "concrete", rot=(p.rng.uniform(-35, 35), p.rng.uniform(-35, 35), p.rng.uniform(0, 180)))
    p.export()


def street_barrier(name, seed):
    p = Piece(name, seed)
    p.box((3.0, 0.7, 0.95), (0, 0, 0.475), "concrete", taper_top=(1.0, 0.35))
    p.box((3.02, 0.1, 0.12), (0, -0.2, 0.55), "ascend_red", rot=(-20, 0, 0))
    p.box((3.02, 0.1, 0.12), (0, 0.2, 0.55), "ascend_red", rot=(20, 0, 0))
    p.export()


def broken_wall(name, seed):
    p = Piece(name, seed)
    x = -3.0
    while x < 3.0:
        wseg = p.rng.uniform(0.5, 1.0)
        hseg = p.rng.uniform(0.8, 3.0)
        p.box((wseg, 0.4, hseg), (x + wseg / 2, 0, hseg / 2), p.rng.choice(["concrete", "concrete_stain"]))
        if p.rng.random() < 0.4:
            p.box((wseg, 0.45, 0.15), (x + wseg / 2, 0, hseg), "moss")
        x += wseg
    rubble(p, 0, -0.8, 2.5, 8)
    p.export()


def road_tile(name, seed):
    """20 m of two-lane road (along Blender Y), cracked, with faded center dashes."""
    p = Piece(name, seed)
    p.box((8, 20, 0.04), (0, 0, 0.02), "asphalt")
    for k in range(5):
        if p.rng.random() < 0.7:
            p.box((0.18, 2.0, 0.01), (0, -8 + k * 4, 0.045), "paint")
    for _ in range(14):   # cracks
        p.box((p.rng.uniform(0.04, 0.08), p.rng.uniform(0.6, 2.5), 0.01),
              (p.rng.uniform(-3.5, 3.5), p.rng.uniform(-9.5, 9.5), 0.045), "asphalt_crack", rot=(0, 0, p.rng.uniform(0, 180)))
    p.export()


def sidewalk_tile(name, seed):
    """20 m of 3 m wide sidewalk (along Blender Y), slabs with gaps, weeds in the cracks."""
    p = Piece(name, seed)
    for k in range(10):
        if p.rng.random() < 0.08:
            continue
        p.box((2.9, 1.9, 0.06), (0, -9.5 + k * 2 + 0.5, 0.03), p.rng.choice(["sidewalk", "sidewalk", "concrete_stain"]),
              rot=(p.rng.uniform(-1, 1), p.rng.uniform(-1, 1), 0))
        if p.rng.random() < 0.3:
            p.box((p.rng.uniform(0.3, 1.2), 0.15, 0.08), (p.rng.uniform(-1, 1), -9.5 + k * 2 + 1.5, 0.05), "moss")
    p.box((0.2, 20, 0.15), (1.55, 0, 0.075), "concrete_dark")   # curb on the road side (+X)
    p.export()


# --- Build -------------------------------------------------------------------

BUILD = {
    "city_block_a": lambda: apartment("city_block_a", 14, 10, 5, 1),
    "city_block_b": lambda: apartment("city_block_b", 9, 9, 7, 2),
    "city_block_c": lambda: apartment("city_block_c", 18, 9, 2, 3, broken_corner=False),
    "city_block_d": lambda: apartment("city_block_d", 12, 12, 4, 4),
    "comfy_pod_block": lambda: comfy_pod_block("comfy_pod_block", 5, 3, 5),
    "feed_screen": lambda: feed_screen("feed_screen", 6),
    "rubble_pile": lambda: rubble_pile("rubble_pile", 7),
    "street_barrier": lambda: street_barrier("street_barrier", 8),
    "broken_wall": lambda: broken_wall("broken_wall", 9),
    "road_tile": lambda: road_tile("road_tile", 10),
    "sidewalk_tile": lambda: sidewalk_tile("sidewalk_tile", 11),
}

bpy.ops.wm.read_factory_settings(use_empty=True)
make_materials()
for n, fn in BUILD.items():
    if ONLY is None or n in ONLY:
        fn()
