# Setup in Unreal Engine 5.7

## Material-Grundeinstellungen

| Einstellung | Wert |
|---|---|
| Material Domain | `Post Process` |
| Blendable Location | je nach Effekt (Header der `.hlsl`-Datei) |
| Blendable Priority | Reihenfolge innerhalb derselben Location (klein = früher) |
| Output Alpha | aus |

Ausgang des letzten Custom Nodes → **Emissive Color**.

## Blendable Locations: wo was hingehört

| Location | Inhalt von PostProcessInput0 | CamFX-Stufen |
|---|---|---|
| **Before Tonemapping** | lineares HDR-Szenenlicht (nach TSR/TAA, vor Bloom/Tonemapper) | Optik, Sensor, WB/CCM |
| **Replacing the Tonemapper** | lineares HDR; dein Material *ist* der Tonemapper | `32_ToneCurve` oder `Uber` mit `ApplyToneCurve=1` |
| **After Tonemapping** | display-referred (0..1, sRGB-kodiert) | Denoise, Sharpen, JPEG, Chroma, Bittiefe, Grading |

Faustregel: **Physik vor dem Tonemapper, Signalverarbeitung danach.** Optik und Sensor arbeiten mit Licht (linear), ISP-Filter und Kompression mit kodierten Pixelwerten.

Path Tracer: Post-Process-Materialien wirken auf das path-getracete Bild, auch in Movie Render Queue. Stelle die Belichtung fest ein (Manual Exposure), damit `FullWell` und Rausch-Startwerte stabil bleiben.

## Custom Node Schritt für Schritt

1. Rechtsklick → **Custom**.
2. *Output Type* = `CMOT Float3`.
3. *Code*: gesamten Dateiinhalt einfügen (Kommentare dürfen drin bleiben).
4. *Inputs*: mit `+` anlegen, Namen **exakt** wie im Header, **gleiche Reihenfolge**.
5. Verbinden:

| Input-Art im Header | Node in Unreal |
|---|---|
| `TexCoord` | TextureCoordinate, Coordinate Index 0 |
| `SceneTexture` | SceneTexture, *Scene Texture Id* = PostProcessInput0, Ausgang **Color** |
| `ViewSize` | ViewSize |
| `Time` | Time |
| `Chain` | Ausgang des vorherigen Custom Nodes, oder SceneTexture → Color |
| `@Param` | ScalarParameter (Default/Slider aus dem Header) |
| `@Color` | VectorParameter |

### Warum der Input „Scene“?

