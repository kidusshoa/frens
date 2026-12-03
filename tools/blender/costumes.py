"""
Costume variants of Fren for the other frens (caged, freed, the hub crowd).
Used by rig_fren.py:  --costume pod|beanie|rain|scarf  --out game/assets/models/fren_<costume>_animated.glb

A costume = the hoodie and shorts recolored in the texture (by hue, so the green skin and the
eyes stay) + one accessory mesh, joined in after skinning and riding one bone rigidly.
Fren model facts: head is ~0.52 m wide at z 0.9-1.0, eyes bulge on top (z 1.0-1.2, front y -0.22).
"""
import bpy, bmesh, math
import numpy as np
from mathutils import Matrix, Vector

# hoodie: (hue 0-1, saturation scale, value scale); shorts likewise
COSTUMES = {
    "pod":    {"hoodie": (0.12, 0.08, 1.9), "shorts": (0.6, 0.1, 0.9), "acc": "visor"},
    "beanie": {"hoodie": (0.76, 0.75, 0.95), "shorts": (0.08, 0.15, 0.7), "acc": "beanie"},
    "rain":   {"hoodie": (0.13, 1.0, 1.35), "shorts": (0.07, 0.6, 0.6), "acc": "rain_hat"},
    "scarf":  {"hoodie": (0.5, 0.75, 0.85), "shorts": (0.11, 0.45, 1.1), "acc": "scarf"},
}


# ------------------------------------------------------------------ texture
def _rgb_to_hsv(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    rm, gm, bm = m & (mx == r), m & (mx == g) & (mx != r), m & (mx == b) & (mx != r) & (mx != g)
    h[rm] = ((g - b)[rm] / d[rm]) % 6
    h[gm] = (b - r)[gm] / d[gm] + 2
    h[bm] = (r - g)[bm] / d[bm] + 4
    h /= 6.0
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0)
    return h, s, mx


def _hsv_to_rgb(h, s, v):
    i = np.floor(h * 6).astype(int) % 6
    f = h * 6 - np.floor(h * 6)
    p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    choices = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]
    out = np.zeros(h.shape + (3,))
    for k, (a, b, c) in enumerate(choices):
        sel = i == k
        out[sel] = np.stack([a[sel], b[sel], c[sel]], -1)
    return out


def recolor(mesh, costume):
    """Replace the base color texture with a recolored copy (hoodie = reds, shorts = blues)."""
    c = COSTUMES[costume]
    mat = mesh.data.materials[0]
    tex_node = None
    for link in mat.node_tree.links:
        if link.to_node.type == "BSDF_PRINCIPLED" and link.to_socket.name == "Base Color":
            tex_node = link.from_node
    img = tex_node.image
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    hue, sat, val = _rgb_to_hsv(px[..., :3])
    colored = (sat > 0.3) & (val > 0.12)
    red = colored & ((hue < 0.05) | (hue > 0.93))
    blue = colored & (hue > 0.53) & (hue < 0.72)
    for mask, (th, ks, kv) in ((red, c["hoodie"]), (blue, c["shorts"])):
        nh = np.full(hue.shape, th)
        rgb = _hsv_to_rgb(nh, np.clip(sat * ks, 0, 1), np.clip(val * kv, 0, 1))
        px[..., :3][mask] = rgb[mask]
    new = bpy.data.images.new("fren_%s_base" % costume, w, h, alpha=True)
    new.pixels = px.ravel()
    new.pack()
    tex_node.image = new
    print("[costume] recolored %d hoodie px, %d shorts px" % (red.sum(), blue.sum()))


# ------------------------------------------------------------------ accessories
def _mat(name, color, emit=None, rough=0.8):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 3.0
    return m


