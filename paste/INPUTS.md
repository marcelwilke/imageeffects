# Inputs aller CamFX-Nodes

Automatisch erzeugt von `tools/make_paste.py`. Reihenfolge = Reihenfolge im Custom Node.

## CamFX_Template

Quelle: `hlsl/00_Template/CamFX_Template.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `Amount` | Scalar | 1 | 0 … 1 | Gesamtstaerke |

## 11_LensDistortion

Quelle: `hlsl/10_Optics/11_LensDistortion.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `K1` | Scalar | 0.04 | -0.5 … 0.5 | radial: + = Tonne (barrel), - = Kissen |
| 4 | `K2` | Scalar | 0 | -0.5 … 0.5 | radial 4. Ordnung (Gegenvorzeichen zu K1 = Schnurrbart) |
| 5 | `P1` | Scalar | 0 | -0.05 … 0.05 | tangential (Verkippung vertikal) |
| 6 | `P2` | Scalar | 0 | -0.05 … 0.05 | tangential (Verkippung horizontal) |
| 7 | `CenterX` | Scalar | 0 | -0.1 … 0.1 | optische Achse X (UV-Einheiten) |
| 8 | `CenterY` | Scalar | 0 | -0.1 … 0.1 | optische Achse Y |
| 9 | `Zoom` | Scalar | 1 | 0.7 … 1.5 | >1 schneidet schwarze Raender weg |

## 12_LateralCA_Spectral

Quelle: `hlsl/10_Optics/12_LateralCA_Spectral.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `Amount` | Scalar | 1 | 0 … 1 | Mischung mit Original |
| 4 | `CA_Pixels` | Scalar | 2 | 0 … 12 | Saumbreite violett<->rot in der Bildecke (px) |
| 5 | `Secondary` | Scalar | 0.6 | -2 … 2 | Sekundaerspektrum (lila/gruen statt rot/blau) |
| 6 | `Nonlinear` | Scalar | 0.5 | -1 … 3 | zusaetzliches Wachstum zum Rand (r^2) |
| 7 | `PrismX` | Scalar | 0.3 | -4 … 4 | konstanter Farbversatz X (px), Dezentrierung |
| 8 | `PrismY` | Scalar | -0.2 | -4 … 4 | konstanter Farbversatz Y (px) |
| 9 | `Wobble` | Scalar | 0.6 | 0 … 4 | chaotische lokale Abweichung (px) |
| 10 | `WobbleScale` | Scalar | 4 | 0.5 … 20 | Frequenz des Wobble-Feldes |
| 11 | `CenterX` | Scalar | 0 | -0.2 … 0.2 | CA-Zentrum X (UV) |
| 12 | `CenterY` | Scalar | 0 | -0.2 … 0.2 | CA-Zentrum Y (UV) |
| 13 | `Samples` | Scalar | 12 | 3 … 32 | Wellenlaengen-Samples (Qualitaet/Kosten) |

## 13_LongitudinalCA_PurpleFringe

Quelle: `hlsl/10_Optics/13_LongitudinalCA_PurpleFringe.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `BlurR` | Scalar | 0.8 | 0 … 8 | Unschaerferadius Rot (px) |
| 4 | `BlurG` | Scalar | 0 | 0 … 8 | Unschaerferadius Gruen (px, meist Fokus) |
| 5 | `BlurB` | Scalar | 1.8 | 0 … 8 | Unschaerferadius Blau (px) |
| 6 | `FringeAmount` | Scalar | 0.6 | 0 … 4 | Staerke Purple Fringe |
| 7 | `FringeRadius` | Scalar | 5 | 0.5 … 30 | Reichweite des Saums (px) |
| 8 | `FringeThreshold` | Scalar | 1 | 0.05 … 20 | ab dieser Luminanz zaehlt ein Highlight (linear) |
| 9 | `FringeTint` | Vector (RGB) | 0.55, 0.12, 1 | – | Farbe des Saums |

## 14_LensSoftness_Astigmatism

