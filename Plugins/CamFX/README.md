# CamFX Plugin

Seed-gesteuerter Stack aus Kamera- und Sensor-Effekten (Post Process) für Unreal Engine 5.7+.
Reines C++ gegen Engine-Module, keine Fremdbibliotheken, kein Netzwerk. MIT-Lizenz.

CamFX erzeugt **keine eigenen Seeds**. Ein anderes System (Plugin, Blueprint, Sequencer, MRQ-Hook) übergibt den Seed; CamFX bildet ihn deterministisch auf einen Effekt-Stack ab. Gleicher Seed + gleicher Stack ergibt auf jedem Rechner dieselben Werte.

## Installation

1. Ordner `Plugins/CamFX` in das `Plugins`-Verzeichnis des Projekts kopieren. Das Projekt muss ein C++-Projekt sein oder wird beim ersten Öffnen dazu gebaut (Visual Studio 2022 mit C++-Workload).
2. Editor starten, **Tools → CamFX → Build CamFX Materials and Presets** (oder Konsole `CamFX.Build`).
   Das erzeugt `/CamFX/Materials/M_CamFX_*` aus `HLSL/*.hlsl` (inklusive Blendable Location und Priority) und `/CamFX/Presets/P_CamFX_*` aus `Presets/*.json`.
3. **CamFX Stack**-Actor in den Level ziehen.

## CamFX Stack (Actor)

| Eigenschaft | Bedeutung |
|---|---|
| `Preset` | Vorlage; beim ersten Zuweisen werden die Slots übernommen, `LoadPreset` / `SaveToPreset` kopieren in beide Richtungen |
| `Slots` | Effekte des Stacks: Material, `Key`, `bEnabled`, `Probability`, Parameter |
| `Slots → Scalars/Vectors` | pro Parameter `Fixed` (Wert) oder `Range` (Min–Max, per Seed gewählt). Werden beim Zuweisen eines Materials automatisch aus dessen Parametern befüllt (`SyncParameters`) |
| `Probability` | Wahrscheinlichkeit, dass der Slot bei einem Seed aktiv ist |
| `Channel` | optionaler Name, um mehrere Stacks getrennt anzusteuern |
| `Unseeded` | `Defaults`: ohne Seed die festen Werte zeigen · `Disabled`: ohne Seed nichts anzeigen |
| `Priority` | Priorität der Post-Process-Komponente (unbegrenzt) |
| `Resolved` | zeigt nach jedem Seed die tatsächlich gewählten Werte |

Die Reihenfolge der Effekte im Bild ergibt sich aus Blendable Location und Priority der Materialien, nicht aus der Slot-Reihenfolge.

### Debug im Editor

Unter **CamFX → Debug**: `DebugSeed` setzen, dann `PreviewSeed`, `PreviewNextSeed` (Seed + 1) oder `PreviewDefaults`. Das wirkt nur in der Editor-Welt und ändert nichts an der Laufzeitlogik.

## Seed von außen einspeisen

**C++** (Modul `CamFX` als Abhängigkeit):

```cpp
#include "CamFXSubsystem.h"

UCamFXSubsystem::ApplySeedInWorld(GetWorld(), Seed);           // alle Stacks
UCamFXSubsystem::ApplySeedInWorld(GetWorld(), Seed, "CamA");   // nur Channel CamA
```

oder direkt am Actor: `Stack->ApplySeed(Seed)`.

**Ohne Link-Abhängigkeit** (z. B. aus einem anderen Plugin):

```cpp
GEngine->Exec(GetWorld(), *FString::Printf(TEXT("CamFX.ApplySeed %d"), Seed));
```

**Blueprint:** `Get CamFX Subsystem → Apply Seed` oder am Actor `Apply Seed`.

**Konsole:** `CamFX.ApplySeed <Seed> [Channel]`, `CamFX.ClearSeed [Channel]`.

Nach jedem Seed feuert `OnApplied(Seed)`. `GetResolvedJson()` liefert Seed, aktive Slots und alle Werte als JSON, z. B. als Sidecar pro gerendertem Frame.

## Determinismus

Jeder Wert hängt nur von `Seed`, `Slot.Key` und Parametername ab (eigener Hash, unabhängig von Engine-Zufallsfunktionen). Slots können umsortiert und neue hinzugefügt werden, ohne dass sich die Werte bestehender Slots ändern. Eine Änderung von `Key`, `Probability` oder Min/Max verändert erwartungsgemäß das Ergebnis.

## Presets (`Presets/*.json`)

```json
{
  "slots": [
    {
      "effect": "12_LateralCA_Spectral",
      "key": "LateralCA",
      "probability": 0.9,
      "params": {
        "CA_Pixels": [0.5, 4.0],
        "Secondary": 0.6,
        "ShadeTint": [[1.0, 0.85, 0.95], [1.12, 1.0, 1.1]]
      }
    }
  ]
}
```

Zahl = fester Wert, `[min, max]` = Bereich, Farbe `[r, g, b]` fest oder `[[r, g, b], [r, g, b]]` als Bereich. Nicht genannte Parameter behalten den Repo-Default als festen Wert. Mitgeliefert: `PiCamV2`, `PiHQ_CheapLens`, `PiCamV1`, `HighFPS`, `ModularRandom`.

## Dateien

```
CamFX.uplugin
HLSL/        Custom-Node-Code (Kopie von hlsl/ im Repo, via tools/make_paste.py synchron)
Presets/     JSON-Presets
Source/CamFX/        Runtime: Stack-Actor, Subsystem, Preset-Asset, Seed-Auflösung
Source/CamFXEditor/  Editor: Material- und Preset-Builder, Tools-Menü
```