class _Acc:
    """Builds one accessory object out of primitives, one material per part."""

    def __init__(self, name):
        self.bm = bmesh.new()
        self.mats = []
        self.name = name

    def _tag(self, verts, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        idx = self.mats.index(mat)
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = idx

    def sphere(self, r, at, scale, mat, cut_below=None):
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=16, v_segments=10, radius=r,
                                        matrix=Matrix.Translation(at) @ Matrix.Diagonal((*scale, 1)))
        verts = res["verts"]
        if cut_below is not None:   # flatten the lower half into a dome
            for v in verts:
                v.co.z = max(v.co.z, cut_below)
        self._tag(verts, mat)

    def cyl(self, r, depth, at, mat, r2=None, rot=Matrix.Identity(4), segs=16):
        res = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=segs, radius1=r,
                                    radius2=r if r2 is None else r2, depth=depth,
                                    matrix=Matrix.Translation(at) @ rot)
        self._tag(res["verts"], mat)

    def box(self, size, at, mat, rot=Matrix.Identity(4)):
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=Matrix.Translation(at) @ rot @ Matrix.Diagonal((*size, 1)))
        self._tag(res["verts"], mat)

    def torus(self, major, minor, at, scale, mat, segs=20):
        """Ring of short cylinders (a chunky low-poly torus)."""
        for k in range(segs):
            a0, a1 = 2 * math.pi * k / segs, 2 * math.pi * (k + 1) / segs
            p0 = Vector((math.cos(a0) * major * scale[0], math.sin(a0) * major * scale[1], 0))
            p1 = Vector((math.cos(a1) * major * scale[0], math.sin(a1) * major * scale[1], 0))
            mid, d = (p0 + p1) / 2, p1 - p0
            rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
            res = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=8, radius1=minor, radius2=minor,
                                        depth=d.length * 1.15, matrix=Matrix.Translation(at + mid) @ rot)
            self._tag(res["verts"], mat)

    def build(self):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        return o


def accessory(kind):
    a = _Acc(kind)
    if kind == "visor":   # the Feed's trance visor over the eyes
        shell = _mat("visor_shell", (0.06, 0.06, 0.08), rough=0.35)
        glow = _mat("visor_glow", (0.2, 0.9, 0.85), emit=(0.25, 0.95, 0.85))
        a.box((0.5, 0.12, 0.13), Vector((0, -0.17, 1.1)), shell)
        a.box((0.42, 0.02, 0.04), Vector((0, -0.235, 1.1)), glow)
        a.torus(0.215, 0.018, Vector((0, 0.0, 1.08)), (1.05, 1.0), shell)
    elif kind == "beanie":
        knit = _mat("beanie_knit", (0.75, 0.52, 0.12), rough=1.0)
        rib = _mat("beanie_rib", (0.6, 0.4, 0.08), rough=1.0)
        a.sphere(0.2, Vector((0, 0.07, 1.06)), (1.12, 0.95, 0.85), knit, cut_below=1.06 - 0.02)
        a.torus(0.215, 0.03, Vector((0, 0.07, 1.06)), (1.06, 0.92), rib)
        a.sphere(0.055, Vector((0, 0.1, 1.25)), (1, 1, 1), rib)
    elif kind == "rain_hat":
        rubber = _mat("rain_hat", (0.95, 0.72, 0.1), rough=0.35)
        tilt = Matrix.Rotation(math.radians(-14), 4, "X")   # brim tipped back, off the eyes
        a.cyl(0.33, 0.025, Vector((0, 0.08, 1.17)), rubber, rot=tilt, segs=20)
        a.sphere(0.17, Vector((0, 0.08, 1.17)), (1.05, 1.0, 0.9), rubber, cut_below=1.17)
    elif kind == "scarf":
        red = _mat("scarf_red", (0.6, 0.08, 0.06), rough=1.0)
        cream = _mat("scarf_cream", (0.85, 0.8, 0.65), rough=1.0)
        a.torus(0.235, 0.04, Vector((0, 0.01, 0.855)), (1.0, 0.95), red)
        tail = Matrix.Rotation(math.radians(8), 4, "Y")
        a.box((0.09, 0.035, 0.22), Vector((0.11, -0.235, 0.74)), red, rot=tail)
        for z in (0.79, 0.69):   # cream stripes on the hanging end
            a.box((0.095, 0.04, 0.025), Vector((0.11 + (0.79 - z) * 0.14, -0.236, z)), cream, rot=tail)
    return a.build()


def apply(mesh, costume):
    """Recolor Fren's texture and build the costume's accessory. Returns the accessory object;
    call attach() after skinning so the body's weights are exactly Fren's."""
    recolor(mesh, costume)
    return accessory(COSTUMES[costume]["acc"])


def attach(mesh, acc, costume):
    """Join the accessory into the skinned mesh, riding one bone rigidly (chest for scarves, else head)."""
    bone = "chest" if COSTUMES[costume]["acc"] == "scarf" else "head"
    acc.vertex_groups.new(name=bone).add(list(range(len(acc.data.vertices))), 1.0, "REPLACE")
    n = len(acc.data.vertices)
    bpy.ops.object.select_all(action="DESELECT")
    acc.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.join()   # groups merge by name, so the accessory lands in the bone's group
    print("[costume] attached %s (%d verts) to %s" % (costume, n, bone))
