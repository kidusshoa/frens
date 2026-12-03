"""Tiny helper for writing Godot .tscn map files from Python (see lowtown.py)."""
import math


def fmt(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, float):
        return ("%.4f" % v).rstrip("0").rstrip(".") if v != int(v) else str(int(v))
    return str(v)


def xform(x=0.0, y=0.0, z=0.0, rot=0.0, s=1.0):
    """Transform3D: position, yaw in degrees like Godot's rotation.y
    (0 = model front faces +Z, 90 = faces +X, 180 = faces -Z), uniform scale."""
    c, n = math.cos(math.radians(rot)) * s, math.sin(math.radians(rot)) * s
    vals = (c, 0, n, 0, s, 0, -n, 0, c, x, y, z)   # basis rows
    return "Transform3D(%s)" % ", ".join(fmt(float(v)) for v in vals)


def color(r, g, b, a=1.0):
    return "Color(%s, %s, %s, %s)" % tuple(fmt(float(v)) for v in (r, g, b, a))


def vec2(x, y):
    return "Vector2(%s, %s)" % (fmt(float(x)), fmt(float(y)))


def vec3(x, y, z):
    return "Vector3(%s, %s, %s)" % (fmt(float(x)), fmt(float(y)), fmt(float(z)))


def q(s):
    return '"%s"' % s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


class Scene:
    def __init__(self, root_name, root_script):
        self.ext = []      # (type, path, id)
        self.sub = []      # text blocks
        self.nodes = []    # text blocks
        self.names = {}    # parent -> set of names, to keep node names unique
        self.root_name = root_name
        self.script(root_script, "root_script")

    def _ext(self, typ, path, rid):
        if not any(e[2] == rid for e in self.ext):
            self.ext.append((typ, path, rid))
        return 'ExtResource("%s")' % rid

    def script(self, path, rid=None):
        rid = rid or path.rsplit("/", 1)[-1].replace(".gd", "")
        return self._ext("Script", path, rid)

    def model(self, name):
        return self._ext("PackedScene", "res://assets/models/%s.glb" % name, "m_" + name)

    def scene(self, path, rid):
        return self._ext("PackedScene", path, rid)

    def sub_resource(self, typ, rid, **props):
        lines = ['[sub_resource type="%s" id="%s"]' % (typ, rid)]
        lines += ["%s = %s" % (k, v) for k, v in props.items()]
        self.sub.append("\n".join(lines))
        return 'SubResource("%s")' % rid

    def unique(self, parent, name):
        used = self.names.setdefault(parent, set())
        base, n = name, 2
        while name in used:
            name = "%s%d" % (base, n)
            n += 1
        used.add(name)
        return name

    def node(self, name, typ, parent=".", instance=None, **props):
        """Adds a node; returns its path (for children). Values are written verbatim."""
        name = self.unique(parent, name)
        head = '[node name="%s"' % name
        head += ' type="%s"' % typ if typ else ""
        head += ' parent="%s"' % parent if parent is not None else ""
        head += " instance=%s" % instance if instance else ""
        lines = [head + "]"] + ["%s = %s" % (k, v) for k, v in props.items()]
        self.nodes.append("\n".join(lines))
        if parent is None:
            return "."
        return name if parent == "." else parent + "/" + name

    def write(self, path):
        out = ["[gd_scene format=3]", ""]
        out += ['[ext_resource type="%s" path="%s" id="%s"]' % e for e in self.ext]
        out.append("")
        for s in self.sub:
            out += [s, ""]
        for n in self.nodes:
            out += [n, ""]
        with open(path, "w") as f:
            f.write("\n".join(out))
        print("wrote", path, len(self.nodes), "nodes")
