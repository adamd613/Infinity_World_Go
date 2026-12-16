#!/usr/bin/env python3
"""
Splits each rigged character (godot_project/assets/overrides/<id>.glb, made by rig_humanoids_v2.py)
into a bare body and its held gear, so gear is modular in the game.

For each model:
  1. Held props (weapons, shields, books, instruments) are found the same way the rig found them:
     geometry outside every limb envelope that hangs off a hand, plus anything rigid to a hand
     beyond the fist. They are cut out of the body.
  2. The body gets a per-vertex region mask (vertex colour): R = skin, G = hair. The game
     recolours those regions for race, skin tone and hair colour, and the rest (the outfit)
     for clothing colours, on top of the model's own texture.
  3. Each prop is saved in its hand bone's local space, divided by the model's height, so it
     fits any body's hand: godot_project/assets/gear/props_<id>.glb, nodes "<id>__hand_R" etc.
  4. godot_project/assets/bodies/<id>.glb is the rigged, animated body without its props, and
     godot_project/assets/bodies/bodies.json records each body's height and what was cut.

Run:  blender -b --factory-startup -P tools/split_body_gear.py -- [--only id ...] [--preview DIR]
"""

from __future__ import annotations

import colorsys
import json
import math
import os
import sys

import bmesh  # type: ignore
import bpy  # type: ignore
import numpy as np  # type: ignore
from mathutils import Matrix, Vector  # type: ignore

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
SRC_DIR = os.path.join(REPO, "godot_project", "assets", "overrides")
BODY_DIR = os.path.join(REPO, "godot_project", "assets", "bodies")
GEAR_DIR = os.path.join(REPO, "godot_project", "assets", "gear")

# id: hooded (the hood would be recoloured as hair), frame, what the body reads as
BODIES = {
    "brannoc_ironvow": {"hood": False, "frame": "masculine", "label": "Ironclad"},
    "sable_wren": {"hood": True, "frame": "masculine", "label": "Hooded"},
    "ilyra_vey": {"hood": False, "frame": "feminine", "label": "Robed scholar"},
    "oswin_thale": {"hood": False, "frame": "masculine", "label": "Stout warden"},
    "kaelan_bramblethorne": {"hood": False, "frame": "masculine", "label": "Woodsman"},
    "lyra_featherquill": {"hood": False, "frame": "feminine", "label": "Wanderer"},
    "malakor_the_bound": {"hood": False, "frame": "masculine", "label": "Long coat"},
    "master_jian": {"hood": False, "frame": "masculine", "label": "Unarmoured"},
    "vampire_spawn": {"hood": False, "frame": "masculine", "label": "Aristocrat"},
    "mire_hag": {"hood": True, "frame": "feminine", "label": "Crone"},
}

ENVELOPE = {
    "DEF-hips": 0.17, "DEF-spine.001": 0.17, "DEF-spine.002": 0.17, "DEF-spine.003": 0.17,
    "DEF-neck": 0.09, "DEF-head": 0.09, "DEF-shoulder": 0.07, "DEF-upper_arm": 0.065,
    "DEF-forearm": 0.055, "DEF-hand": 0.045, "DEF-thigh": 0.085, "DEF-shin": 0.07,
    "DEF-foot": 0.05, "DEF-toe": 0.04,
}


def log(*a):
    print("[Split]", *a, flush=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def select_only(objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[0]


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(1e-9, ab.dot(ab))))
    return (a + ab * t - p).length


def bone_segments(arm, mesh):
    """Deform bone segments in the mesh's local space."""
    to_mesh = mesh.matrix_world.inverted() @ arm.matrix_world
    return {b.name: (to_mesh @ b.head_local, to_mesh @ b.tail_local) for b in arm.data.bones if b.name.startswith("DEF-")}


