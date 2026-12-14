# CamFX – Kamera- und Sensor-Degradation für Unreal Engine 5.7

HLSL-Bausteine für **Post-Process-Materialien**, mit denen ein sauberes (z. B. path-getracetes) Bild so verschlechtert wird, als hätte es eine kleine, schnelle Kamera aufgenommen (Raspberry-Pi-Kamera, Machine-Vision-Modul, Drohne, Überwachungskamera).

Jeder Effekt ist **ein Custom Node**: Code kopieren, in den Custom Node einfügen, Inputs anlegen, fertig. Alternativ fügst du die vorbereitete Datei aus `paste/` per **Strg+V** in den Material-Editor ein. Dann sind Node, Parameter und Verdrahtung schon da.

```
Szene (linear HDR)
  │
  ├─ 10 Optik ──── Verzeichnung · laterale CA (spektral) · axiale CA/Purple Fringe
  │                Randunschärfe/Astigmatismus · Vignette/Color Shading · Streulicht
  ├─ 20 Sensor ─── Rolling Shutter/Flicker · Auflösung/Binning · Bayer + Demosaic
  │                Rauschen (Shot/Read/PRNU/FPN/Hotpixel) · Full-Well-Clip/Blooming
  ├─ 30 ISP ────── WB-Fehler/CCM · Tonkurve/Gamma · Denoise · Nachschärfen
  ├─ 40 Encoding ─ JPEG/Video-DCT · Chroma-Subsampling · Bittiefe/Range
  └─ 50 Grading ── Lift/Gamma/Gain · Sättigung · Split-Toning · Fade
```

Daneben gibt es `90_Uber`: die komplette Kamera (Optik + Sensor + Farb-ISP) in **einem** Node mit 45 Reglern.

## Beispiele

![Übersicht aller Effekte](examples/overview.jpg)

39 beschriftete Beispielbilder (alle Einzeleffekte, Varianten, Kombinationen und Kamera-Rezepte mit sämtlichen Parameterwerten und 233-%-Lupen) findest du in [`examples/`](examples/README.md). Erzeugt mit [`tools/unreal_showcase`](tools/unreal_showcase/README.md).

| Referenz | Pi Camera v2 (Rezept) |
|---|---|
| ![](examples/00_Reference.jpg) | ![](examples/C4_PiCamV2.jpg) |

## Plugin: Seed-gesteuerter Effekt-Stack

Für komfortables Testen und automatisiertes Rendern gibt es [`Plugins/CamFX`](Plugins/CamFX/README.md): einen **CamFX Stack**-Actor mit Effekt-Slots, Wertebereichen und Wahrscheinlichkeiten pro Effekt. Ein von außen übergebener Seed (anderes Plugin, Blueprint, Konsole) wählt daraus reproduzierbar einen kompletten Stack. Im Editor gibt es Debug-Seeds zur Vorschau. Die Materialien erzeugt das Plugin per Menüpunkt selbst aus `hlsl/`, also ohne manuelles Anlegen von Material Instances. MIT-Lizenz, keine Fremdabhängigkeiten.

## Schnellstart (5 Minuten)

1. **Material anlegen**: *Material Domain* = `Post Process`, *Blendable Location* siehe Tabelle unten.
2. **Custom Node** anlegen, *Output Type* = `CMOT Float3`, Inhalt der `.hlsl`-Datei komplett in *Code* einfügen.
3. Inputs exakt in der Reihenfolge des Headers anlegen (`@Input`, `@Param`, `@Color`). Die Liste steht auch in [`paste/INPUTS.md`](paste/INPUTS.md).
4. Verdrahten:
   - `UV` ← **TextureCoordinate** (Index 0)
   - `Scene` ← **SceneTexture** (*PostProcessInput0*) → *Color*. **Muss verbunden sein**, auch wenn der Code den Wert nicht liest. Erst dieser Node sorgt dafür, dass Unreal `SceneTextureLookup` überhaupt bereitstellt.
   - `ViewSize` ← **ViewSize**, `TimeSec` ← **Time**
   - Regler ← **ScalarParameter** / **VectorParameter**