`SceneTextureLookup()` gibt es im generierten Shader nur, wenn das Material irgendwo einen SceneTexture-Node verwendet. Unter Substrate bekommt der Custom-HLSL-Node den nötigen Hilfscode nicht automatisch; erst ein regulärer SceneTexture-Node zwingt Unreal, ihn einzubinden ([Forum](https://forums.unrealengine.com/t/scenetexturelookup-hlsl-function-no-longer-works-in-substrate/1302873)). Daher hat jeder räumliche Node einen Dummy-Input `Scene`.

### Warum `ViewportUVToSceneTextureUV`?

`SceneTextureLookup` erwartet Buffer-UVs, nicht Viewport-UVs. Ohne Umrechnung ist das Bild im Editor-Viewport verschoben oder verzerrt. Laut Epic ist das „By Design“, und die Umrechnung über `ViewportUVToSceneTextureUV(UV, 14)` ist der dokumentierte Weg ([Forum](https://forums.unrealengine.com/t/wrong-uv-coordinates-in-custom-node/419665)). Der Engine-eigene SceneTexture-Node erzeugt intern genau `ClampSceneTextureUV(ViewportUVToSceneTextureUV(...))` ([UE-360005](https://issues.unrealengine.com/issue/UE-360005)). Diese Kette steckt in jedem CamFX-Node in der Funktion `S()`.

`14` ist die ID von *PostProcessInput0*.

### Pre-Exposure (wichtig, in UE getestet)

Vor dem Tonemapper ist *PostProcessInput0* **pre-exposed**, also schon mit der aktuellen Belichtung multipliziert. Ein roher `SceneTextureLookup` liefert genau diese Werte. Unreal multipliziert aber den Ausgang eines Post-Process-Materials (Before Tonemapping) noch einmal mit `View.PreExposure`, und der SceneTexture-Node liefert die Werte *ohne* Pre-Exposure. Ohne Korrektur würden räumliche Nodes das Bild um die Pre-Exposure aufhellen. In der Praxis waren das ≈ +1 EV, und mit Auto-Exposure schaukelt sich das Bild bis zu Schwarz oder Weiß auf.

Darum steht in jedem Node:

```hlsl
#if POST_PROCESS_MATERIAL_BEFORE_TONEMAP
float PX = View.PreExposure;
#else
float PX = 1.0;
#endif
...
return (ergebnis) / PX;
```

und Punkt-Effekte rechnen mit `In.rgb * PX`. Alle Nodes arbeiten damit intern im **pre-exposed Raum**, in dem Mittelgrau unabhängig von der Szenenhelligkeit etwa 0.18 ist. Darauf beziehen sich Schwellen wie `FullWell` oder `FringeThreshold`. Im Slot *Replacing the Tonemapper* ist der Makro nicht gesetzt; `32_ToneCurve` holt die Pre-Exposure dort deshalb immer selbst zurück.

## Paste-Dateien (`paste/*.t3d.txt`)

Unreal kopiert Material-Nodes als Text (T3D). `tools/make_paste.py` erzeugt aus jeder `.hlsl`-Datei so einen Text mit:

- Custom Node inkl. Code, Output-Typ und allen Inputs
- den Engine-Nodes (TexCoord, SceneTexture, ViewSize, Time)
- einem Parameter-Node pro Regler mit Default, Slider-Bereich, Gruppe und Beschreibung
- den Verbindungen

Benutzung: Datei öffnen → alles kopieren → im Material-Editor in den Graph klicken → **Strg+V** → Custom-Node-Ausgang an *Emissive Color*.

> Das Format ist undokumentiert und hier nicht in 5.7 getestet. Wenn nach dem Einfügen Verbindungen fehlen, verbinde sie per Hand (die Nodes liegen in Input-Reihenfolge untereinander). Wenn gar nichts eingefügt wird, nutze den manuellen Weg oben. In beiden Fällen gilt: Code und Input-Liste sind identisch.

## Kosten

Grob in Texturzugriffen pro Pixel: Punkt-Effekte 0–1, Optik 12–64, Bayer 25, Denoise 49, JPEG 128, Uber ≈ 90. Für Stills und MRQ ist das unkritisch. Im Editor-Viewport bei 4K kann es ruckeln; dann `Samples`-Regler senken oder den Viewport kleiner ziehen.

## Fehlerbehebung

| Symptom | Ursache / Lösung |
|---|---|
| `undeclared identifier 'SceneTextureLookup'` | SceneTexture-Node (PostProcessInput0) fehlt oder ist nicht verbunden → an `Scene` hängen |
| `undeclared identifier '<Name>'` | Input-Name falsch geschrieben (Groß/Klein!) |
| Bild verschoben/gestaucht | `UV` nicht an TextureCoordinate 0 oder ScreenPosition → ViewportUV gehängt |
| alles schwarz | Output Type nicht Float3, oder Ausgang nicht an Emissive |
| Bild wird mit räumlichen Nodes heller/dunkler als ohne | Pre-Exposure-Block fehlt (eigener Node) → siehe Abschnitt „Pre-Exposure“ |
| Effekt zu schwach/stark nur bei Path Tracing | Belichtung: Before-Tonemapping-Werte hängen von der Exposure ab → `FullWell`, `HalationThreshold`, Rauschwerte anpassen |
| Rauschen steht still | `Time` verbunden? Im Editor *Realtime* an? `Animate`=1? |
| JPEG-Blöcke verschwimmen | Node sitzt *Before Tonemapping* hinter TSR → *After Tonemapping* nutzen; Screen Percentage 100 % |
| Compile-Fehler bei `for`-Variable | ältere Compiler mögen keine doppelten Schleifenvariablen; Variable umbenennen |
| Fehler in `struct CamFX` | sehr selten: Struct-Methoden nicht unterstützt → Funktionen inline in den Hauptcode ziehen |