Quelle: `hlsl/10_Optics/14_LensSoftness_Astigmatism.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `BlurCenter` | Scalar | 0.4 | 0 … 6 | Unschaerfe Bildmitte (px) |
| 4 | `BlurEdge` | Scalar | 2 | 0 … 12 | zusaetzliche Unschaerfe in der Ecke (px) |
| 5 | `EdgePower` | Scalar | 2 | 0.5 … 6 | Verlauf Mitte->Rand |
| 6 | `Astigmatism` | Scalar | 0.35 | -1 … 1 | + radial gestreckt, - tangential gestreckt |
| 7 | `CenterX` | Scalar | 0 | -0.2 … 0.2 | Schaerfezentrum X (verkippte Linse) |
| 8 | `CenterY` | Scalar | 0 | -0.2 … 0.2 | Schaerfezentrum Y |
| 9 | `Samples` | Scalar | 24 | 4 … 64 | Qualitaet |

## 15_Vignette_ColorShading

Quelle: `hlsl/10_Optics/15_Vignette_ColorShading.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `In` | Engine | – | – | Ausgang des vorherigen Nodes oder SceneTexture → Color |
| 1 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `Vignette` | Scalar | 0.4 | 0 … 1 | Staerke Randabfall |
| 4 | `VignettePower` | Scalar | 2 | 0.5 … 6 | 2 = cos^4-Gesetz |
| 5 | `ShadeAmount` | Scalar | 0.3 | 0 … 1 | Staerke Farbstich am Rand |
| 6 | `ShadeTint` | Vector (RGB) | 1.08, 0.9, 1.05 | – | Farbe in der Ecke (Faktor pro Kanal) |
| 7 | `Blotch` | Scalar | 0.03 | 0 … 0.2 | ALSC-Restfehler (Farbwolken) |
| 8 | `BlotchScale` | Scalar | 1 | 0.25 … 4 | 1 = 16x12-Gitter |
| 9 | `CenterX` | Scalar | 0 | -0.2 … 0.2 | optische Mitte X |
| 10 | `CenterY` | Scalar | 0 | -0.2 … 0.2 | optische Mitte Y |
| 11 | `Seed` | Scalar | 0 | 0 … 100 | anderes Fleckenmuster |

## 16_VeilingGlare_Halation

Quelle: `hlsl/10_Optics/16_VeilingGlare_Halation.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `Glare` | Scalar | 0.03 | 0 … 0.5 | Anteil Streulicht (hebt Schwarz) |
| 4 | `GlareRadius` | Scalar | 0.25 | 0.02 … 1 | Reichweite in Bildhoehen |
| 5 | `Halation` | Scalar | 0.15 | 0 … 2 | Staerke Schein um Highlights |
| 6 | `HalationRadius` | Scalar | 10 | 1 … 80 | Radius (px) |
| 7 | `HalationThreshold` | Scalar | 1 | 0 … 20 | ab welcher Luminanz (linear) |
| 8 | `HalationTint` | Vector (RGB) | 1, 0.55, 0.35 | – | Farbe des Scheins |

## 21_Bayer_Demosaic

Quelle: `hlsl/20_Sensor/21_Bayer_Demosaic.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `TimeSec` | Engine | – | – | Time |
| 4 | `Amount` | Scalar | 1 | 0 … 1 | Mischung mit Original |
| 5 | `Demosaic` | Scalar | 0 | 0 … 1 | 0 bilinear .. 1 Malvar-He-Cutler |
| 6 | `Crosstalk` | Scalar | 0.04 | 0 … 0.5 | Farbmischung zwischen Nachbarpixeln |
| 7 | `CrosstalkEdge` | Scalar | 0.1 | 0 … 0.5 | zusaetzlicher Crosstalk zum Rand (CRA) |
| 8 | `Phase` | Scalar | 0 | 0 … 3 | Bayer-Phase (0 RGGB,1 GRBG,2 GBRG,3 BGGR) |
| 9 | `SensorScale` | Scalar | 1 | 1 … 8 | Sensorpixel in Bildschirmpixeln (grob) |
| 10 | `NoiseShot` | Scalar | 0 | 0 … 0.1 | Schrotrauschen im Raw (vor Demosaic) |
| 11 | `NoiseRead` | Scalar | 0 | 0 … 0.05 | Ausleserauschen im Raw |
| 12 | `FPS` | Scalar | 30 | 1 … 240 | Bildrate fuer animiertes Rauschen |

## 22_SensorNoise

