# Unreal-Showcase: Beispielbilder reproduzieren

Mit diesen Skripten sind die Bilder in [`examples/`](../../examples) entstanden: UE 5.8.4, Vehicle Template, Lumen.

| Datei | Zweck |
|---|---|
| `camfx.py` | Unreal-Python (Editor): erzeugt alle Materialien aus `hlsl/`, die Material Instances, die Szene und die HighResShots |
| `camfx_shots.json` | Shot-Liste: welche Effekte mit welchen Werten, plus feste Belichtung (`exposure_ev100`) |
| `label.py` | beschriftet die Rohbilder (Titel, Effektkette, alle Parameter, 3 Lupen), läuft außerhalb von Unreal (Pillow) |

## Ablauf

1. Ein Projekt aus dem **Vehicle Template** anlegen (das *Python Editor Script Plugin* ist in UE5 standardmäßig aktiv).
2. `camfx.py` und `camfx_shots.json` nach `<Projekt>/Scripts/` kopieren. In `camfx.py` steht oben `REPO = "D:/Projects/imageeffects"`; passe das an deinen Repo-Pfad an.
3. Im **Output Log → Cmd**:
   ```
   py "<Projekt>/Scripts/camfx.py" build       # Materialien, MIs, Fahrzeuge, Kamera, Post Process Volume
   py "<Projekt>/Scripts/camfx.py" shoot       # alle Shots -> <Projekt>/Saved/CamFX_Shots/*.png
   py "<Projekt>/Scripts/camfx.py" view C4_PiCamV2   # einen Shot nur im Viewport anzeigen
   py "<Projekt>/Scripts/camfx.py" evscan -2,0,2 00_Reference   # Belichtung testen
   ```
4. Beschriften:
   ```
   python label.py <repo> <Projekt>/Saved/CamFX_Shots examples camfx_shots.json "[[1060,400,1300,520],[340,690,580,810],[1600,360,1840,480]]"
   ```
   Das letzte Argument sind die drei Lupen-Bereiche (x0,y0,x1,y1 im 1920×1080-Bild).

## Hinweise

- `build` löscht und erzeugt `/Game/CamFX` neu; das Löschen dauert beim zweiten Durchlauf ein paar Minuten.
- Die Belichtung ist im Post Process Volume fest eingestellt (Auto-Exposure min = max = `exposure_ev100`). Sonst reagiert die Auto-Belichtung auf jeden Effekt, und die Bilder sind nicht vergleichbar.
- Ein Material pro Effekt; mehrere Effekte in einem Shot liegen als mehrere Blendables im selben Volume. Die Reihenfolge ergibt sich aus Blendable Location und Priority, siehe `PRIORITY` in `camfx.py`.