5. Custom-Node-Ausgang → **Emissive Color** des Materials.
6. Material Instance erstellen und in ein *Post Process Volume* (Infinite Extent/Unbound) oder in die *Post Process Settings* der CineCamera unter *Rendering Features → Post Process Materials* hängen.

**Schneller per Paste:** Inhalt von z. B. `paste/12_LateralCA_Spectral.t3d.txt` kopieren, im leeren Material-Editor Strg+V drücken, Ausgang an Emissive hängen. Das ist ungetestet: Das Clipboard-Format hat Epic nie dokumentiert. Falls Unreal Verbindungen verliert, sind Node und Parameter trotzdem da, dann verdrahtest du nach Schritt 4.

## Wie man Effekte kombiniert

Es gibt zwei Arten von Nodes:

| Art | Erkennbar an | Kombinieren |
|---|---|---|
| **Punkt-Effekt** | Input `In` (Chain) | beliebig viele **im selben Material** hintereinander: `Out` des einen → `In` des nächsten |
| **Räumlicher Effekt** | Inputs `UV` + `Scene` | liest Nachbarpixel aus *PostProcessInput0*, also **ein räumlicher Node pro Material**, an den Anfang der Kette |

Räumliche Effekte stapelst du, indem du **mehrere Post-Process-Materialien** anlegst. Bei gleicher *Blendable Location* bekommt jedes Material über *PostProcessInput0* das Ergebnis des vorherigen; die Reihenfolge bestimmt **Blendable Priority** (in den Material-Details). Jeder Regler ist ein Parameter, also stellst du die Intensität pro Material Instance ein, auch live in Sequencer/MRQ.

Beispiel „Pi-Kamera“ als Stapel:

| Priority | Material | Location | Inhalt |
|---|---|---|---|
| 0 | `M_CamFX_Lens` | Before Tonemapping | 12 laterale CA → *(Chain)* 15 Vignette/Shading |
| 1 | `M_CamFX_Soft` | Before Tonemapping | 14 Randunschärfe |
| 2 | `M_CamFX_Sensor` | Before Tonemapping | 21 Bayer+Demosaic (mit Raw-Rauschen) → *(Chain)* 22 FPN/Hotpixel → 31 WB/CCM |
| 0 | `M_CamFX_Denoise` | After Tonemapping | 33 Denoise |
| 1 | `M_CamFX_Sharpen` | After Tonemapping | 34 Sharpen |
| 2 | `M_CamFX_JPEG` | After Tonemapping | 41 JPEG → *(Chain)* 51 Grading |

Kürzer geht es mit dem **Uber-Node** (*Replacing the Tonemapper*) plus Denoise → Sharpen → JPEG *After Tonemapping*. Details und Startwerte stehen in [`docs/03_Rezepte.md`](docs/03_Rezepte.md).

## Effekt-Übersicht