Quelle: `hlsl/20_Sensor/22_SensorNoise.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `In` | Engine | – | – | Ausgang des vorherigen Nodes oder SceneTexture → Color |
| 1 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `TimeSec` | Engine | – | – | Time |
| 4 | `Gain` | Scalar | 1 | 0 … 16 | analoge Verstaerkung (ISO-Faktor) |
| 5 | `Shot` | Scalar | 0.02 | 0 … 0.2 | Schrotrauschen |
| 6 | `Read` | Scalar | 0.004 | 0 … 0.05 | Ausleserauschen |
| 7 | `PRNU` | Scalar | 0.01 | 0 … 0.1 | feste Empfindlichkeitsstreuung |
| 8 | `DSNU` | Scalar | 0.002 | 0 … 0.02 | fester Dunkeloffset |
| 9 | `RowFPN` | Scalar | 0.002 | 0 … 0.02 | feste Zeilenstreifen |
| 10 | `ColFPN` | Scalar | 0.002 | 0 … 0.02 | feste Spaltenstreifen |
| 11 | `RowTemporal` | Scalar | 0.002 | 0 … 0.02 | wechselnde Zeilenstreifen |
| 12 | `HotPixels` | Scalar | 0.0002 | 0 … 0.01 | Dichte heisser Pixel |
| 13 | `HotStrength` | Scalar | 2 | 0 … 20 | Helligkeit heisser Pixel (linear) |
| 14 | `ChromaNoise` | Scalar | 0.6 | 0 … 1 | 0 nur Luma .. 1 voll farbig |
| 15 | `ChromaGrain` | Scalar | 2 | 1 … 8 | Korngroesse Farbrauschen (px) |
| 16 | `FPS` | Scalar | 30 | 1 … 240 | Bildrate |
| 17 | `Animate` | Scalar | 1 | 0 … 1 | 0 = eingefrorenes Rauschen |

## 23_Highlights_Clip_Bloom

Quelle: `hlsl/20_Sensor/23_Highlights_Clip_Bloom.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `Exposure` | Scalar | 0 | -6 … 6 | Belichtungskorrektur (EV) vor dem Clip |
| 4 | `FullWell` | Scalar | 1 | 0.05 … 50 | Saettigungsgrenze (linear, RAW) |
| 5 | `WB_R` | Scalar | 1.8 | 1 … 3 | WB-Gain Rot (Daylight ~1.6-2.0) |
| 6 | `WB_B` | Scalar | 1.5 | 1 … 3 | WB-Gain Blau |
| 7 | `HighlightRecovery` | Scalar | 0.5 | 0 … 1 | Entsaettigen nahe Clip (ISP) |
| 8 | `Bloom` | Scalar | 0.3 | 0 … 2 | Ueberlauf in Nachbarpixel |
| 9 | `BloomRadius` | Scalar | 2 | 0.5 … 20 | Reichweite (px) |
| 10 | `Smear` | Scalar | 0 | 0 … 1 | vertikaler Ueberlaufstreifen |
| 11 | `DebugClip` | Scalar | 0 | 0 … 1 | 1 = geclippte Bereiche rot zeigen |

## 24_RollingShutter_Flicker

Quelle: `hlsl/20_Sensor/24_RollingShutter_Flicker.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `TimeSec` | Engine | – | – | Time |
| 4 | `Skew` | Scalar | 0 | -200 … 200 | horizontaler Versatz oben->unten (px), Kameraschwenk |
| 5 | `Stretch` | Scalar | 0 | -0.3 … 0.3 | vertikale Stauchung/Dehnung (Neigen) |
| 6 | `Jello` | Scalar | 0 | 0 … 20 | Vibrationsamplitude (px) |
| 7 | `JelloFreq` | Scalar | 3 | 0 … 20 | Wellen pro Bildhoehe |
| 8 | `VibrationHz` | Scalar | 7 | 0 … 60 | wie schnell das Wabbeln wandert |
| 9 | `Flicker` | Scalar | 0 | 0 … 1 | Tiefe der Lichtbaender |
| 10 | `FlickerBands` | Scalar | 2.5 | 0 … 20 | Baender pro Bildhoehe |
| 11 | `FlickerRoll` | Scalar | 0.37 | 0 … 1 | Wanderung pro Bild |
| 12 | `FPS` | Scalar | 30 | 1 … 240 | Bildrate |

## 25_Resample_SensorResolution

Quelle: `hlsl/20_Sensor/25_Resample_SensorResolution.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `SensorWidth` | Scalar | 1280 | 64 … 8192 | interne Breite in Pixeln |
| 4 | `Upscale` | Scalar | 1 | 0 … 1 | 0 nearest (Pixel) .. 1 bilinear (weich) |

