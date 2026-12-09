# Recherche: Woher Kamera-Artefakte kommen und wie sie aussehen

Ziel: ein perfektes, path-getracetes Bild so degradieren, dass es wie die Aufnahme einer kleinen, schnell auslösenden Kamera wirkt (Raspberry Pi Camera v1/v2/v3/HQ, M12-Machine-Vision, Handy-Sensor).

Kernaussage vorweg: **Die „chaotische“ chromatische Aberration in echten Referenzbildern ist kein einzelner Effekt.** Sie entsteht aus der Überlagerung von mindestens fünf Mechanismen mit unterschiedlicher Geometrie. Ein einfacher R/G-Layer-Shift bildet nur einen davon ab, und den auch noch falsch, weil er ihn konstant statt radial anlegt.

---

## 1. Warum CA „chaotisch“ aussieht

| # | Mechanismus | Geometrie | Farbe | Modul |
|---|---|---|---|---|
| 1 | **Laterale CA** (Vergrößerungsdifferenz je Wellenlänge) | radial, wächst zum Rand, in der Mitte null | gegenüberliegende Kanten unterschiedlich gefärbt (z. B. rot außen / cyan innen) | 12 |
| 2 | **Sekundärspektrum** (Restfehler korrigierter Objektive) | wie 1, aber nicht linear in der Wellenlänge | lila/grün statt rot/blau | 12 `Secondary` |
| 3 | **Dezentrierung/Verkippung** von Linsenelementen (Toleranzen, M12-Gewinde, Kleber) | konstanter Prisma-Versatz + verschobene Mitte | links ≠ rechts, oben ≠ unten | 12 `Prism`, `Center` |
| 4 | **Axiale CA** (Fokusebene je Wellenlänge) | überall, auch Bildmitte, rund um jede Kante | lila/magenta Halo, abhängig von Fokus/Tiefe | 13 |
| 5 | **Demosaicing** (Bayer-Rekonstruktion) | pixelfein, kantenrichtungsabhängig | bunte Einzelpixel, Zipper, Moiré | 21 |
| 6 | **Nachschärfen in RGB** | an jeder Kante | verstärkt 1–5, erzeugt Überschwinger | 34 `LumaOnly` |
| 7 | **Chroma-Subsampling + Kompression** | 2×2- bzw. 8×8-/16×16-Raster | Farbe verrutscht blockweise, „blutet“ | 41, 42 |
| 8 | **Crosstalk/CRA-Mismatch** | radial | Farbstich und Entsättigung zum Rand | 15, 21 |

