# Beispielbilder

Gerendert in **UE 5.8.4** (Vehicle Template, Lumen, 1920×1080 `HighResShot`, Belichtung fest auf EV100 −2).
Jedes Bild zeigt rechts die komplette Effektkette mit **allen Parametern** (orange = vom Repo-Default abweichend) und unten drei Lupen (Heckspoiler, Frontlippe, Buggy-Rahmen).

Reproduzieren: `tools/unreal_showcase/` (siehe README dort).

![Übersicht](overview.jpg)

## Referenz

### 00_Reference – Referenz (ohne Effekt)

![00_Reference](00_Reference.jpg)

## Einzeleffekte

### 11_LensDistortion – Einzeln: Lens Distortion

![11_LensDistortion](11_LensDistortion.jpg)

### 12_LateralCA – Einzeln: Laterale CA (spektral)

![12_LateralCA](12_LateralCA.jpg)

### 12b_LateralCA_strong – Einzeln: Laterale CA – stark

![12b_LateralCA_strong](12b_LateralCA_strong.jpg)

### 13_LongitudinalCA – Einzeln: Axiale CA + Purple Fringe

![13_LongitudinalCA](13_LongitudinalCA.jpg)

### 14_LensSoftness – Einzeln: Randunschärfe + Astigmatismus

![14_LensSoftness](14_LensSoftness.jpg)

### 15_Vignette – Einzeln: Vignette + Color Shading

![15_Vignette](15_Vignette.jpg)

### 16_Glare – Einzeln: Veiling Glare + Halation

![16_Glare](16_Glare.jpg)

### 21_Bayer – Einzeln: Bayer + Demosaic (bilinear)

![21_Bayer](21_Bayer.jpg)

### 21b_Bayer_noise – Einzeln: Bayer + Demosaic mit Raw-Rauschen

![21b_Bayer_noise](21b_Bayer_noise.jpg)

### 22_SensorNoise – Einzeln: Sensor-Rauschen

![22_SensorNoise](22_SensorNoise.jpg)

### 22b_SensorNoise_gain – Einzeln: Sensor-Rauschen, Gain 6

![22b_SensorNoise_gain](22b_SensorNoise_gain.jpg)

### 23_Highlights – Einzeln: Highlight-Clip + Bloom

![23_Highlights](23_Highlights.jpg)

### 23b_Highlights_overexp – Einzeln: Highlight-Clip, +2 EV überbelichtet

![23b_Highlights_overexp](23b_Highlights_overexp.jpg)

### 24_RollingShutter – Einzeln: Rolling Shutter + Flicker

![24_RollingShutter](24_RollingShutter.jpg)

### 25_Resample – Einzeln: Sensor-Auflösung 640 px, bilinear

![25_Resample](25_Resample.jpg)

### 25b_Resample_nearest – Einzeln: Sensor-Auflösung 640 px, nearest

![25b_Resample_nearest](25b_Resample_nearest.jpg)

### 31_WB_CCM – Einzeln: Weißabgleich + CCM

![31_WB_CCM](31_WB_CCM.jpg)

### 31b_WB_CCM_warm – Einzeln: Weißabgleich-Fehler warm/magenta

![31b_WB_CCM_warm](31b_WB_CCM_warm.jpg)

### 32_ToneCurve – Einzeln: Kamera-Tonkurve (ersetzt Tonemapper)

![32_ToneCurve](32_ToneCurve.jpg)

### 33_Denoise – Einzeln: ISP-Denoise

![33_Denoise](33_Denoise.jpg)

### 34_Sharpen – Einzeln: Nachschärfen

![34_Sharpen](34_Sharpen.jpg)

### 34b_Sharpen_strong – Einzeln: Nachschärfen stark, RGB

![34b_Sharpen_strong](34b_Sharpen_strong.jpg)

### 41_JPEG – Einzeln: JPEG Q40, 4:2:0

![41_JPEG](41_JPEG.jpg)

### 41b_JPEG_q10 – Einzeln: JPEG Q10, 4:2:0

![41b_JPEG_q10](41b_JPEG_q10.jpg)

### 42_Chroma – Einzeln: Chroma-Subsampling 4:2:0

![42_Chroma](42_Chroma.jpg)

### 42b_Chroma_411 – Einzeln: Chroma 4:1:1 blockig + Versatz

![42b_Chroma_411](42b_Chroma_411.jpg)

### 43_Quantize – Einzeln: Bittiefe 5 bit

![43_Quantize](43_Quantize.jpg)

### 43b_Range – Einzeln: Range-Fehler (ausgewaschen)

![43b_Range](43b_Range.jpg)

### 51_Grade – Einzeln: Color Grading

![51_Grade](51_Grade.jpg)

### 90_Uber – Einzeln: Uber-Node (Repo-Defaults)

![90_Uber](90_Uber.jpg)

## Kombinationen & Rezepte

### C1_LensStack – Kombi: komplette Optik (11+12+15+13+14+16)

![C1_LensStack](C1_LensStack.jpg)

### C2_SensorStack – Kombi: Sensor (23 + Chain 21→22→31)

![C2_SensorStack](C2_SensorStack.jpg)

### C3_ISP_Encoding – Kombi: ISP + Kodierung (33+34+41+43)

![C3_ISP_Encoding](C3_ISP_Encoding.jpg)

### C4_PiCamV2 – Rezept: Raspberry Pi Camera v2 (IMX219)

![C4_PiCamV2](C4_PiCamV2.jpg)

### C5_PiHQ_cheapLens – Rezept: Pi HQ (IMX477) + billiges 6-mm-Objektiv

![C5_PiHQ_cheapLens](C5_PiHQ_cheapLens.jpg)

### C6_PiCamV1 – Rezept: Pi Camera v1 (OV5647) / billiges M12

![C6_PiCamV1](C6_PiCamV1.jpg)

### C7_HighFPS – Rezept: hohe Bildrate 120 fps (kurz belichtet, hoher Gain)

![C7_HighFPS](C7_HighFPS.jpg)

### C8_ModularStack – Rezept B: modularer Gesamtstapel (Defaults)

![C8_ModularStack](C8_ModularStack.jpg)