## 31_WhiteBalance_CCM

Quelle: `hlsl/30_ISP/31_WhiteBalance_CCM.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `In` | Engine | – | – | Ausgang des vorherigen Nodes oder SceneTexture → Color |
| 1 | `Temperature` | Scalar | 0 | -1 … 1 | + waermer (orange), - kuehler (blau) |
| 2 | `Tint` | Scalar | 0 | -1 … 1 | + magenta, - gruen |
| 3 | `Crosstalk` | Scalar | 0.12 | 0 … 0.5 | Kanalmischung (unvollstaendige CCM) |
| 4 | `Saturation` | Scalar | 0.85 | 0 … 2 | Saettigung |

## 32_ToneCurve_Gamma

Quelle: `hlsl/30_ISP/32_ToneCurve_Gamma.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `In` | Engine | – | – | Ausgang des vorherigen Nodes oder SceneTexture → Color |
| 1 | `Exposure` | Scalar | 0 | -6 … 6 | Belichtung (EV) |
| 2 | `Contrast` | Scalar | 1.15 | 0.5 … 2 | Kontrast um Mittelgrau |
| 3 | `Shoulder` | Scalar | 0.5 | 0 … 1 | 0 weicher Rolloff .. 1 harter Clip |
| 4 | `BlackLift` | Scalar | 0.02 | 0 … 0.2 | angehobenes Schwarz |
| 5 | `OutputLinear` | Scalar | 0 | 0 … 1 | 1 = Ergebnis wieder linear ausgeben |

## 33_Denoise_Smear

Quelle: `hlsl/30_ISP/33_Denoise_Smear.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `LumaDenoise` | Scalar | 0.4 | 0 … 1 | Luma-Glaettung |
| 4 | `ChromaDenoise` | Scalar | 0.8 | 0 … 1 | Chroma-Glaettung |
| 5 | `Radius` | Scalar | 3 | 0.5 … 12 | Filterradius (px) |
| 6 | `RangeSigma` | Scalar | 0.06 | 0.005 … 0.5 | Kantenschwelle (kleiner = kantentreuer) |

## 34_Sharpen_Halo

Quelle: `hlsl/30_ISP/34_Sharpen_Halo.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `Amount` | Scalar | 1 | 0 … 5 | Schaerfestaerke |
| 4 | `Radius` | Scalar | 1 | 0.5 … 4 | Radius (px) |
| 5 | `Threshold` | Scalar | 0.01 | 0 … 0.2 | Coring: Rauschen unter Schwelle nicht schaerfen |
| 6 | `LumaOnly` | Scalar | 0.5 | 0 … 1 | 0 RGB (verstaerkt Farbsaeume) .. 1 nur Luma |
| 7 | `HaloClamp` | Scalar | 0 | 0 … 1 | 0 volle Halos .. 1 auf lokale Min/Max begrenzt |

## 41_JPEG_DCT

Quelle: `hlsl/40_Compression/41_JPEG_DCT.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `TimeSec` | Engine | – | – | Time |
| 4 | `Amount` | Scalar | 1 | 0 … 1 | Mischung mit Original |
| 5 | `Quality` | Scalar | 40 | 1 … 100 | JPEG-Qualitaet (IJG-Skala) |
| 6 | `ChromaQuality` | Scalar | 40 | 1 … 100 | Qualitaet der Farbkanaele |
| 7 | `Subsampling` | Scalar | 1 | 0 … 1 | 1 = 4:2:0, 0 = 4:4:4 |
| 8 | `QualityJitter` | Scalar | 0 | 0 … 50 | Qualitaetsschwankung pro Makroblock |
| 9 | `JitterAnimate` | Scalar | 0 | 0 … 1 | 1 = Schwankung wechselt pro Bild |
| 10 | `FPS` | Scalar | 30 | 1 … 240 | Bildrate fuer JitterAnimate |
| 11 | `InputIsLinear` | Scalar | 0 | 0 … 1 | 1 = Node sitzt vor dem Tonemapper |

## 42_ChromaSubsampling_Bleed

Quelle: `hlsl/40_Compression/42_ChromaSubsampling_Bleed.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `Amount` | Scalar | 1 | 0 … 1 | Mischung |
| 4 | `FactorX` | Scalar | 2 | 1 … 4 | Chroma-Teiler horizontal (2 = 4:2:x, 4 = 4:1:1) |
| 5 | `FactorY` | Scalar | 2 | 1 … 4 | Chroma-Teiler vertikal (2 = 4:2:0) |
| 6 | `Smooth` | Scalar | 1 | 0 … 1 | 0 blockig (nearest) .. 1 bilinear |
| 7 | `ChromaShiftX` | Scalar | 0 | -8 … 8 | Farbversatz X (px) |
| 8 | `ChromaShiftY` | Scalar | 0 | -8 … 8 | Farbversatz Y (px) |