def find_props(mesh, arm, h):
    """Vertex index -> hand bone for every vertex of a held prop."""
    segs = bone_segments(arm, mesh)
    radius = {n: ENVELOPE.get(n.rsplit(".", 1)[0] if n.endswith((".L", ".R")) else n, 0.08) * h
              for n in segs if not n.startswith("DEF-f_") and "thumb" not in n}
    verts = mesh.data.vertices
    groups = {g.index: g.name for g in mesh.vertex_groups}
    outside = {}
    for v in verts:
        best, best_d, out = None, 1e9, True
        for n in radius:
            a, b = segs[n]
            d = seg_dist(v.co, a, b)
            if d < radius[n]:
                out = False
                break
            if d < best_d:
                best, best_d = n, d
        if out:
            outside[v.index] = best
    # Rigid to one hand and clear of the fist.
    for side in "LR":
        hand = f"DEF-hand.{side}"
        if hand not in segs:
            continue
        a, b = segs[hand]
        for v in verts:
            if v.index in outside:
                continue
            w = {groups[g.group]: g.weight for g in v.groups if g.weight > 0.001}
            if w.get(hand, 0.0) > 0.99 and seg_dist(v.co, a, b) > 0.065 * h:
                outside[v.index] = hand
    # AI meshes are split along every UV seam, so join coincident vertices as well as edges.
    adj = {i: [] for i in outside}
    for e in mesh.data.edges:
        a, b = e.vertices
        if a in adj and b in adj:
            adj[a].append(b)
            adj[b].append(a)
    cell = {}
    q = 0.003 * h
    for i in outside:
        co = verts[i].co
        key = (round(co.x / q), round(co.y / q), round(co.z / q))
        if key in cell:
            adj[i].append(cell[key])
            adj[cell[key]].append(i)
        else:
            cell[key] = i
    seen, props = set(), {}
    for start in outside:
        if start in seen:
            continue
        comp, stack = [], [start]
        seen.add(start)
        while stack:
            i = stack.pop()
            comp.append(i)
            for j in adj[i]:
                if j not in seen:
                    seen.add(j)
                    stack.append(j)
        if len(comp) < 30:
            continue
        votes = {}
        for i in comp:
            votes[outside[i]] = votes.get(outside[i], 0) + 1
        bone = max(votes, key=votes.get)
        if not bone.startswith(("DEF-hand", "DEF-forearm")):
            continue
        # Must actually move with that hand (not cloth that happens to hang nearby).
        hand = bone.replace("forearm", "hand")
        hidx = mesh.vertex_groups[hand].index if hand in mesh.vertex_groups else -1
        rigid = sum(1 for i in comp if any(g.group == hidx and g.weight > 0.9 for g in verts[i].groups))
        if rigid < 0.6 * len(comp):
            continue
        props.update({i: hand for i in comp})
        log("prop", hand, len(comp), "verts")
    props.update(find_shields(mesh, segs, h, props))
    props.update(find_poles(mesh, segs, h, props))
    return props


def find_poles(mesh, segs, h, already):
    """Staves and spears held upright: a thin column of geometry through a fist, reaching well
    above or below it, clear of the legs and torso."""
    verts = mesh.data.vertices
    out = {}
    others = [n for n in segs if n.startswith(("DEF-thigh", "DEF-shin", "DEF-foot", "DEF-spine", "DEF-hips", "DEF-upper_arm"))]
    for side in "LR":
        hand = f"DEF-hand.{side}"
        if hand not in segs or any(b == hand for b in already.values()):
            continue
        ha, hb = segs[hand]
        fa = segs[f"DEF-forearm.{side}"]
        grip = ha + (hb - ha) * 0.6
        near = [v for v in verts if v.index not in already
                and math.hypot(v.co.x - grip.x, v.co.y - grip.y) < 0.07 * h
                and abs(v.co.z - grip.z) > 0.12 * h]
        log("pole probe", side, len(near))
        if len(near) < 40:
            continue
        # The shaft may lean: fit a line through what was found and follow it.
        pts = np.array([tuple(v.co) for v in near])
        centre = np.median(pts, axis=0)
        _, _, vt = np.linalg.svd(pts - centre, full_matrices=False)
        axis = vt[0] / np.linalg.norm(vt[0])
        if abs(axis[2]) < 0.7:
            continue

        def off_axis(p):
            d = np.array(tuple(p)) - centre
            return float(np.linalg.norm(d - axis * d.dot(axis)))

        cx, cy = float(centre[0]), float(centre[1])
        col = []
        for v in verts:
            p = v.co
            if v.index in already:
                continue
            if off_axis(p) > 0.04 * h:
                continue
            if min(seg_dist(p, *fa), seg_dist(p, ha, hb)) < 0.035 * h:
                continue
            if any(seg_dist(p, *segs[n]) < 0.5 * ENVELOPE.get(n.rsplit(".", 1)[0] if n.endswith((".L", ".R")) else n, 0.08) * h for n in others):
                continue
            col.append(v.index)
        if not col:
            continue
        zs = [verts[i].co.z for i in col]
        tall = max(zs) - min(zs)
        log("pole column", side, len(col), round(tall / h, 2))
        if len(col) < 60 or tall < 0.5 * h:
            continue
        # The head of a staff is wider than the shaft: take what sits around its top and bottom.
        top, bot = max(zs), min(zs)
        for v in verts:
            p = v.co
            if v.index in already or v.index in col:
                continue
            if (p.z > top - 0.12 * h or p.z < bot + 0.05 * h) and p.z < top + 0.04 * h and p.z > bot - 0.04 * h and off_axis(p) < 0.08 * h:
                if not any(seg_dist(p, *segs[n]) < 0.9 * ENVELOPE.get(n.rsplit(".", 1)[0] if n.endswith((".L", ".R")) else n, 0.08) * h for n in others + ["DEF-head", "DEF-neck"] if n in segs):
                    col.append(v.index)
        out.update({i: hand for i in col})
        log("pole", side, len(col), "verts, tall", round(tall / h, 2))
    return out


