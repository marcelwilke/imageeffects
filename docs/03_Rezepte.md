# Rezepte: Startwerte für typische Kameras

> **Bilder zu allen Rezepten:** [`examples/`](../examples/README.md) (C4–C8).
>
> **Belichtung:** Die Schwellen (`FullWell`, `HalationThreshold` …) beziehen sich auf den pre-exposed Raum (Mittelgrau ≈ 0.18). Sehr helle, gesättigte Flächen, z. B. ein orangefarbener Lack in der Sonne oder der Himmel, clippen bei `FullWell = 1` im RAW vor dem Weißabgleich und werden blass bzw. rosa. Das ist der typische Billigsensor-Look (siehe `examples/23b`, `90_Uber`). Wer ihn schwächer will: `FullWell` auf 2–4 oder `Exposure` auf −0.5 bis −1. `32_ToneCurve` allein wirkt bei `Exposure = 0` dunkler als UEs Filmic-Tonemapper; +0.5 bis +1 EV gleicht das an.

Alle Werte sind **Ausgangspunkte nach Augenmaß** für ein 1920×1080-Ausgabebild mit Manual Exposure (Mittelgrau ≈ 0.18 vor dem Tonemapper). Für 4K die Pixel-Werte (CA, Blur, Radien) etwa verdoppeln.

## A) Kompakt: Uber-Node + 3 Nachbearbeitungen

| Priority | Material | Location |
|---|---|---|
| 0 | `CamFX_Uber_CameraSim` | Replacing the Tonemapper |
| 0 | `33_Denoise_Smear` | After Tonemapping |
| 1 | `34_Sharpen_Halo` | After Tonemapping |
| 2 | `41_JPEG_DCT` | After Tonemapping |

### Raspberry Pi Camera v2 (IMX219, Stock-Objektiv, Videomodus)

| Uber-Regler | Wert | | Nachbearbeitung | Wert |
|---|---|---|---|---|
| Distortion | 0.02 | | 33 LumaDenoise | 0.35 |
| CA_Pixels | 1.5 | | 33 ChromaDenoise | 0.85 |
| CA_Secondary | 0.6 | | 33 Radius | 3 |
| CA_Prism | 0.4 | | 34 Amount | 1.2 |
| CA_Wobble | 0.6 | | 34 LumaOnly | 0.4 |
| LoCA_R / LoCA_B | 0.5 / 1.2 | | 41 Quality | 55 |
| Soft_Center / Soft_Edge | 0.4 / 1.6 | | 41 Subsampling | 1 |
| Vignette / ColorShading | 0.35 / 0.15 | | | |
| Demosaic | 1 | | | |
| Gain | 1.5 | | | |
| Noise_Shot / Noise_Read | 0.015 / 0.004 | | | |
| Saturation | 0.8 | | | |
| Contrast / BlackLift | 1.15 / 0.02 | | | |

### Pi HQ Camera (IMX477) mit billigem 6-mm-CS-Objektiv

Wie v2, aber:
`CA_Pixels 3.0`, `CA_Secondary 1.0`, `CA_Prism 0.8`, `LoCA_B 2.0`, `Soft_Edge 3.0`, `Astigmatism 0.5`,
`ColorShading 0.4` mit `ShadeTint (1.10, 0.88, 1.06)` → deutlicher **rosa Rand** durch CRA-Mismatch, `Glare 0.04`.

### Pi Camera v1 (OV5647) / sehr billiges M12-Modul

`CA_Pixels 2.5`, `CA_Wobble 1.2`, `Soft_Center 0.8`, `Soft_Edge 2.5`, `Vignette 0.5`, `ColorShading 0.35`,
`Noise_Shot 0.025`, `Noise_Row 0.004`, `Saturation 0.7`, `Contrast 1.25`, `BlackLift 0.04`; dazu 41 `Quality 35`.

### Hohe Bildrate (z. B. 120 fps, kurze Belichtung, Pi Camera Module 3 / IMX708)

Der „schnell viele Bilder“-Fall: kurze Belichtung → hohe Verstärkung → Rauschen; Rolling Shutter sichtbar; Bitrate knapp.

`Gain 6`, `Noise_Shot 0.02`, `Noise_Read 0.006`, `Noise_Row 0.004`, `HotPixels 0.0003`,
`RS_Skew` je nach Kameraschwenk (20–80), `Flicker 0.15` unter Kunstlicht, `FPS 120`;
vor dem Uber zusätzlich `25_Resample` (Before Tonemapping, läuft automatisch vor „Replacing the Tonemapper“) mit `SensorWidth 1280`, `Upscale 1`;
33 `ChromaDenoise 1.0`, `LumaDenoise 0.6`; 41 `Quality 30`, `QualityJitter 15`, `JitterAnimate 1`.

## B) Modular (volle Kontrolle)

| Priority | Location | Material-Inhalt (→ = Chain im selben Material) |
|---|---|---|
| 0 | Before TM | 11 Distortion |
| 1 | Before TM | 12 Lateral CA → 15 Vignette/Shading |
| 2 | Before TM | 13 Axial CA / Purple Fringe |
| 3 | Before TM | 14 Softness |
| 4 | Before TM | 23 Highlights (Clip, Bloom) |
| 5 | Before TM | 21 Bayer (+ Raw-Rauschen) → 22 FPN/Hotpixel → 31 WB/CCM |
| 0 | Replacing TM | SceneTexture → 32 ToneCurve |
| 0 | After TM | 33 Denoise |
| 1 | After TM | 34 Sharpen |
| 2 | After TM | 41 JPEG → 43 Bittiefe → 51 Grading |

Jedes Material lässt sich einzeln abschalten (Weight im Post Process Volume auf 0). So isolierst du, welche Stufe wie viel beiträgt.

## Sinnvolle Testszenen

- **Siemensstern / feine schwarze Linien auf Weiß** → Demosaic-Zipper, Moiré, Schärfe-Halos
- **dunkle Äste vor überbelichtetem Himmel** → Purple Fringing, axiale CA, rosa Clipping
- **weiße Punkte auf Schwarz im ganzen Bildfeld** → laterale CA (Richtung/Asymmetrie), Astigmatismus
- **homogene graue Wand** → Vignette, Color Shading, ALSC-Flecken, Rauschstruktur, Banding
- **Farbverlauf / Himmel** → Banding, JPEG-Blöcke, Chroma-Bluten
- **roter Text auf blauem Grund** → Chroma-Subsampling