## 43_Quantize_Banding_Range

Quelle: `hlsl/40_Compression/43_Quantize_Banding_Range.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `In` | Engine | – | – | Ausgang des vorherigen Nodes oder SceneTexture → Color |
| 1 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `Bits` | Scalar | 8 | 2 … 10 | Bittiefe pro Kanal |
| 4 | `Dither` | Scalar | 0 | 0 … 1 | Dither-Staerke |
| 5 | `RangeMismatch` | Scalar | 0 | -1 … 1 | + ausgewaschen, - abgesoffen |

## 51_ColorGrade

Quelle: `hlsl/50_Grading/51_ColorGrade.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `In` | Engine | – | – | Ausgang des vorherigen Nodes oder SceneTexture → Color |
| 1 | `Lift` | Vector (RGB) | 0, 0, 0 | – | Schatten-Offset (pro Kanal) |
| 2 | `GammaRGB` | Vector (RGB) | 1, 1, 1 | – | Mitten (pro Kanal, >1 heller) |
| 3 | `Gain` | Vector (RGB) | 1, 1, 1 | – | Lichter (pro Kanal) |
| 4 | `Contrast` | Scalar | 1 | 0 … 2 | Kontrast um 0.5 |
| 5 | `Saturation` | Scalar | 1 | 0 … 2 | Saettigung |
| 6 | `Vibrance` | Scalar | 0 | -1 … 1 | Saettigung bevorzugt fuer blasse Farben |
| 7 | `HueShift` | Scalar | 0 | -180 … 180 | Farbtonrotation (Grad) |
| 8 | `ShadowTint` | Vector (RGB) | 0.5, 0.5, 0.5 | – | Split-Toning Schatten (0.5 = neutral) |
| 9 | `HighlightTint` | Vector (RGB) | 0.5, 0.5, 0.5 | – | Split-Toning Lichter (0.5 = neutral) |
| 10 | `SplitAmount` | Scalar | 0 | 0 … 1 | Staerke Split-Toning |
| 11 | `Fade` | Scalar | 0 | 0 … 1 | mattes Schwarz (Film-Fade) |

## CamFX_Uber_CameraSim

Quelle: `hlsl/90_Uber/CamFX_Uber_CameraSim.hlsl`