def welded_islands(mesh, h, weld=True):
    """Connected pieces of the mesh, joining vertices that sit on top of each other."""
    verts = mesh.data.vertices
    par = list(range(len(verts)))

    def find(i):
        while par[i] != i:
            par[i] = par[par[i]]
            i = par[i]
        return i

    def union(a, b):
        ra, rb = find(a), find(b)
        if ra != rb:
            par[ra] = rb

    for e in mesh.data.edges:
        union(e.vertices[0], e.vertices[1])
    cell = {}
    q = 0.003 * h
    for v in (verts if weld else []):
        key = (round(v.co.x / q), round(v.co.y / q), round(v.co.z / q))
        if key in cell:
            union(v.index, cell[key])
        else:
            cell[key] = v.index
    out = {}
    for v in verts:
        out.setdefault(find(v.index), []).append(v.index)
    return list(out.values())


def find_shields(mesh, segs, h, already):
    """Shields and bucklers strapped to a forearm: a large piece that stands off the arm."""
    verts = mesh.data.vertices
    out = {}
    arm_bones = [n for n in segs if n.startswith(("DEF-forearm", "DEF-hand"))]
    body_bones = [n for n in segs if not n.startswith(("DEF-forearm", "DEF-hand", "DEF-f_", "DEF-thumb")) and "palm" not in n]
    isl = welded_islands(mesh, h, weld=False)
    log("islands", len(isl), sorted(len(c) for c in isl)[-6:])
    for comp in isl:
        if len(comp) < 100 or any(i in already for i in comp[:5]):
            continue
        near_arm, dist_sum, side_votes = 0, 0.0, {}
        for i in comp:
            p = verts[i].co
            da, bone = min((seg_dist(p, *segs[n]), n) for n in arm_bones)
            db = min(seg_dist(p, *segs[n]) for n in body_bones)
            if da < db:
                near_arm += 1
                dist_sum += da
                side_votes[bone[-1]] = side_votes.get(bone[-1], 0) + 1
        if near_arm < 0.6 * len(comp):
            continue
        mean = dist_sum / near_arm
        xs = [verts[i].co.x for i in comp]
        zs = [verts[i].co.z for i in comp]
        extent = max(max(xs) - min(xs), max(zs) - min(zs))
        if mean < 0.07 * h or extent < 0.18 * h:
            continue
        side = max(side_votes, key=side_votes.get)
        log("shield", side, len(comp), "verts, stands off", round(mean / h, 3))
        out.update({i: f"DEF-hand.{side}" for i in comp})
    # The rim, boss and straps are separate scraps: take whatever else sits inside the shield's
    # box and stands off the arm.
    for side in {b[-1] for b in out.values()}:
        hand = f"DEF-hand.{side}"
        pts = [verts[i].co for i, b in out.items() if b == hand]
        pad = 0.025 * h
        lo = Vector((min(p.x for p in pts) - pad, min(p.y for p in pts) - pad, min(p.z for p in pts) - pad))
        hi = Vector((max(p.x for p in pts) + pad, max(p.y for p in pts) + pad, max(p.z for p in pts) + pad))
        fa = segs[f"DEF-forearm.{side}"]
        ha = segs[hand]
        extra = 0
        for v in verts:
            p = v.co
            if v.index in out or v.index in already:
                continue
            if lo.x <= p.x <= hi.x and lo.y <= p.y <= hi.y and lo.z <= p.z <= hi.z:
                if min(seg_dist(p, *fa), seg_dist(p, *ha)) > 0.075 * h:
                    out[v.index] = hand
                    extra += 1
        log("shield scraps", side, extra)
    return out