Axiale und laterale CA haben unterschiedliche Charakteristik und treten oft gemeinsam auf (vgl. [Wikipedia: Chromatic aberration](https://en.wikipedia.org/wiki/Chromatic_aberration)). Ein **lila Saum auf allen Seiten** eines hellen Objekts stammt von axialer CA, ein lila Saum auf der einen und ein grüner auf der anderen Seite von lateraler CA. In echten Fotos sind beide häufig gemischt ([Wikipedia: Purple fringing](https://en.wikipedia.org/wiki/Purple_fringing)).

Hinzu kommt die **Wellenlänge als Kontinuum**: Ein echter Sensor integriert über das ganze Spektrum, nicht über drei Linien. Darum erzeugt Modul 12 N Wellenlängen-Samples mit eigener Vergrößerung und gewichtet sie über spektrale Empfindlichkeitskurven zurück nach RGB. Das gibt weiche Regenbogen-Säume statt drei harter Kopien. Ein `Wobble`-Feld macht die Dispersion lokal ungleichmäßig: Gespritzte Kunststoff-Asphären haben Formfehler, die genau so wirken.

### Purple Fringing – umstrittene Ursache

Neben axialer CA werden Blooming überbelichteter Pixel, Mikrolinsen-Streuung und Demosaicing-Fehler an überbelichteten Kanten als Ursachen diskutiert ([Photography Life](https://photographylife.com/what-is-purple-fringing)). Für die Simulation ist das egal: Modul 13 koppelt den Saum an die **Highlight-Energie in der Nachbarschaft** und unterdrückt ihn innerhalb der hellen Fläche selbst. So sieht er bei Zweigen vor hellem Himmel aus.

---

## 2. Objektiv (Modul 10)

**Verzeichnung (11).** Das Brown-Conrady-Modell mit radialen (K1, K2) und tangentialen (P1, P2) Termen ist der Standard der Kamerakalibrierung (OpenCV). Tangentiale Terme entstehen durch nicht parallel sitzende Linsen, bei billigen M12-Objektiven normal.

**Randunschärfe/Astigmatismus (14).** Bildfeldwölbung macht den Rand weich; Astigmatismus macht die Unschärfe elliptisch (radial ≠ tangential). Punkte werden zu kurzen Strichen, die zur Bildmitte zeigen oder quer dazu liegen.

**Vignette + Color Shading (15).** Randlichtabfall folgt grob cos⁴. Wichtiger für den „Billig“-Look ist das **Color Shading**: Bei Sensoren mit CRA-kompensierten Mikrolinsen wie dem IMX219 der Pi Camera v2 geht Effizienz verloren oder es entsteht Crosstalk, sobald sich der Einfallswinkel ändert. Licht trifft dann durch eine Mikrolinse auf den falschen Pixel ([Pagnutti et al., arXiv 1911.13295](https://arxiv.org/pdf/1911.13295)). Weil optischer Crosstalk wellenlängenabhängig ist, leckt Licht in benachbarte Farbkanäle, und die Bildecken bekommen typischerweise einen **rosa Stich** ([ST AN6472](https://www.st.com/resource/en/application_note/an6472-lens-cra-matching-recommendations-for-optimal-colorization-stmicroelectronics.pdf)). Das betrifft vor allem Pi-Kameras mit Fremdobjektiv (HQ-Kamera, M12-Module).

Der Raspberry-Pi-ISP korrigiert das mit **ALSC** (Auto Lens Shading Correction) über ein grobes Gitter ([Raspberry Pi Camera Tuning Guide](https://datasheets.raspberrypi.com/camera/raspberry-pi-camera-guide.pdf)). Was übrig bleibt, sind weiche, fleckige Farbwolken im 16×12-Raster, simuliert über `Blotch`.

**Streulicht (16).** Unvergütete Kunststofflinsen und Schutzfenster heben die Schatten an: Kontrast und Sättigung in dunklen Bereichen sinken.

---

## 3. Sensor (Modul 20)

**Bayer-Mosaik + Demosaicing (21).** Jeder Pixel misst nur R, G oder B. Einfache Interpolation funktioniert in Flächen, erzeugt aber an abrupten Farb- oder Helligkeitswechseln Farbbluten; das häufigste Artefakt ist Moiré ([Wikipedia: Bayer filter](https://en.wikipedia.org/wiki/Bayer_filter)). Bilineare Interpolation erzeugt typisch **Zipper** (on/off-Muster entlang von Kanten) und **Falschfarben**, die nichts mit dem Objekt zu tun haben ([SFU-Vorlesung Demosaicing](https://www.sfu.ca/~gchapman/e895/e895l11.pdf)).
→ Modul 21 bietet bilinear (viele Artefakte) bis Malvar-He-Cutler (sauberer, aber mit Überschwingern). Das ist die wichtigste Zutat für das pixelfeine Farbchaos an Drähten, Haaren und Schrift.

**Rauschen (21/22).** Etablierte Modelle kombinieren Offset-FPN, Photonen- und Dunkelstrom-Schrotrauschen, Ausleserauschen und PRNU ([Konnik & Welsh, arXiv 1412.4031](https://ar5iv.arxiv.org/html/1412.4031)). Ein aktuelles Imatest-Modell fasst es in drei Terme: Dunkelrauschen (signalunabhängig, inkl. DSNU), Schrotrauschen (∝ √Signal) und PRNU (∝ Signal) ([Koren, EI 2026](https://www.imatest.com/wp-content/uploads/2026/04/N_Koren_Image_Sensor_Noise_Model_EI2026_final.pdf)).
Entscheidend für den Look: **Rauschen gehört vor das Demosaicing.** Dann wird es wie in echt zu farbigen, leicht länglichen „Würmern“ verschmiert. Deshalb hat Modul 21 eigene Raw-Rauschregler; Modul 22 liefert ergänzend Zeilen-/Spaltenstreifen, Hotpixel und grobkörniges Farbrauschen. Eine Kamera, die *schnell viele Bilder* macht, belichtet kurz und verstärkt hoch: `Gain` hoch → Rauschen dominiert.

**Full Well / Clipping (23).** Der Sensor sättigt im RAW-Raum *vor* dem Weißabgleich. Weil Rot und Blau danach mit ~1,5–2× verstärkt werden, kippen ausgebrannte Lichter nach Magenta, Gelb oder Cyan, solange das ISP nicht gezielt entsättigt (`HighlightRecovery`).

**Rolling Shutter (24).** CMOS liest zeilenweise aus. Kamerabewegung erzeugt Skew oder Jello. Unter LED-/Leuchtstofflicht mit 100/120 Hz Flimmern entstehen bei kurzer Belichtung wandernde horizontale Bänder.

**Auflösung/Binning (25).** Hohe Bildraten gibt es oft nur gebinnt oder mit reduzierter Auflösung, die danach hochskaliert wird.

---

## 4. ISP (Modul 30)

Die Pipeline eines einfachen ISP sieht etwa so aus: RAW → Black Level → Lens Shading → AWB → Debayer → CCM → Gamma ([libcamera, FOSDEM 2026](https://fosdem.org/2026/events/attachments/BQJPUP-libcamera-tuning/slides/267514/libcamera_rt9ymbx.pdf)). Denoise und Sharpening kommen bei Raspberry Pi hinzu. Die Pi-Tuning-Dateien wurden zuletzt so angepasst, dass ohne temporales Denoise **stärker** entrauscht und **Überschärfung** reduziert wird ([libcamera-Patch](https://patchwork.libcamera.org/series/5398/mbox)). Beide Effekte sind also beim echten Gerät relevant und hängen von Software-Version und Modus ab.

- **CCM/Crosstalk (31).** Imperfekte Farbfilter lassen Nachbarfarben durch und entsättigen das Bild; eine Farbmatrix korrigiert das nur teilweise ([US8471921](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/8471921)).
- **Tonkurve (32).** Harte Gamma-Kurve, früher Clip, angehobenes Schwarz, wenig Dynamik, ganz anders als ACES.
- **Denoise (33).** Luma vorsichtig, Chroma aggressiv: Flächen werden wachsig, Farbe blutet über Kanten.
- **Sharpening (34).** Halos; in RGB statt Luma geschärft, werden CA- und Demosaic-Säume zusätzlich verstärkt.

## 5. Kodierung (Modul 40)

- **JPEG/MJPEG/H.264-Intra (41).** 8×8-DCT, Quantisierung mit den Standardtabellen (JPEG Annex K), 4:2:0. Erzeugt Blockkanten, Ringing (Mosquito Noise) und Farbverlust. `QualityJitter` + `JitterAnimate` imitieren schwankende Bitraten wie bei Videocodecs.
- **Chroma-Subsampling (42).** Farbe in halber oder Viertel-Auflösung.
- **Bittiefe/Range (43).** Banding in Verläufen, falsch interpretierte Video-Range (16–235).

---

## Referenzbilder lesen

So ordnest du die Artefakte eines echten Referenzbildes den Modulen zu (am besten 200–400 % Zoom, Ecke **und** Mitte vergleichen):

| Beobachtung | Ursache | Modul / Regler |
|---|---|---|
| Säume nur am Rand, in der Mitte keine | laterale CA | 12 `CA_Pixels` |
| Säume links anders als rechts | Dezentrierung | 12 `PrismX/Y`, `CenterX/Y` |
| Säume lila/grün statt rot/cyan | Sekundärspektrum | 12 `Secondary` |
| Säume auch in der Bildmitte, rundum gleich | axiale CA | 13 `BlurR/BlurB` |
| lila Halo neben hellem Himmel | Purple Fringing | 13 `Fringe*` |
| bunte Einzelpixel/Muster an feinen Details | Demosaicing | 21 `Demosaic`, `Amount` |
| Farbe springt in 8- oder 16-px-Blöcken | Kompression | 41 |
| heller/dunkler Doppelrand an Kanten | Nachschärfen | 34 |
| Farbsaum mit Halo verstärkt | Schärfen in RGB | 34 `LumaOnly` ↓ |
| Ecken rosa/grünlich | CRA-Mismatch | 15 `ShadeTint`, `ShadeAmount` |
| weiche Farbwolken in Flächen | ALSC-Rest | 15 `Blotch` |
| Rauschen grobkörnig und farbig, kein Pixelrauschen | Raw-Rauschen + Demosaic + Chroma-Denoise | 21 `NoiseShot`, 22 `ChromaGrain`, 33 |
| ausgebrannte Lichter rosa | RAW-Clip vor WB | 23 `HighlightRecovery` ↓ |
| feine Texturen (Gras, Haut) wachsig | Denoise | 33 `LumaDenoise` |

Arbeite **Stufe für Stufe in Pipeline-Reihenfolge**: erst die Optik (Mitte gegen Ecke), dann Sensor (Pixelstruktur), dann ISP (Kanten, Flächen), zuletzt die Kompression. Spätere Stufen verstärken oder verdecken frühere.

## Weiterführend (nicht umgesetzt, aber machbar)

- **Tiefenabhängige axiale CA:** Mit *SceneTexture: SceneDepth* (Index 1) lässt sich Blau vor und Rot hinter der Fokusebene unschärfer machen; dabei wechselt die Saumfarbe mit der Tiefe (magenta vor, grün hinter dem Fokus). Ob der Path Tracer eine gültige SceneDepth liefert, musst du in deiner UE-Version prüfen.
- **Echter Rolling Shutter für Objektbewegung:** braucht den Velocity-Buffer, den der Path Tracer nicht liefert. Alternative: Bild in MRQ mit Sub-Frame-Zeilenversatz rendern.
- **Mehrpass mit User Scene Textures:** UE 5.5+ erlaubt selbst definierte Zwischen-Render-Targets für Post-Process-Materialien ([Epic Docs](https://dev.epicgames.com/documentation/unreal-engine/post-process-material-user-scene-textures-in-unreal-engine)). Damit könnten große Blurs separiert und JPEG zweistufig (DCT → IDCT) gerechnet werden, was schneller ist.