| # | Input | Typ | Default | Bereich | Bedeutung |
|---|---|---|---|---|---|
| 0 | `UV` | Engine | – | – | TextureCoordinate (Index 0) |
| 1 | `Scene` | Engine | – | – | SceneTexture: PostProcessInput0 → Color |
| 2 | `ViewSize` | Engine | – | – | ViewSize |
| 3 | `TimeSec` | Engine | – | – | Time |
| 4 | `Master` | Scalar | 1 | 0 … 1 | Gesamtmischung (linear) |
| 5 | `Exposure` | Scalar | 0 | -6 … 6 | Belichtung (EV) |
| 6 | `RS_Skew` | Scalar | 0 | -200 … 200 | Rolling-Shutter-Schraeglage (px) |
| 7 | `RS_Jello` | Scalar | 0 | 0 … 20 | Vibration (px) |
| 8 | `RS_JelloFreq` | Scalar | 3 | 0 … 20 | Wellen pro Bildhoehe |
| 9 | `Flicker` | Scalar | 0 | 0 … 1 | Licht-Flicker-Baender |
| 10 | `FlickerBands` | Scalar | 2.5 | 0 … 20 | Baender pro Bildhoehe |
| 11 | `Distortion` | Scalar | 0.03 | -0.5 … 0.5 | Verzeichnung K1 (+ Tonne) |
| 12 | `CA_Pixels` | Scalar | 1.5 | 0 … 12 | laterale CA in der Ecke (px) |
| 13 | `CA_Secondary` | Scalar | 0.6 | -2 … 2 | Sekundaerspektrum (lila/gruen) |
| 14 | `CA_Prism` | Scalar | 0.4 | 0 … 4 | Dezentrierung: konstanter Versatz (px) |
| 15 | `CA_PrismAngle` | Scalar | 30 | -180 … 180 | Richtung der Dezentrierung (Grad) |
| 16 | `CA_Wobble` | Scalar | 0.6 | 0 … 4 | chaotische lokale CA (px) |
| 17 | `CA_WobbleScale` | Scalar | 4 | 0.5 … 20 | Frequenz des Wobble |
| 18 | `LoCA_R` | Scalar | 0.6 | 0 … 6 | axiale CA: Unschaerfe Rot (px) |
| 19 | `LoCA_B` | Scalar | 1.4 | 0 … 6 | axiale CA: Unschaerfe Blau (px) |
| 20 | `Soft_Center` | Scalar | 0.35 | 0 … 6 | Grundunschaerfe Mitte (px) |
| 21 | `Soft_Edge` | Scalar | 1.6 | 0 … 12 | Zusatzunschaerfe Ecke (px) |
| 22 | `Astigmatism` | Scalar | 0.3 | -1 … 1 | elliptische Randunschaerfe |
| 23 | `Vignette` | Scalar | 0.35 | 0 … 1 | Randabfall |
| 24 | `ColorShading` | Scalar | 0.25 | 0 … 1 | Farbstich am Rand |
| 25 | `ShadeTint` | Vector (RGB) | 1.08, 0.9, 1.05 | – | Eckfarbe (CRA-Mismatch: rosa) |
| 26 | `Glare` | Scalar | 0.02 | 0 … 0.5 | Streulicht (hebt Schatten) |
| 27 | `Demosaic` | Scalar | 1 | 0 … 1 | 0 aus .. 1 Bayer+bilineares Demosaic |
| 28 | `Crosstalk` | Scalar | 0.06 | 0 … 0.5 | Kanal-Crosstalk (nimmt zum Rand zu) |
| 29 | `Gain` | Scalar | 1 | 0 … 16 | analoge Verstaerkung (ISO) |
| 30 | `Noise_Shot` | Scalar | 0.015 | 0 … 0.2 | Schrotrauschen |
| 31 | `Noise_Read` | Scalar | 0.004 | 0 … 0.05 | Ausleserauschen |
| 32 | `Noise_PRNU` | Scalar | 0.008 | 0 … 0.1 | feste Pixel-Empfindlichkeit |
| 33 | `Noise_Row` | Scalar | 0.002 | 0 … 0.02 | Zeilenrauschen (wechselnd) |
| 34 | `HotPixels` | Scalar | 0.0001 | 0 … 0.01 | Dichte heisser Pixel |
| 35 | `FPS` | Scalar | 30 | 1 … 240 | Bildrate (Rauschen, Flicker) |
| 36 | `FullWell` | Scalar | 1 | 0.05 … 50 | Saettigung im RAW (linear) |
| 37 | `HighlightRecovery` | Scalar | 0.6 | 0 … 1 | Entsaettigen nahe Clip |
| 38 | `WB_Temp` | Scalar | 0 | -1 … 1 | Weissabgleich-Fehler warm/kalt |
| 39 | `WB_Tint` | Scalar | 0 | -1 … 1 | Weissabgleich-Fehler magenta/gruen |
| 40 | `Saturation` | Scalar | 0.8 | 0 … 2 | Saettigung |
| 41 | `ApplyToneCurve` | Scalar | 1 | 0 … 1 | 1 Kamera-Kurve + sRGB, 0 linear raus |
| 42 | `Contrast` | Scalar | 1.15 | 0.5 … 2 | Kontrast |
| 43 | `Shoulder` | Scalar | 0.5 | 0 … 1 | Highlight-Haerte |
| 44 | `BlackLift` | Scalar | 0.02 | 0 … 0.2 | angehobenes Schwarz |
