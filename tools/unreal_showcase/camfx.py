"""
CamFX showcase builder for Unreal Engine 5.x (Python Editor Script Plugin)

Im Output-Log (Cmd) ausfuehren:
    py "D:/Projects/imageeffectssandbox/Scripts/camfx.py" build    -> Materialien, MIs, Szene, Kamera
    py "D:/Projects/imageeffectssandbox/Scripts/camfx.py" shoot    -> alle Shots als HighResShot
    py "D:/Projects/imageeffectssandbox/Scripts/camfx.py" shoot 00_Reference C4_PiCamV2   -> nur diese
    py "D:/Projects/imageeffectssandbox/Scripts/camfx.py" view C4_PiCamV2   -> Shot nur anzeigen
"""
import glob
import json
import os
import re
import sys
import time

import unreal

REPO = "D:/Projects/imageeffects"
PROJ = unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir())
HERE = os.path.join(PROJ, "Scripts")
OUTDIR = os.path.join(PROJ, "Saved", "CamFX_Shots")
LOG = os.path.join(PROJ, "Saved", "CamFX_log.txt")
MAT_DIR = "/Game/CamFX/Materials"
MI_DIR = "/Game/CamFX/Instances"
RES = (1920, 1080)

mel = unreal.MaterialEditingLibrary
eal = unreal.EditorAssetLibrary
at = unreal.AssetToolsHelpers.get_asset_tools()

LOCATION = {}
for s in ["11", "12", "13", "14", "15", "16", "21", "22", "23", "24", "25", "31", "Chain"]:
    LOCATION[s] = "before"
for s in ["32", "CamFX_Uber"]:
    LOCATION[s] = "replace"
for s in ["33", "34", "41", "42", "43", "51"]:
    LOCATION[s] = "after"
PRIORITY = {"24": 0, "25": 1, "11": 2, "12": 3, "15": 4, "13": 5, "14": 6, "16": 7, "23": 8,
            "21": 9, "Chain": 9, "22": 10, "31": 11,
            "33": 0, "34": 1, "42": 2, "41": 3, "43": 4, "51": 5, "32": 0, "CamFX_Uber": 0}


def log(msg):
    unreal.log("[CamFX] " + str(msg))
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(time.strftime("%H:%M:%S ") + str(msg) + "\n")


def key(stem):
    for k in LOCATION:
        if stem.startswith(k):
            return k
    return "after"


def blend_loc(stem):
    names = {"before": ["BL_SCENE_COLOR_AFTER_TAA", "BL_SCENE_COLOR_BEFORE_BLOOM", "BL_BEFORE_TONEMAPPING"],
             "after": ["BL_SCENE_COLOR_AFTER_TONEMAPPING", "BL_AFTER_TONEMAPPING"],
             "replace": ["BL_REPLACING_TONEMAPPER"]}[LOCATION[key(stem)]]
    for n in names:
        if hasattr(unreal.BlendableLocation, n):
            return getattr(unreal.BlendableLocation, n)
    raise RuntimeError("BlendableLocation nicht gefunden: %s" % names)


def hlsl_files():
    return {os.path.splitext(os.path.basename(p))[0]: p
            for p in glob.glob(os.path.join(REPO, "hlsl", "**", "*.hlsl"), recursive=True)}


def parse(path):
    code = open(path, encoding="utf-8").read()
    inputs = []
    for line in code.splitlines():
        m = re.match(r"\s*//\s*@(Input|Param|Color)\s+(.*)$", line)
        if not m:
            continue
        k, r = m.group(1), m.group(2).split()
        if k == "Input":
            inputs.append(("engine", r[0], r[1]))
        elif k == "Param":
            inputs.append(("scalar", r[0], (float(r[1]), float(r[2]), float(r[3]))))
        else:
            inputs.append(("vector", r[0], (float(r[1]), float(r[2]), float(r[3]))))
    return code, inputs


def manifest():
    return json.load(open(os.path.join(HERE, "camfx_shots.json"), encoding="utf-8"))


