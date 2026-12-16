#!/usr/bin/env python3
"""
Humanoid re-rig pipeline (v2) for Infinity World Go.

For each raw static character mesh in tools/raw_fbx_backup this script:
  1. Fits the 53-bone skeleton of the CC0 Quaternius animation library to the mesh,
     using landmarks detected from the mesh (overridable in rig_landmarks.json).
  2. Skins the mesh with Blender's heat-diffusion weights, computed on a watertight
     voxel proxy and transferred back (AI meshes are non-manifold, so bone heat on
     the raw mesh fails). Props held far from the body become rigid to the hand.
  3. Retargets the library clips at full strength. Legs, spine and head match the
     source pose exactly; arms play relative to the mesh's own resting arm pose.
  4. Exports a GLB with clip names the Godot UnitController already understands.

Run:  blender -b --factory-startup -P tools/rig_humanoids_v2.py -- [--only id ...] [--preview DIR]
"""

from __future__ import annotations

import json
import math
import os
import sys

import bmesh  # type: ignore
import bpy  # type: ignore
from mathutils import Matrix, Quaternion, Vector  # type: ignore
from mathutils.bvhtree import BVHTree  # type: ignore

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
RAW_DIR = os.path.join(SCRIPT_DIR, "raw_fbx_backup")
LIB_PATH = os.path.join(SCRIPT_DIR, "mocap_library", "AnimationLibrary_Godot_Standard.gltf")
OUT_DIR = os.path.join(REPO, "godot_project", "assets", "overrides")
LANDMARKS_PATH = os.path.join(SCRIPT_DIR, "rig_landmarks.json")

HUMANOIDS = [
    "brannoc_ironvow", "sable_wren", "ilyra_vey", "oswin_thale", "kaelan_bramblethorne",
    "lyra_featherquill", "malakor_the_bound", "master_jian", "sepulcher_lich", "mind_flayer",
    "skeleton_warrior", "vampire_spawn", "mire_hag", "goblin_raider",
]

# (target clip suffix, library action, loops)
CLIPS = [
    ("idle", "Idle_Loop", True),
    ("idle_combat", "Sword_Idle", True),
    ("idle_glance", "Idle_Talking_Loop", True),
    ("idle_torch", "Idle_Torch_Loop", True),
    ("idle_sit", "Sitting_Idle_Loop", True),
    ("walk", "Walk_Loop", True),
    ("walk_formal", "Walk_Formal_Loop", True),
    ("run", "Jog_Fwd_Loop", True),
    ("sprint", "Sprint_Loop", True),
    ("crouch_idle", "Crouch_Idle_Loop", True),
    ("crouch_walk", "Crouch_Fwd_Loop", True),
    ("attack_melee", "Sword_Attack", False),
    ("attack_punch", "Punch_Cross", False),
    ("attack_jab", "Punch_Jab", False),
    ("shoot_bow", "Pistol_Shoot", False),
    ("cast_spell", "Spell_Simple_Shoot", False),
    ("cast_channel", "Spell_Simple_Idle_Loop", True),
    ("roll_dodge", "Roll", False),
    ("hit_flinch", "Hit_Chest", False),
    ("hit_head", "Hit_Head", False),
    ("death", "Death01", False),
    ("interact", "Interact", False),
    ("pickup", "PickUp_Table", False),
    ("jump_leap", "Jump_Start", False),
]