def texture_of(mesh):
    for slot in mesh.material_slots:
        mat = slot.material
        if mat and mat.use_nodes:
            for n in mat.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image:
                    return n.image
    return None


def is_skin(rgb):
    r, g, b = rgb
    hh, s, v = colorsys.rgb_to_hsv(r, g, b)
    hue = hh * 360.0
    warm = hue < 48.0 or hue > 335.0
    return warm and 0.12 < s < 0.72 and v > 0.22 and r >= g


def region_mask(mesh, arm, h, hooded):
    """Per-vertex (skin, hair) from the texture colour, limited to the head and hands."""
    segs = bone_segments(arm, mesh)
    img = texture_of(mesh)
    me = mesh.data
    uv = me.uv_layers.active
    n = len(me.vertices)
    vert_uv = [None] * n
    if uv:
        for loop in me.loops:
            if vert_uv[loop.vertex_index] is None:
                vert_uv[loop.vertex_index] = uv.data[loop.index].uv.copy()
    px = None
    if img is not None:
        w, hgt = img.size
        px = np.array(img.pixels[:], dtype=np.float32).reshape(hgt, w, -1)
    head_a, head_b = segs["DEF-head"]
    neck_a, _ = segs["DEF-neck"]
    head_len = max((head_b - head_a).length, 0.06 * h)
    head_c = head_a + (head_b - head_a) * 0.5
    hands = [segs[f"DEF-hand.{s}"] for s in "LR" if f"DEF-hand.{s}" in segs]
    skin = np.zeros(n, dtype=np.float32)
    hair = np.zeros(n, dtype=np.float32)
    lums = {"skin": [], "hair": []}
    for v in me.vertices:
        p = v.co
        near_head = p.z > neck_a.z - 0.01 * h and (Vector((p.x, p.y, 0)) - Vector((head_c.x, head_c.y, 0))).length < 0.11 * h
        near_hand = any(seg_dist(p, a, b) < 0.06 * h for a, b in hands)
        if not (near_head or near_hand):
            continue
        col = None
        if px is not None and vert_uv[v.index] is not None:
            u, vv = vert_uv[v.index]
            x = int((u % 1.0) * (px.shape[1] - 1))
            y = int((vv % 1.0) * (px.shape[0] - 1))
            col = px[y, x, :3]
        if col is not None and is_skin(col):
            skin[v.index] = 1.0
            lums["skin"].append(float(col[0] * 0.299 + col[1] * 0.587 + col[2] * 0.114))
        elif near_head and not hooded and col is not None:
            # Above the brow, or behind the head centre (-y is forward): hair.
            above = p.z > head_a.z + head_len * 0.55
            behind = p.y > head_c.y + 0.01 * h and p.z > head_a.z - 0.02 * h
            if above or behind:
                hair[v.index] = 1.0
                lums["hair"].append(float(col[0] * 0.299 + col[1] * 0.587 + col[2] * 0.114))
    log(f"mask skin {int(skin.sum())} hair {int(hair.sum())} of {n}")
    # Texture colours are sRGB; the game recolours relative to each region's typical brightness.
    ref = {k: round(float(np.median(v)) if v else 0.4, 3) for k, v in lums.items()}
    return skin, hair, ref


def write_mask(mesh, skin, hair):
    me = mesh.data
    attr = me.color_attributes.new(name="Mask", type="BYTE_COLOR", domain="POINT")
    cols = np.zeros((len(me.vertices), 4), dtype=np.float32)
    cols[:, 0] = skin
    cols[:, 1] = hair
    cols[:, 3] = 1.0
    attr.data.foreach_set("color", cols.ravel())
    me.color_attributes.active_color = attr
    me.color_attributes.render_color_index = me.color_attributes.find("Mask")