# ------------------------------------------------------------------ materials
def build_material(name, stems, files):
    path = MAT_DIR + "/M_CamFX_" + name
    mat = at.create_asset("M_CamFX_" + name, MAT_DIR, unreal.Material, unreal.MaterialFactoryNew())
    mat.set_editor_property("material_domain", unreal.MaterialDomain.MD_POST_PROCESS)
    mat.set_editor_property("blendable_location", blend_loc(name))
    mat.set_editor_property("blendable_priority", PRIORITY[key(name)])

    shared = {}
    params = {}
    y = 0

    def engine(kind):
        if kind in shared:
            return shared[kind]
        if kind == "TexCoord":
            e = mel.create_material_expression(mat, unreal.MaterialExpressionTextureCoordinate, -1400, len(shared) * 150)
        elif kind == "SceneTexture":
            e = mel.create_material_expression(mat, unreal.MaterialExpressionSceneTexture, -1400, len(shared) * 150)
            e.set_editor_property("scene_texture_id", unreal.SceneTextureId.PPI_POST_PROCESS_INPUT0)
        elif kind == "ViewSize":
            e = mel.create_material_expression(mat, unreal.MaterialExpressionViewSize, -1400, len(shared) * 150)
        elif kind == "Time":
            e = mel.create_material_expression(mat, unreal.MaterialExpressionTime, -1400, len(shared) * 150)
        shared[kind] = e
        return e

    prev = None
    for si, stem in enumerate(stems):
        code, inputs = parse(files[stem])
        cx = si * 700
        cust = mel.create_material_expression(mat, unreal.MaterialExpressionCustom, cx, 0)
        cust.set_editor_property("code", code)
        cust.set_editor_property("output_type", unreal.CustomMaterialOutputType.CMOT_FLOAT3)
        cust.set_editor_property("description", "CamFX " + stem)
        cins = []
        for kind, nm, _ in inputs:
            ci = unreal.CustomInput()
            ci.set_editor_property("input_name", nm)
            cins.append(ci)
        cust.set_editor_property("inputs", cins)
        for i, (kind, nm, data) in enumerate(inputs):
            if kind == "engine":
                if data == "Chain":
                    if prev is None:
                        mel.connect_material_expressions(engine("SceneTexture"), "Color", cust, nm)
                    else:
                        mel.connect_material_expressions(prev, "", cust, nm)
                elif data == "SceneTexture":
                    mel.connect_material_expressions(engine("SceneTexture"), "Color", cust, nm)
                else:
                    mel.connect_material_expressions(engine(data), "", cust, nm)
            else:
                if nm not in params:
                    if kind == "scalar":
                        p = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, cx - 400, 80 * len(params))
                        p.set_editor_property("parameter_name", nm)
                        p.set_editor_property("default_value", data[0])
                        p.set_editor_property("slider_min", data[1])
                        p.set_editor_property("slider_max", data[2])
                    else:
                        p = mel.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, cx - 400, 80 * len(params))
                        p.set_editor_property("parameter_name", nm)
                        p.set_editor_property("default_value", unreal.LinearColor(data[0], data[1], data[2], 1.0))
                    p.set_editor_property("group", stem)
                    params[nm] = p
                mel.connect_material_expressions(params[nm], "", cust, nm)
        prev = cust
    mel.connect_material_property(prev, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    mel.recompile_material(mat)
    eal.save_asset(path)
    log("Material %s (%s) ok" % (name, "+".join(stems)))
    return mat


def mi_for(shot_id, eff, mats):
    base = mats[eff["m"]]
    if not eff["p"]:
        return base
    name = "MI_%s_%s" % (shot_id, eff["m"].split("_")[0])
    mi = at.create_asset(name, MI_DIR, unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
    mel.set_material_instance_parent(mi, base)
    for k, v in eff["p"].items():
        if isinstance(v, list):
            mel.set_material_instance_vector_parameter_value(mi, k, unreal.LinearColor(v[0], v[1], v[2], 1.0))
        else:
            mel.set_material_instance_scalar_parameter_value(mi, k, float(v))
    mel.update_material_instance(mi)
    eal.save_asset(MI_DIR + "/" + name)
    return mi


# ------------------------------------------------------------------ scene
def world():
    return unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()


def actors():
    return unreal.get_editor_subsystem(unreal.EditorActorSubsystem).get_all_level_actors()


def find_label(lbl):
    for a in actors():
        if a.get_actor_label() == lbl:
            return a
    return None


def setup_scene():
    eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    for lbl in ["CamFX_PPV", "CamFX_Car", "CamFX_Car2", "CamFX_Camera"]:
        a = find_label(lbl)
        if a:
            eas.destroy_actor(a)
    start = None
    for a in actors():
        if isinstance(a, unreal.PlayerStart):
            start = a
            break
    loc = start.get_actor_location() if start else unreal.Vector(0, 0, 100)
    yaw = start.get_actor_rotation().yaw if start else 0.0
    ground = loc.z - 90.0
    try:
        hit = unreal.SystemLibrary.line_trace_single(world(), unreal.Vector(loc.x, loc.y, loc.z + 500),
                                                     unreal.Vector(loc.x, loc.y, loc.z - 5000),
                                                     unreal.TraceTypeQuery.TRACE_TYPE_QUERY1, True, [],
                                                     unreal.DrawDebugTrace.NONE, True)
        h = hit[0] if isinstance(hit, tuple) else hit
        t = h.to_tuple()
        if t[0]:
            for v in t:
                if isinstance(v, unreal.Vector) and abs(v.z - loc.z) < 5000:
                    ground = v.z
                    break
    except Exception as ex:  # noqa
        log("Trace fehlgeschlagen: %s" % ex)
    log("PlayerStart %s yaw %.1f ground %.1f" % (loc, yaw, ground))

    rot = unreal.Rotator(0, 0, yaw)  # roll, pitch, yaw
    car_loc = unreal.Vector(loc.x, loc.y, ground + 5)
    cls = eal.load_blueprint_class("/Game/VehicleTemplate/Blueprints/SportsCar/BP_VehicleAdvSportsCar")
    car = eas.spawn_actor_from_class(cls, car_loc, rot)
    car.set_actor_label("CamFX_Car")
    fwd = car.get_actor_forward_vector()
    right = car.get_actor_right_vector()
    cls2 = eal.load_blueprint_class("/Game/VehicleTemplate/Blueprints/OffroadCar/BP_VehicleAdvOffroadCar")
    car2 = eas.spawn_actor_from_class(cls2, car_loc - fwd * 650 - right * 380 + unreal.Vector(0, 0, 10),
                                      unreal.Rotator(0, 0, yaw + 25))
    car2.set_actor_label("CamFX_Car2")

    ppv = eas.spawn_actor_from_class(unreal.PostProcessVolume, car_loc)
    ppv.set_actor_label("CamFX_PPV")
    ppv.set_editor_property("unbound", True)
    ppv.set_editor_property("priority", 1000.0)

    cam_loc = car_loc + fwd * 390 - right * 250 + unreal.Vector(0, 0, 95)
    target = car_loc + unreal.Vector(0, 0, 50) - fwd * 40
    cam_rot = unreal.MathLibrary.find_look_at_rotation(cam_loc, target)
    cam = eas.spawn_actor_from_class(unreal.CineCameraActor, cam_loc, cam_rot)
    cam.set_actor_label("CamFX_Camera")
    set_view()


def set_view():
    cam = find_label("CamFX_Camera")
    ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
    ues.set_level_viewport_camera_info(cam.get_actor_location(), cam.get_actor_rotation())
    les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    try:
        les.editor_set_game_view(True)
    except Exception as ex:  # noqa
        log("game view: %s" % ex)


EV_LOCK = None


def set_blendables(objs):
    ppv = find_label("CamFX_PPV")
    s = ppv.get_editor_property("settings")
    ev = EV_LOCK if EV_LOCK is not None else manifest().get("exposure_ev100")
    if ev is not None:
        for k, v in [("override_auto_exposure_min_brightness", True), ("auto_exposure_min_brightness", float(ev)),
                     ("override_auto_exposure_max_brightness", True), ("auto_exposure_max_brightness", float(ev)),
                     ("override_auto_exposure_bias", True), ("auto_exposure_bias", 0.0)]:
            s.set_editor_property(k, v)
    wb = unreal.WeightedBlendables()
    arr = []
    for o in objs:
        b = unreal.WeightedBlendable()
        b.set_editor_property("weight", 1.0)
        b.set_editor_property("object", o)
        arr.append(b)
    wb.set_editor_property("array", arr)
    s.set_editor_property("weighted_blendables", wb)
    ppv.set_editor_property("settings", s)


# ------------------------------------------------------------------ build
def build():
    open(LOG, "w").close()
    for a in [find_label("CamFX_PPV")]:
        if a:
            set_blendables([])
    if eal.does_directory_exist("/Game/CamFX"):
        eal.delete_directory("/Game/CamFX")
    files = hlsl_files()
    man = manifest()
    mats = {}
    for stem in sorted(files):
        if stem == "CamFX_Template":
            continue
        try:
            mats[stem] = build_material(stem, [stem], files)
        except Exception as ex:
            log("FEHLER Material %s: %s" % (stem, ex))
    for name, stems in man["chains"].items():
        try:
            mats[name] = build_material(name, stems, files)
        except Exception as ex:
            log("FEHLER Chain %s: %s" % (name, ex))
    for shot in man["shots"]:
        for eff in shot["effects"]:
            try:
                mi_for(shot["id"], eff, mats)
            except Exception as ex:
                log("FEHLER MI %s %s: %s" % (shot["id"], eff["m"], ex))
    setup_scene()
    unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).save_current_level()
    log("BUILD FERTIG: %d Materialien" % len(mats))


def shot_objects(shot):
    objs = []
    for eff in shot["effects"]:
        if eff["p"]:
            p = "%s/MI_%s_%s" % (MI_DIR, shot["id"], eff["m"].split("_")[0])
        else:
            p = "%s/M_CamFX_%s" % (MAT_DIR, eff["m"])
        o = eal.load_asset(p)
        if o is None:
            log("FEHLT: " + p)
        else:
            objs.append(o)
    return objs


# ------------------------------------------------------------------ shoot (tick state machine)
class Shooter(object):
    def __init__(self, shots):
        self.shots = shots
        self.i = 0
        self.state = "apply"
        self.t = 0.0
        self.req = 0.0
        self.handle = unreal.register_slate_post_tick_callback(self.tick)
        os.makedirs(OUTDIR, exist_ok=True)
        self.sdir = unreal.Paths.convert_relative_path_to_full(unreal.Paths.screen_shot_dir())
        set_view()

    def newest(self):
        best, bt = None, self.req - 1
        for p in glob.glob(os.path.join(self.sdir, "**", "*.png"), recursive=True):
            m = os.path.getmtime(p)
            if m > bt:
                best, bt = p, m
        return best

    def tick(self, dt):
        self.t += dt
        try:
            if self.i >= len(self.shots):
                unreal.unregister_slate_post_tick_callback(self.handle)
                set_blendables([])
                log("SHOOT FERTIG")
                return
            shot = self.shots[self.i]
            if self.state == "apply":
                set_blendables(shot_objects(shot))
                set_view()
                self.state, self.t = "settle", 0.0
            elif self.state == "settle" and self.t > 4.0:
                self.req = time.time()
                unreal.SystemLibrary.execute_console_command(world(), "HighResShot %dx%d" % RES)
                self.state, self.t = "wait", 0.0
            elif self.state == "wait" and self.t > 1.0:
                p = self.newest()
                if p and time.time() - os.path.getmtime(p) > 0.5:
                    dst = os.path.join(OUTDIR, shot["id"] + ".png")
                    if os.path.exists(dst):
                        os.remove(dst)
                    os.replace(p, dst)
                    log("Shot %s -> %s" % (shot["id"], dst))
                    self.i += 1
                    self.state = "apply"
                elif self.t > 30.0:
                    log("TIMEOUT Shot %s" % shot["id"])
                    self.i += 1
                    self.state = "apply"
        except Exception as ex:
            log("FEHLER tick: %s" % ex)
            unreal.unregister_slate_post_tick_callback(self.handle)


def shoot(ids):
    shots = manifest()["shots"]
    if ids:
        shots = [s for s in shots if s["id"] in ids]
    log("SHOOT START %d Shots" % len(shots))
    global _SHOOTER
    _SHOOTER = Shooter(shots)


def view(sid):
    for s in manifest()["shots"]:
        if s["id"] == sid:
            set_blendables(shot_objects(s))
            set_view()
            log("VIEW " + sid)


args = sys.argv[1:]
cmd = args[0] if args else "build"
if cmd == "build":
    build()
elif cmd == "scene":
    setup_scene()
elif cmd == "shoot":
    shoot(args[1:])
elif cmd == "view":
    view(args[1])
elif cmd == "evscan":
    class EvScan(Shooter):
        pass
    shots = []
    ref = [x for x in manifest()["shots"] if x["id"] in args[2:]]
    for ev in [float(v) for v in args[1].split(",")]:
        for r in ref:
            shots.append({"id": "EV%g_%s" % (ev, r["id"]), "effects": r["effects"], "ev": ev})
    _orig = Shooter.tick
    def tick(self, dt):
        global EV_LOCK
        if self.i < len(self.shots):
            EV_LOCK = self.shots[self.i]["ev"]
        _orig(self, dt)
    Shooter.tick = tick
    _SHOOTER = Shooter(shots)
elif cmd == "setview":
    set_view()