BODY = ["root", "DEF-hips", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"]
ARMS = ["DEF-shoulder", "DEF-upper_arm", "DEF-forearm", "DEF-hand"]
LEGS = ["DEF-thigh", "DEF-shin", "DEF-foot", "DEF-toe"]
# Bones that play relative to the mesh's own resting pose instead of matching the source exactly.
IDLE_REF = {f"{b}.{s}" for b in ARMS for s in "LR"}


def log(*a):
    print("[RigV2]", *a, flush=True)


# ---------------------------------------------------------------- scene helpers
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def select_only(objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[0]


def load_raw_mesh(asset_id):
    path = next(os.path.join(RAW_DIR, f) for f in os.listdir(RAW_DIR) if f.endswith(f"_SK_{asset_id}.fbx"))
    bpy.ops.import_scene.fbx(filepath=path)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    select_only(meshes)
    if len(meshes) > 1:
        bpy.ops.object.join()
    mesh = bpy.context.view_layer.objects.active
    mesh.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(mesh.data)
    bm.free()
    mesh.name = f"SK_{asset_id}_Mesh"
    # Ground the feet and center the torso on the origin.
    zs = [v.co.z for v in mesh.data.vertices]
    zmin, zmax = min(zs), max(zs)
    h = zmax - zmin
    # Center between the feet (props and capes skew any whole-body average).
    feet = [v.co for v in mesh.data.vertices if v.co.z - zmin < 0.08 * h]
    cl = clusters_1d([p.x for p in feet], 0.01 * h)
    cl = sorted(cl, key=len, reverse=True)[:2]
    cx = (median(cl[0]) + median(cl[-1])) * 0.5 if cl else 0.0
    # Robes can hide the feet; a per-model shift (fraction of height) fixes the center.
    if os.path.isfile(LANDMARKS_PATH):
        cx += json.load(open(LANDMARKS_PATH)).get(asset_id, {}).get("_center_x", 0.0) * h
    torso = [v.co.y for v in mesh.data.vertices if 0.6 * h < v.co.z - zmin < 0.8 * h and abs(v.co.x - cx) < 0.08 * h]
    cy = median(torso)
    for v in mesh.data.vertices:
        v.co -= Vector((cx, cy, zmin))
    mesh.data.update()
    return mesh, h


# ---------------------------------------------------------------- landmarks
def clusters_1d(values, gap):
    values = sorted(values)
    out, cur = [], [values[0]] if values else []
    for v in values[1:]:
        if v - cur[-1] > gap:
            out.append(cur)
            cur = [v]
        else:
            cur.append(v)
    if cur:
        out.append(cur)
    return out


def median(vals, default=0.0):
    vals = sorted(vals)
    return vals[len(vals) // 2] if vals else default


def detect_landmarks(mesh, h):
    pts = [v.co.copy() for v in mesh.data.vertices]

    def torso_y(z):
        sel = sorted(p.y for p in pts if abs(p.z - z) < 0.02 * h and abs(p.x) < 0.07 * h)
        if not sel:
            return 0.0
        return (sel[len(sel) // 20] + sel[-1 - len(sel) // 20]) * 0.5

    lm = {}
    # Body height: top of the head, ignoring staffs or banners raised above it.
    b = max((p.z for p in pts if abs(p.x) < 0.06 * h and abs(p.y) < 0.15 * h), default=h)
    for name, f in [("hips", 0.505), ("spine1", 0.575), ("spine2", 0.645), ("spine3", 0.72),
                    ("neck", 0.815), ("head", 0.86), ("head_top", 0.985)]:
        lm[name] = Vector((0.0, torso_y(f * b), f * b))
    for s, sign in (("L", 1.0), ("R", -1.0)):
        foot = [p for p in pts if p.z < 0.05 * h and 0.0 < sign * p.x < 0.11 * h and abs(p.y) < 0.15 * h]
        fx = median([p.x for p in foot], sign * 0.05 * h)
        lm[f"ankle_{s}"] = Vector((fx, median([p.y for p in foot]) + 0.01 * h, 0.055 * h))
        lm[f"toe_{s}"] = Vector((fx, min((p.y for p in foot), default=-0.1 * h) + 0.015 * h, 0.012 * h))
        lm[f"ball_{s}"] = lm[f"ankle_{s}"].lerp(lm[f"toe_{s}"], 0.6)
        lm[f"ball_{s}"].z = 0.012 * h
        kz = 0.275 * b
        knee_pts = [p for p in pts if abs(p.z - kz) < 0.015 * h and sign * p.x > 0.0 and abs(p.x) < 0.16 * h]
        kx = median([p.x for p in knee_pts], sign * 0.07 * h)
        ky = median([p.y for p in knee_pts], 0.0)
        lm[f"knee_{s}"] = Vector((kx, ky - 0.01 * h, kz))
        hip = Vector((sign * max(0.045 * h, abs(kx) * 0.8), lm["hips"].y, 0.505 * b))
        lm[f"hip_{s}"] = hip
        lm[f"clav_{s}"] = Vector((sign * 0.012 * h, lm["spine3"].y - 0.01 * h, 0.80 * b))
        sh = Vector((sign * 0.105 * h, torso_y(0.79 * b), 0.79 * b))
        lm[f"shoulder_{s}"] = sh
        # Arms: pick the slice cluster nearest the expected A-pose arm line.
        def arm_point(z, expect_x):
            sel = [p for p in pts if abs(p.z - z) < 0.012 * h and sign * p.x > 0.09 * h]
            if not sel:
                return Vector((sign * expect_x, sh.y, z))
            cl = clusters_1d([abs(p.x) for p in sel], 0.012 * h)
            best = min(cl, key=lambda c: abs(median(c) - expect_x))
            x = median(best)
            ys = [p.y for p in sel if abs(abs(p.x) - x) < 0.03 * h]
            return Vector((sign * x, median(ys, sh.y), z))
        lm[f"elbow_{s}"] = arm_point(0.625 * b, 0.15 * h)
        lm[f"wrist_{s}"] = arm_point(0.475 * b, 0.175 * h)
        wd = (lm[f"wrist_{s}"] - lm[f"elbow_{s}"]).normalized()
        lm[f"hand_end_{s}"] = lm[f"wrist_{s}"] + wd * 0.06 * h
    return lm


def apply_overrides(asset_id, lm, h, mesh=None):
    """Overrides are [x, y, z] fractions of height; a null keeps the detected value,
    except a null y on an arm joint, which is measured from the mesh around (x, z)."""
    if not os.path.isfile(LANDMARKS_PATH):
        return lm
    data = dict(json.load(open(LANDMARKS_PATH)).get(asset_id, {}))
    for k in list(data):
        if k.endswith("_L") and (k[:-2] + "_R") not in data and not k.startswith("_"):
            v = data[k]
            data[k[:-2] + "_R"] = [None if v[0] is None else -v[0], v[1], v[2]]
    pts = [v.co for v in mesh.data.vertices] if mesh else []
    for k, v in data.items():
        if k.startswith("_"):
            continue
        cur = lm.get(k, Vector((0, 0, 0)))
        vec = Vector([cur[i] if v[i] is None else v[i] * h for i in range(3)])
        if v[1] is None and v[0] is not None and pts:
            near = [p.y for p in pts if abs(p.x - vec.x) < 0.03 * h and abs(p.z - vec.z) < 0.03 * h]
            if near:
                near.sort()
                vec.y = (near[len(near) // 10] + near[-1 - len(near) // 10]) * 0.5
        lm[k] = vec
    for s in "LR":
        if f"hand_end_{s}" not in data:
            wd = (lm[f"wrist_{s}"] - lm[f"elbow_{s}"]).normalized()
            lm[f"hand_end_{s}"] = lm[f"wrist_{s}"] + wd * 0.06 * h
    return lm


# ---------------------------------------------------------------- skeleton
def import_library():
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=LIB_PATH)
    new = [o for o in bpy.data.objects if o not in before]
    src = next(o for o in new if o.type == "ARMATURE")
    for o in new:
        if o.type == "MESH":
            o.hide_render = True
            o.hide_set(True)
    src.name = "LibRig"
    return src


def target_joints(lm, s):
    return {
        "DEF-shoulder": (lm[f"clav_{s}"], lm[f"shoulder_{s}"]),
        "DEF-upper_arm": (lm[f"shoulder_{s}"], lm[f"elbow_{s}"]),
        "DEF-forearm": (lm[f"elbow_{s}"], lm[f"wrist_{s}"]),
        "DEF-hand": (lm[f"wrist_{s}"], lm[f"hand_end_{s}"]),
        "DEF-thigh": (lm[f"hip_{s}"], lm[f"knee_{s}"]),
        "DEF-shin": (lm[f"knee_{s}"], lm[f"ankle_{s}"]),
        "DEF-foot": (lm[f"ankle_{s}"], lm[f"ball_{s}"]),
        "DEF-toe": (lm[f"ball_{s}"], lm[f"toe_{s}"]),
    }


def build_target_armature(src, lm):
    lib_rest = {b.name: (b.head_local.copy(), b.tail_local.copy(), b.matrix_local.copy()) for b in src.data.bones}
    arm_data = src.data.copy()
    arm = bpy.data.objects.new("Armature", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    select_only([arm])
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones
    place = {
        "DEF-hips": (lm["hips"], lm["spine1"]),
        "DEF-spine.001": (lm["spine1"], lm["spine2"]),
        "DEF-spine.002": (lm["spine2"], lm["spine3"]),
        "DEF-spine.003": (lm["spine3"], lm["neck"]),
        "DEF-neck": (lm["neck"], lm["head"]),
        "DEF-head": (lm["head"], lm["head_top"]),
    }
    for s in "LR":
        for base, ht in target_joints(lm, s).items():
            place[f"{base}.{s}"] = ht
    # Hips bone points down/back in the library; keep the library direction but sit it on the pelvis.
    align = {}
    for name, (hd, tl) in place.items():
        b = eb[name]
        lh, lt, lmat = lib_rest[name]
        lib_dir = (lt - lh).normalized()
        new_dir = (tl - hd).normalized()
        if name == "DEF-hips":
            new_dir = lib_dir
            tl = hd + lib_dir * (tl - hd).length
        rot = lib_dir.rotation_difference(new_dir)
        align[name] = rot
        b.use_connect = False
        b.head = hd
        b.tail = tl
        b.align_roll(rot @ lmat.to_3x3().col[2])
    eb["root"].head = Vector((0, 0, 0))
    eb["root"].tail = Vector((0, lm["hips"].z, 0))
    # Fingers follow their hand: same offsets, rotated and scaled like the hand.
    for s in "LR":
        hand = f"DEF-hand.{s}"
        lh, lt, _ = lib_rest[hand]
        scale = (eb[hand].tail - eb[hand].head).length / max(1e-4, (lt - lh).length) * 0.6
        rot = align[hand]
        for b in eb:
            if b.name.startswith(("DEF-f_", "DEF-thumb")) and b.name.endswith(f".{s}"):
                fh, ft, fm = lib_rest[b.name]
                b.use_connect = False
                b.head = eb[hand].head + rot @ ((fh - lh) * scale)
                b.tail = eb[hand].head + rot @ ((ft - lh) * scale)
                b.align_roll(rot @ fm.to_3x3().col[2])
                align[b.name] = rot
    bpy.ops.object.mode_set(mode="OBJECT")
    for b in arm_data.bones:
        b.use_deform = b.name.startswith("DEF-") and not b.name.startswith(("DEF-f_", "DEF-thumb"))
    return arm, align


# ---------------------------------------------------------------- skin weights
def skin(mesh, arm, h):
    # Watertight proxy so heat weighting can solve every bone. Heat weighting sometimes
    # fails outright on a given voxel grid, so retry other sizes until the proxy is covered.
    proxy = None
    for vs in (0.011, 0.0095, 0.013, 0.008, 0.015):
        if proxy:
            bpy.data.objects.remove(proxy)
        proxy = mesh.copy()
        proxy.data = mesh.data.copy()
        proxy.name = "WeightProxy"
        proxy.parent = None
        bpy.context.scene.collection.objects.link(proxy)
        rm = proxy.modifiers.new("Voxel", "REMESH")
        rm.mode = "VOXEL"
        rm.voxel_size = vs * h
        rm.adaptivity = 0.0
        select_only([proxy])
        bpy.ops.object.modifier_apply(modifier="Voxel")
        select_only([proxy, arm], arm)
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
        covered = sum(1 for v in proxy.data.vertices if any(g.weight > 0.01 for g in v.groups))
        cov = covered / max(1, len(proxy.data.vertices))
        log(f"heat weights voxel {vs} coverage {cov:.3f}")
        if cov > 0.97:
            break
    proxy.parent = None
    proxy.modifiers.clear()
    # Transfer weights to the real mesh.
    mesh.vertex_groups.clear()
    for vg in proxy.vertex_groups:
        mesh.vertex_groups.new(name=vg.name)
    dt = mesh.modifiers.new("DT", "DATA_TRANSFER")
    dt.object = proxy
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "POLYINTERP_NEAREST"
    dt.layers_vgroup_select_src = "ALL"
    dt.layers_vgroup_select_dst = "NAME"
    select_only([mesh])
    bpy.ops.object.modifier_apply(modifier="DT")
    bpy.data.objects.remove(proxy)
    rigid = rigidify_props(mesh, arm, h)
    release_loose_cloth(mesh, arm, h, rigid)
    select_only([mesh])
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5, repeat=2)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    # Smoothing bleeds into prop edges; put held props back to fully rigid.
    for idx, gname in rigid.items():
        for g in list(mesh.data.vertices[idx].groups):
            mesh.vertex_groups[g.group].remove([idx])
        mesh.vertex_groups[gname].add([idx], 1.0, "REPLACE")
    mod = mesh.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    mesh.parent = arm


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(1e-9, ab.dot(ab))))
    return (a + ab * t - p).length


ENVELOPE = {
    "DEF-hips": 0.17, "DEF-spine.001": 0.17, "DEF-spine.002": 0.17, "DEF-spine.003": 0.17,
    "DEF-neck": 0.09, "DEF-head": 0.09, "DEF-shoulder": 0.07, "DEF-upper_arm": 0.065,
    "DEF-forearm": 0.055, "DEF-hand": 0.045, "DEF-thigh": 0.085, "DEF-shin": 0.07,
    "DEF-foot": 0.05, "DEF-toe": 0.04,
}


def rigidify_props(mesh, arm, h):
    """Weapons and shields: geometry outside every limb envelope, connected and
    closest to one arm, moves rigidly with that hand or forearm."""
    segs = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in arm.data.bones if b.use_deform}
    radius = {n: ENVELOPE.get(n.rsplit(".", 1)[0] if n.endswith((".L", ".R")) else n, 0.08) * h for n in segs}
    verts = mesh.data.vertices
    nearest = {}
    for v in verts:
        best, best_d, outside = None, 1e9, True
        for n, (a, b) in segs.items():
            d = seg_dist(v.co, a, b)
            if d < radius[n]:
                outside = False
                break
            if d < best_d:
                best, best_d = n, d
        if outside:
            nearest[v.index] = best
    adj = {i: [] for i in nearest}
    for e in mesh.data.edges:
        a, b = e.vertices
        if a in adj and b in adj:
            adj[a].append(b)
            adj[b].append(a)
    seen = set()
    moved = 0
    rigid_ids = {}
    for start in nearest:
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
            votes[nearest[i]] = votes.get(nearest[i], 0) + 1
        bone = max(votes, key=votes.get)
        if not bone.startswith(("DEF-hand", "DEF-forearm")):
            continue
        bone = bone.replace("forearm", "hand")  # held props follow the hand as one piece
        grp = mesh.vertex_groups[bone]
        for i in comp:
            for g in list(verts[i].groups):
                mesh.vertex_groups[g.group].remove([i])
            grp.add([i], 1.0, "REPLACE")
        moved += len(comp)
        rigid_ids.update({i: bone for i in comp})
        log("rigid prop", bone, len(comp), "verts")
    # The fist around a grip moves with the prop, so the hilt never bends.
    for side in "LR":
        hand = f"DEF-hand.{side}"
        if hand not in rigid_ids.values():
            continue
        a, b = segs[hand]
        grp = mesh.vertex_groups[hand]
        for v in verts:
            if v.index not in rigid_ids and seg_dist(v.co, a, b) < 0.055 * h:
                for g in list(v.groups):
                    mesh.vertex_groups[g.group].remove([v.index])
                grp.add([v.index], 1.0, "REPLACE")
                rigid_ids[v.index] = hand
    return rigid_ids


def release_loose_cloth(mesh, arm, h, rigid):
    """Capes and tabards hanging near the arms should follow the body, not swing with the arms."""
    arm_bones = [b for b in arm.data.bones if b.use_deform and b.name.startswith(("DEF-upper_arm", "DEF-forearm", "DEF-hand"))]
    segs = [(b.name, b.head_local.copy(), b.tail_local.copy(),
             ENVELOPE[b.name.rsplit(".", 1)[0]] * 1.5 * h) for b in arm_bones]
    arm_groups = {mesh.vertex_groups[n].index for n, *_ in segs if n in mesh.vertex_groups}
    chest = mesh.vertex_groups["DEF-spine.003"]
    released = 0
    for v in mesh.data.vertices:
        if v.index in rigid:
            continue
        if any(seg_dist(v.co, a, b) < r for _, a, b, r in segs):
            continue
        had = [g for g in v.groups if g.group in arm_groups and g.weight > 0.0]
        if not had:
            continue
        for g in had:
            mesh.vertex_groups[g.group].remove([v.index])
        if not any(g.weight > 0.0 for g in v.groups):
            chest.add([v.index], 1.0, "REPLACE")
        released += 1
    log("released", released, "cloth verts from arm bones")


# ---------------------------------------------------------------- retargeting
def pose_world_rot(src, name):
    return src.pose.bones[name].matrix.to_3x3()


def set_action(obj, action):
    ad = obj.animation_data or obj.animation_data_create()
    ad.action = action
    if hasattr(ad, "action_slot") and len(action.slots):
        ad.action_slot = action.slots[0]


def retarget(src, arm, align, asset_id, h):
    scene = bpy.context.scene
    names = [b.name for b in arm.data.bones if b.name in src.pose.bones and not b.name.startswith(("DEF-f_", "DEF-thumb"))]
    order = [b.name for b in arm.data.bones if b.name in names]  # bones are stored parents-first
    tgt_rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
    src_rest = {b.name: b.matrix_local.to_3x3() for b in src.data.bones}

    # Source reference: aligned rest for body and legs, first idle frame for arms.
    set_action(src, bpy.data.actions["Idle_Loop"])
    scene.frame_set(0)
    idle0 = {n: pose_world_rot(src, n) for n in names}
    ref = {}
    for n in names:
        if n in IDLE_REF:
            ref[n] = idle0[n]
        else:
            ref[n] = align.get(n, Quaternion()).to_matrix() @ src_rest[n]
    k = {n: ref[n].inverted() @ tgt_rest[n].to_3x3() for n in names}
    src_hip_z = src.data.bones["DEF-hips"].head_local.z
    hip_scale = tgt_rest["DEF-hips"].translation.z / src_hip_z

    made = []
    for suffix, src_name, loops in CLIPS:
        sact = bpy.data.actions.get(src_name)
        if not sact:
            log("missing clip", src_name)
            continue
        set_action(src, sact)
        act = bpy.data.actions.new(f"{asset_id}_{suffix}")
        set_action(arm, act)
        f0, f1 = int(sact.frame_range[0]), int(sact.frame_range[1])
        for f in range(f0, f1 + 1):
            scene.frame_set(f)
            world = {}
            for n in order:
                b = arm.data.bones[n]
                rot = pose_world_rot(src, n) @ k[n]
                if n == "DEF-hips":
                    sp = src.pose.bones[n].matrix.translation
                    sr = src.data.bones[n].head_local
                    pos = tgt_rest[n].translation + (sp - sr) * hip_scale
                elif b.parent and b.parent.name in world:
                    pm = world[b.parent.name]
                    rel = tgt_rest[b.parent.name].inverted() @ tgt_rest[n]
                    pos = (pm @ rel).translation
                else:
                    pos = tgt_rest[n].translation
                m = Matrix.Translation(pos) @ rot.to_4x4()
                world[n] = m
                if b.parent and b.parent.name in world:
                    basis = (tgt_rest[b.parent.name].inverted() @ tgt_rest[n]).inverted() @ world[b.parent.name].inverted() @ m
                else:
                    basis = tgt_rest[n].inverted() @ m
                pb = arm.pose.bones[n]
                pb.rotation_mode = "QUATERNION"
                pb.rotation_quaternion = basis.to_quaternion()
                pb.keyframe_insert("rotation_quaternion", frame=f - f0)
                if n == "DEF-hips":
                    pb.location = basis.translation
                    pb.keyframe_insert("location", frame=f - f0)
        made.append(act)
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
    return made


# ---------------------------------------------------------------- preview + export
def export(mesh, arm, src, asset_id, out_path):
    for o in list(bpy.data.objects):
        if o not in (mesh, arm):
            bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        if not a.name.startswith(asset_id + "_"):
            bpy.data.actions.remove(a)
    set_action(arm, bpy.data.actions[f"{asset_id}_idle"])
    select_only([arm, mesh], arm)
    bpy.ops.export_scene.gltf(
        filepath=out_path, use_selection=True, export_format="GLB", export_yup=True,
        export_texcoords=True, export_normals=True, export_materials="EXPORT", export_skins=True,
        export_animations=True, export_animation_mode="ACTIONS", export_nla_strips=False,
        export_bake_animation=False, export_optimize_animation_size=True, export_def_bones=False,
    )


def render_preview(mesh, arm, asset_id, out_dir, clips=("idle", "walk", "attack_melee", "cast_spell")):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.resolution_x, scene.render.resolution_y = 300, 420
    cam_data = bpy.data.cameras.new("PrevCam")
    cam_data.type = "ORTHO"
    zs = [v.co.z for v in mesh.data.vertices]
    cam_data.ortho_scale = (max(zs) - min(zs)) * 1.25
    cam = bpy.data.objects.new("PrevCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    os.makedirs(out_dir, exist_ok=True)
    shots = []
    for clip in clips:
        act = bpy.data.actions.get(f"{asset_id}_{clip}")
        if not act:
            continue
        set_action(arm, act)
        for frac in (0.15, 0.55):
            scene.frame_set(int(act.frame_range[0] + (act.frame_range[1] - act.frame_range[0]) * frac))
            for view, ang in (("front", 0), ("side", 90)):
                a = math.radians(ang)
                cam.location = (4.0 * math.sin(a), -4.0 * math.cos(a), (max(zs) + min(zs)) * 0.5)
                cam.rotation_euler = (math.radians(90), 0, a)
                path = os.path.join(out_dir, f"{asset_id}_{clip}_{int(frac*100)}_{view}.png")
                scene.render.filepath = path
                bpy.ops.render.render(write_still=True)
                shots.append(path)
    bpy.data.objects.remove(cam)
    return shots


def render_landmarks(mesh, lm, h, asset_id, out_dir):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "OBJECT"
    scene.display.shading.show_xray = True
    scene.display.shading.xray_alpha = 0.35
    scene.render.resolution_x, scene.render.resolution_y = 600, 800
    mesh.color = (0.7, 0.7, 0.7, 1)
    marks = []
    for k, v in lm.items():
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.012 * h, location=v)
        o = bpy.context.active_object
        o.color = (1, 0.1, 0.1, 1) if k.endswith("_R") else ((0.1, 0.4, 1, 1) if k.endswith("_L") else (1, 0.9, 0.1, 1))
        marks.append(o)
    for x in range(-8, 9):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x * 0.05 * h, 0.5 * h, 0.5 * h))
        o = bpy.context.active_object
        o.scale = (0.0015 * h if x % 2 else 0.003 * h, 0.001, 1.2 * h)
        o.color = (0.2, 0.5, 0.9, 1) if x else (0.9, 0.2, 0.9, 1)
        marks.append(o)
    for y in range(-6, 7):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0.5 * h, y * 0.05 * h, 0.5 * h))
        o = bpy.context.active_object
        o.scale = (0.001, 0.0015 * h if y % 2 else 0.003 * h, 1.2 * h)
        o.color = (0.2, 0.5, 0.9, 1) if y else (0.9, 0.2, 0.9, 1)
        marks.append(o)
    for z in range(0, 21):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, z * 0.05 * h))
        o = bpy.context.active_object
        o.scale = (1.4 * h, 1.4 * h, 0.0015 * h if z % 2 else 0.003 * h)
        o.color = (0.2, 0.8, 0.2, 1)
        marks.append(o)
    cam_data = bpy.data.cameras.new("LmCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = h * 1.2
    cam = bpy.data.objects.new("LmCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    os.makedirs(out_dir, exist_ok=True)
    for view, ang in (("front", 0), ("side", 90)):
        a = math.radians(ang)
        cam.location = (4.0 * math.sin(a), -4.0 * math.cos(a), 0.5 * h)
        cam.rotation_euler = (math.radians(90), 0, a)
        scene.render.filepath = os.path.join(out_dir, f"{asset_id}_landmarks_{view}.png")
        bpy.ops.render.render(write_still=True)
    for o in marks + [cam]:
        bpy.data.objects.remove(o)
    scene.display.shading.show_xray = False
    scene.display.shading.color_type = "TEXTURE"


def process(asset_id, preview_dir=None, export_glb=True):
    reset()
    mesh, h = load_raw_mesh(asset_id)
    lm = apply_overrides(asset_id, detect_landmarks(mesh, h), h, mesh)
    if preview_dir:
        render_landmarks(mesh, lm, h, asset_id, preview_dir)
    if "--landmarks-only" in sys.argv:
        log("landmarks", asset_id, {k: [round(c / h, 3) for c in v] for k, v in lm.items()})
        return
    src = import_library()
    arm, align = build_target_armature(src, lm)
    skin(mesh, arm, h)
    retarget(src, arm, align, asset_id, h)
    bpy.context.scene.render.fps = 24
    if preview_dir:
        render_preview(mesh, arm, asset_id, preview_dir)
    if export_glb:
        out = os.path.join(OUT_DIR, f"{asset_id}.glb")
        export(mesh, arm, src, asset_id, out)
        log("exported", out)
    log("landmarks", asset_id, {k: [round(c / h, 3) for c in v] for k, v in lm.items()})


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = []
    preview = None
    no_export = "--no-export" in args
    if "--preview" in args:
        preview = args[args.index("--preview") + 1]
    if "--only" in args:
        i = args.index("--only") + 1
        while i < len(args) and not args[i].startswith("--"):
            only.append(args[i])
            i += 1
    for asset_id in (only or HUMANOIDS):
        process(asset_id, preview, not no_export)


if __name__ == "__main__":
    main()