def delete_verts(obj, keep_fn):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    doomed = [v for v in bm.verts if not keep_fn(v.index)]
    bmesh.ops.delete(bm, geom=doomed, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def process(asset_id, preview_dir=None):
    reset()
    src = os.path.join(SRC_DIR, f"{asset_id}.glb")
    bpy.ops.import_scene.gltf(filepath=src)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    mesh = max(meshes, key=lambda o: len(o.data.vertices))
    for o in meshes:
        if o is not mesh:
            log("dropping extra mesh", o.name, len(o.data.vertices))
            bpy.data.objects.remove(o)
    # Rest pose for every measurement.
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    zs = [(mesh.matrix_world @ v.co).z for v in mesh.data.vertices]
    h_world = max(zs) - min(zs)
    lz = [v.co.z for v in mesh.data.vertices]
    h = max(lz) - min(lz)
    log(asset_id, "height", round(h, 3), "verts", len(mesh.data.vertices))
    props = find_props(mesh, arm, h)
    skin, hair, lum_ref = region_mask(mesh, arm, h, BODIES[asset_id]["hood"])
    write_mask(mesh, skin, hair)

    # Props: one object per hand, in that hand bone's local space / model height.
    prop_names = []
    grips = {}
    os.makedirs(GEAR_DIR, exist_ok=True)
    sides = sorted(set(props.values()))
    prop_objs = []
    for hand in sides:
        dup = mesh.copy()
        dup.data = mesh.data.copy()
        bpy.context.scene.collection.objects.link(dup)
        idx = {i for i, b in props.items() if b == hand}
        delete_verts(dup, lambda i, idx=idx: i in idx)
        dup.modifiers.clear()
        dup.parent = None
        dup.vertex_groups.clear()
        bone = arm.data.bones[hand]
        # A hand frame every rig agrees on, whatever its bone roll: origin at the wrist, Y along the
        # forearm's direction, Z toward the character's front. The game rebuilds the same frame on
        # any body, so a piece cut from one hero sits the same way in another's hand.
        fore = arm.data.bones[hand.replace("hand", "forearm")]
        wrist = arm.matrix_world @ bone.head_local
        y_ax = ((arm.matrix_world @ bone.head_local) - (arm.matrix_world @ fore.head_local)).normalized()
        fwd = Vector((0.0, -1.0, 0.0))
        z_ax = (fwd - y_ax * fwd.dot(y_ax)).normalized()
        x_ax = y_ax.cross(z_ax)
        frame = Matrix((x_ax, y_ax, z_ax))  # rows: world -> frame coordinates
        to_frame = frame.to_4x4() @ Matrix.Translation(-wrist)
        # The exporter turns Blender (x, y, z) into glTF (x, z, -y); undo that so the file holds frame coordinates.
        k_inv = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
        dup.data.transform(Matrix.Scale(1.0 / h_world, 4) @ to_frame @ mesh.matrix_world)
        frame_pts = [v.co.copy() for v in dup.data.vertices]
        dup.data.transform(k_inv)
        dup.matrix_world = Matrix.Identity(4)
        for a in list(dup.data.color_attributes):
            dup.data.color_attributes.remove(a)
        dup.name = f"{asset_id}__{hand.replace('DEF-', '').replace('.', '_')}"
        prop_names.append(dup.name)
        prop_objs.append(dup)
        # Grip frame for kit weapons: the prop's long axis, and where it passes the fist.
        pts = np.array([tuple(p) for p in frame_pts])
        if len(pts) > 10:
            fist = np.array([0.0, bone.length * 0.55 / h_world, 0.0])
            c = pts.mean(axis=0)
            _, _, vt = np.linalg.svd(pts - c, full_matrices=False)
            ax = vt[0] / np.linalg.norm(vt[0])
            t = (pts - c) @ ax
            t_fist = float((fist - c) @ ax)
            if abs(t.max() - t_fist) < abs(t.min() - t_fist):
                ax, t, t_fist = -ax, -t, -t_fist
            grip = c + ax * t_fist

            def yup(v):  # already in hand-frame coordinates
                return [round(float(v[0]), 4), round(float(v[1]), 4), round(float(v[2]), 4)]

            grips[dup.name] = {"axis": yup(ax), "grip": yup(grip), "length": round(float(t.max() - t.min()), 3)}
    delete_verts(mesh, lambda i: i not in props)
    if props:
        # Scraps of a prop the cut missed float free of the body: drop small pieces far from any bone.
        segs = bone_segments(arm, mesh)
        core = [n for n in segs if not n.startswith(("DEF-f_", "DEF-thumb")) and "palm" not in n]
        doomed = set()
        for comp in welded_islands(mesh, h):
            if len(comp) > 400:
                continue
            c = sum((mesh.data.vertices[i].co for i in comp), Vector()) / len(comp)
            if min(seg_dist(c, *segs[n]) for n in core) > 0.11 * h:
                doomed.update(comp)
        if doomed:
            log("dropping", len(doomed), "stray prop verts")
            delete_verts(mesh, lambda i: i not in doomed)
    arm.data.pose_position = "POSE"

    # Fist scraps are not gear: keep pieces of real length only.
    keep = []
    for o in prop_objs:
        g = grips.get(o.name)
        if g and g["length"] >= 0.15 and len(o.data.vertices) >= 150:
            keep.append(o)
        else:
            grips.pop(o.name, None)
            prop_names.remove(o.name)
            bpy.data.objects.remove(o)
    prop_objs = keep
    # Props are small on screen: a 1024 copy of the texture is plenty.
    for o in prop_objs:
        for slot in o.material_slots:
            if slot.material and slot.material.users > 1:
                slot.material = slot.material.copy()
            mat = slot.material
            if mat and mat.use_nodes:
                for n in mat.node_tree.nodes:
                    if n.type == "TEX_IMAGE" and n.image and max(n.image.size) > 1024:
                        small = n.image.copy()
                        small.scale(1024, 1024)
                        n.image = small
    out_props = os.path.join(GEAR_DIR, f"props_{asset_id}.glb")
    if prop_objs:
        select_only(prop_objs)
        bpy.ops.export_scene.gltf(
            filepath=out_props, use_selection=True, export_format="GLB", export_yup=True,
            export_texcoords=True, export_normals=True, export_materials="EXPORT",
            export_animations=False, export_skins=False, export_vertex_color="NONE",
        )
        for o in prop_objs:
            bpy.data.objects.remove(o)
    elif os.path.exists(out_props):
        os.remove(out_props)

    os.makedirs(BODY_DIR, exist_ok=True)
    out_body = os.path.join(BODY_DIR, f"{asset_id}.glb")
    idle = next((a for a in bpy.data.actions if a.name.endswith("_idle")), None)
    if idle is not None:
        arm.animation_data_create()
        arm.animation_data.action = idle
    select_only([arm, mesh], arm)
    bpy.ops.export_scene.gltf(
        filepath=out_body, use_selection=True, export_format="GLB", export_yup=True,
        export_texcoords=True, export_normals=True, export_materials="EXPORT", export_skins=True,
        export_animations=True, export_animation_mode="ACTIONS", export_nla_strips=False,
        export_bake_animation=False, export_optimize_animation_size=True, export_def_bones=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False,
    )
    if preview_dir:
        render_preview(mesh, arm, asset_id, preview_dir)
    return {"height": round(h_world, 4), "props": prop_names, **BODIES[asset_id],
            "skinVerts": int(skin.sum()), "hairVerts": int(hair.sum()),
            "skinLum": lum_ref["skin"], "hairLum": lum_ref["hair"], "grips": grips}


def render_preview(mesh, arm, asset_id, out_dir):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "VERTEX"
    scene.render.resolution_x, scene.render.resolution_y = 300, 420
    arm.data.pose_position = "REST"
    cam_data = bpy.data.cameras.new("PrevCam")
    cam_data.type = "ORTHO"
    zs = [(mesh.matrix_world @ v.co).z for v in mesh.data.vertices]
    cam_data.ortho_scale = (max(zs) - min(zs)) * 1.25
    cam = bpy.data.objects.new("PrevCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.location = (0, -8, (max(zs) + min(zs)) / 2)
    cam.rotation_euler = (math.pi / 2, 0, 0)
    os.makedirs(out_dir, exist_ok=True)
    scene.render.filepath = os.path.join(out_dir, f"{asset_id}_mask.png")
    bpy.ops.render.render(write_still=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only, preview = [], None
    i = 0
    while i < len(argv):
        if argv[i] == "--only":
            i += 1
            while i < len(argv) and not argv[i].startswith("--"):
                only.append(argv[i])
                i += 1
            continue
        if argv[i] == "--preview":
            preview = argv[i + 1]
            i += 2
            continue
        i += 1
    meta_path = os.path.join(BODY_DIR, "bodies.json")
    meta = json.load(open(meta_path)) if os.path.isfile(meta_path) else {}
    for asset_id in BODIES:
        if only and asset_id not in only:
            continue
        meta[asset_id] = process(asset_id, preview)
    os.makedirs(BODY_DIR, exist_ok=True)
    with open(meta_path, "w") as f:
        json.dump(meta, f, indent=1, sort_keys=True)
    log("done", list(meta))


main()
