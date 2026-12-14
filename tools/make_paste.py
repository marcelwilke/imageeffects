#!/usr/bin/env python3
"""
CamFX paste generator
---------------------
Liest alle hlsl/**/*.hlsl, wertet die Header-Zeilen aus

    // @Input <Name> <Kind>          Kind: TexCoord | SceneTexture | ViewSize | Time | Chain
    // @Param <Name> <Default> <Min> <Max> <Beschreibung...>
    // @Color <Name> <R> <G> <B> <Beschreibung...>

erzeugt zwei Dinge in paste/ und kopiert die HLSL-Dateien nach
Plugins/CamFX/HLSL (Quelle fuer den Material-Builder des Plugins):

  1. <Effekt>.t3d.txt   - Text, den man direkt in den Unreal-Material-Editor
                          einfuegen kann (Strg+V). Enthaelt den Custom Node mit
                          fertigem Code und allen Inputs, die noetigen Engine-
                          Nodes (TexCoord, SceneTexture, ViewSize, Time) und je
                          einen Scalar/Vector-Parameter pro Regler - verdrahtet.
  2. INPUTS.md          - Uebersicht aller Inputs pro Effekt.

Aufruf:  python tools/make_paste.py
"""
import pathlib
import re
import uuid

ROOT = pathlib.Path(__file__).resolve().parents[1]
SRC = ROOT / "hlsl"
OUT = ROOT / "paste"

ENGINE_NODES = {
    # Kind: (ExpressionClass, extra property lines, output pin names)
    "TexCoord":     ("MaterialExpressionTextureCoordinate", [], [""]),
    "SceneTexture": ("MaterialExpressionSceneTexture", ["SceneTextureId=PPI_PostProcessInput0"],
                     ["Color", "Size", "InvSize"]),
    "ViewSize":     ("MaterialExpressionViewSize", [], [""]),
    "Time":         ("MaterialExpressionTime", [], [""]),
}


def guid():
    return uuid.uuid4().hex.upper()


def esc(s: str) -> str:
    return (s.replace("\\", "\\\\").replace('"', '\\"')
             .replace("\r\n", "\n").replace("\n", "\\n").replace("\t", "    "))


def parse(path):
    inputs = []
    for line in path.read_text(encoding="utf-8").splitlines():
        m = re.match(r"\s*//\s*@(Input|Param|Color)\s+(.*)$", line)
        if not m:
            continue
        kind, rest = m.group(1), m.group(2).split()
        if kind == "Input":
            inputs.append({"name": rest[0], "type": "engine", "kind": rest[1]})
        elif kind == "Param":
            inputs.append({"name": rest[0], "type": "scalar", "default": float(rest[1]),
                           "min": float(rest[2]), "max": float(rest[3]), "desc": " ".join(rest[4:])})
        else:
            inputs.append({"name": rest[0], "type": "vector",
                           "rgb": (float(rest[1]), float(rest[2]), float(rest[3])), "desc": " ".join(rest[4:])})
    return inputs


PIN_TAIL = ("PinType.PinSubCategory=\"\",PinType.PinSubCategoryObject=None,"
            "PinType.PinSubCategoryMemberReference=(),PinType.PinValueType=(),PinType.ContainerType=None,"
            "PinType.bIsReference=False,PinType.bIsConst=False,PinType.bIsWeakPointer=False,"
            "PinType.bIsUObjectWrapper=False,PinType.bSerializeAsSinglePrecisionFloat=False,")
PIN_END = ("PersistentGuid=00000000000000000000000000000000,bHidden=False,bNotConnectable=False,"
           "bDefaultValueIsReadOnly=False,bDefaultValueIsIgnored=False,bAdvancedView=False,bOrphanedPin=False,)")


def pin(pid, name, direction, links):
    cat = "" if direction == "EGPD_Output" else "required"
    lk = ""
    if links:
        lk = "LinkedTo=(" + "".join(f"{n} {p}," for n, p in links) + "),"
    d = "" if direction == "EGPD_Input" else f'Direction="{direction}",'
    return (f'   CustomProperties Pin (PinId={pid},PinName="{name}",{d}'
            f'PinType.PinCategory="{cat}",{PIN_TAIL}{lk}{PIN_END}')


def node_block(idx, expr_class, props, x, y, pins):
    gname = f"MaterialGraphNode_{idx}"
    ename = f"{expr_class}_{idx}"
    lines = [f'Begin Object Class=/Script/UnrealEd.MaterialGraphNode Name="{gname}"',
             f'   Begin Object Class=/Script/Engine.{expr_class} Name="{ename}"',
             "   End Object",
             f'   Begin Object Name="{ename}"']
    lines += [f"      {p}" for p in props]
    lines += [f"      MaterialExpressionEditorX={x}", f"      MaterialExpressionEditorY={y}",
              f"      MaterialExpressionGuid={guid()}",
              "   End Object",
              f"   MaterialExpression=\"/Script/Engine.{expr_class}'{ename}'\"",
              f"   NodePosX={x}", f"   NodePosY={y}", f"   NodeGuid={guid()}"]
    lines += pins
    lines.append("End Object")
    return gname, "\n".join(lines)