| Datei | Typ | Location | Kosten | Simuliert |
|---|---|---|---|---|
| `10_Optics/11_LensDistortion` | räumlich | Before TM | ● | Tonne/Kissen, tangential, dezentriert |
| `10_Optics/12_LateralCA_Spectral` | räumlich | Before TM | ●● | **spektrale, asymmetrische, unregelmäßige** Farbsäume |
| `10_Optics/13_LongitudinalCA_PurpleFringe` | räumlich | Before TM | ●● | Säume rundum, lila Halos an Highlights |
| `10_Optics/14_LensSoftness_Astigmatism` | räumlich | Before TM | ●● | weicher Rand, elliptische Unschärfe |
| `10_Optics/15_Vignette_ColorShading` | Punkt | Before TM | ● | Randabfall, rosa Ecken (CRA), ALSC-Flecken |
| `10_Optics/16_VeilingGlare_Halation` | räumlich | Before TM | ●● | Streulicht, Kontrastverlust, Schein |
| `20_Sensor/21_Bayer_Demosaic` | räumlich | Before TM | ●● | Zipper, Falschfarben, Moiré, Raw-Rauschen |
| `20_Sensor/22_SensorNoise` | Punkt | Before TM | ● | Shot/Read/PRNU/DSNU/Zeilen/Spalten/Hotpixel |
| `20_Sensor/23_Highlights_Clip_Bloom` | räumlich | Before TM | ●● | rosa Clipping, Blooming, Smear |
| `20_Sensor/24_RollingShutter_Flicker` | räumlich | Before TM | ● | Skew, Jello, LED-Flicker-Bänder |
| `20_Sensor/25_Resample_SensorResolution` | räumlich | beide | ●● | Binning/niedrige Auflösung + Hochskalieren |
| `30_ISP/31_WhiteBalance_CCM` | Punkt | Before TM | ● | AWB-Stich, Entsättigung durch CCM |
| `30_ISP/32_ToneCurve_Gamma` | Punkt | Replacing TM | ● | harte Kamerakurve statt Filmic |
| `30_ISP/33_Denoise_Smear` | räumlich | After TM | ●●● | Wachs-/Aquarell-Look, Farbbluten |
| `30_ISP/34_Sharpen_Halo` | räumlich | After TM | ● | Halos, verstärkte Farbsäume |
| `40_Compression/41_JPEG_DCT` | räumlich | After TM | ●●● | echte 8×8-Blöcke, Ringing, 4:2:0 |
| `40_Compression/42_ChromaSubsampling_Bleed` | räumlich | After TM | ●● | 4:2:0/4:1:1, Farbversatz |
| `40_Compression/43_Quantize_Banding_Range` | Punkt | After TM | ● | Banding, 16–235-Fehler |
| `50_Grading/51_ColorGrade` | Punkt | After TM | ● | Grading |
| `90_Uber/CamFX_Uber_CameraSim` | räumlich | Replacing TM | ●●●● | Optik + Sensor + Farb-ISP in einem |

## Ordner

```
hlsl/      Custom-Node-Code (die eigentliche Bibliothek)
paste/     generierte Strg+V-Dateien für den Material-Editor + INPUTS.md
docs/      01_Recherche (Physik der Artefakte), 02_Setup_UE57, 03_Rezepte
Plugins/   CamFX-Plugin (Stack-Actor, Seed-API, Material-/Preset-Builder)
tools/     make_paste.py: erzeugt paste/ neu und synchronisiert Plugins/CamFX/HLSL, wenn du hlsl/ änderst
           unreal_showcase/: Skripte, mit denen examples/ entstanden ist
examples/  beschriftete Beispielbilder + overview.jpg
```

Nach Änderungen an einer `.hlsl`-Datei: `python tools/make_paste.py`, im Editor danach **Tools → CamFX → Build** erneut ausführen.

Lizenz: [MIT](LICENSE).

## Wichtig

- Alle 21 Nodes sind in **UE 5.8.4** (DX12/SM6) kompiliert und gerendert, siehe `examples/`. Sie verwenden nur Engine-Funktionen, die auch in 5.7 vorhanden sind (`SceneTextureLookup`, `ViewportUVToSceneTextureUV`, `View.PreExposure`). In 5.7 selbst ist die Bibliothek aber nicht getestet. Typische Fehler und Lösungen stehen in [`docs/02_Setup_UE57.md`](docs/02_Setup_UE57.md#fehlerbehebung).
- Alle Werte sind **Startwerte nach Augenmaß**, keine Messdaten einer bestimmten Kamera. Zum Abgleich mit echten Referenzbildern siehe [`docs/01_Recherche.md`](docs/01_Recherche.md#referenzbilder-lesen).