def build(path, inputs):
    code = path.read_text(encoding="utf-8")
    name = path.stem
    custom_idx = 0
    custom_gname = f"MaterialGraphNode_{custom_idx}"
    in_pin_ids = [guid() for _ in inputs]
    out_pin_id = guid()

    blocks = []
    engine_made = {}  # kind -> (gname, outpin ids list, links per output)
    links_to_custom = {}  # input index -> (gname, out pin id)
    idx = 1
    y = -40 * len(inputs)
    pending = []  # (idx, cls, props, x, y, outnames, kind or param)

    # Engine-Nodes (geteilt)
    for i, inp in enumerate(inputs):
        if inp["type"] != "engine":
            continue
        kind = "SceneTexture" if inp["kind"] == "Chain" else inp["kind"]
        out_index = 0
        if kind not in engine_made:
            cls, props, outs = ENGINE_NODES[kind]
            engine_made[kind] = {"idx": idx, "cls": cls, "props": props, "outs": outs,
                                 "out_ids": [guid() for _ in outs], "links": [[] for _ in outs],
                                 "x": -900, "y": y}
            idx += 1
            y += 160
        e = engine_made[kind]
        gname = f"MaterialGraphNode_{e['idx']}"
        e["links"][out_index].append((custom_gname, in_pin_ids[i]))
        links_to_custom[i] = (gname, e["out_ids"][out_index])

    for kind, e in engine_made.items():
        pins = [pin(e["out_ids"][k], e["outs"][k] or "Output", "EGPD_Output", e["links"][k])
                for k in range(len(e["outs"]))]
        if kind == "SceneTexture":  # SceneTexture hat einen UV-Eingang
            pins.insert(0, pin(guid(), "UV", "EGPD_Input", []))
        _, b = node_block(e["idx"], e["cls"], e["props"], e["x"], e["y"], pins)
        blocks.append(b)

    # Parameter
    py = -40 * len(inputs)
    for i, inp in enumerate(inputs):
        if inp["type"] == "engine":
            continue
        out_id = guid()
        gname = f"MaterialGraphNode_{idx}"
        if inp["type"] == "scalar":
            cls = "MaterialExpressionScalarParameter"
            props = [f"DefaultValue={inp['default']:.6f}", f'ParameterName="{inp["name"]}"',
                     f"SliderMin={inp['min']:.6f}", f"SliderMax={inp['max']:.6f}",
                     f'Group="{name}"', f'Desc="{esc(inp["desc"])}"', f"ExpressionGUID={guid()}"]
            pins = [pin(out_id, "Output", "EGPD_Output", [(custom_gname, in_pin_ids[i])])]
        else:
            cls = "MaterialExpressionVectorParameter"
            r, g, b = inp["rgb"]
            props = [f"DefaultValue=(R={r:.6f},G={g:.6f},B={b:.6f},A=1.000000)",
                     f'ParameterName="{inp["name"]}"', f'Group="{name}"',
                     f'Desc="{esc(inp["desc"])}"', f"ExpressionGUID={guid()}"]
            pins = [pin(out_id, "Output", "EGPD_Output", [(custom_gname, in_pin_ids[i])])]
            for nm in ("R", "G", "B", "A"):
                pins.append(pin(guid(), nm, "EGPD_Output", []))
        _, b = node_block(idx, cls, props, -450, py, pins)
        blocks.append(b)
        links_to_custom[i] = (gname, out_id)
        idx += 1
        py += 90

    # Custom Node
    cprops = [f'Code="{esc(code)}"', "OutputType=CMOT_Float3", f'Description="CamFX {name}"']
    for i, inp in enumerate(inputs):
        cprops.append(f'Inputs({i})=(InputName="{inp["name"]}")')
    cpins = [pin(in_pin_ids[i], inp["name"], "EGPD_Input", [links_to_custom[i]])
             for i, inp in enumerate(inputs)]
    cpins.append(pin(out_pin_id, "Output", "EGPD_Output", []))
    _, cb = node_block(custom_idx, "MaterialExpressionCustom", cprops, 0, 0, cpins)
    blocks.insert(0, cb)
    return "\n".join(blocks) + "\n"


def sync_plugin():
    dst = ROOT / "Plugins" / "CamFX" / "HLSL"
    if not dst.parent.exists():
        return
    dst.mkdir(exist_ok=True)
    for p in SRC.rglob("*.hlsl"):
        (dst / p.name).write_bytes(p.read_bytes())


def main():
    OUT.mkdir(exist_ok=True)
    sync_plugin()
    md = ["# Inputs aller CamFX-Nodes", "",
          "Automatisch erzeugt von `tools/make_paste.py`. Reihenfolge = Reihenfolge im Custom Node.", ""]
    for p in sorted(SRC.rglob("*.hlsl")):
        inputs = parse(p)
        (OUT / f"{p.stem}.t3d.txt").write_text(build(p, inputs), encoding="utf-8")
        md += [f"## {p.stem}", "", f"Quelle: `{p.relative_to(ROOT).as_posix()}`", "",
               "| # | Input | Typ | Default | Bereich | Bedeutung |", "|---|---|---|---|---|---|"]
        for i, inp in enumerate(inputs):
            if inp["type"] == "engine":
                src = {"TexCoord": "TextureCoordinate (Index 0)",
                       "SceneTexture": "SceneTexture: PostProcessInput0 → Color",
                       "ViewSize": "ViewSize", "Time": "Time",
                       "Chain": "Ausgang des vorherigen Nodes oder SceneTexture → Color"}[inp["kind"]]
                md.append(f"| {i} | `{inp['name']}` | Engine | – | – | {src} |")
            elif inp["type"] == "scalar":
                md.append(f"| {i} | `{inp['name']}` | Scalar | {inp['default']:g} | "
                          f"{inp['min']:g} … {inp['max']:g} | {inp['desc']} |")
            else:
                r, g, b = inp["rgb"]
                md.append(f"| {i} | `{inp['name']}` | Vector (RGB) | {r:g}, {g:g}, {b:g} | – | {inp['desc']} |")
        md.append("")
        print(f"ok  {p.stem:40s} {len(inputs):2d} inputs")
    (OUT / "INPUTS.md").write_text("\n".join(md), encoding="utf-8")


if __name__ == "__main__":
    main()
