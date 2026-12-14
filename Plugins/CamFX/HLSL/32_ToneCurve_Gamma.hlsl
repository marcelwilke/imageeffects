// =====================================================================
// CamFX :: 32 Kamera-Tonkurve + Gamma (statt Film-Tonemapper)
// ---------------------------------------------------------------------
// Kleine Kameras haben eine harte, kontrastreiche Gammakurve mit fruehem
// Highlight-Clip, angehobenem Schwarz (Streulicht/Black-Level) und wenig
// Dynamikumfang - ganz anders als ACES/Filmic.
// Verwendung A (empfohlen): Blendable Location "Replacing the Tonemapper",
//   OutputLinear = 0 -> gibt display-referred (sRGB) aus.
// Verwendung B: Before Tonemapping mit OutputLinear = 1 (dekodiert wieder
//   linear; UE-Tonemapper wirkt dann zusaetzlich - nur fuer Tests).
// Punkt-Effekt, verkettbar.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// ---------------------------------------------------------------------
// @Input In           Chain
// @Param Exposure     0.0   -6   6    Belichtung (EV)
// @Param Contrast     1.15   0.5 2    Kontrast um Mittelgrau
// @Param Shoulder     0.5    0   1    0 weicher Rolloff .. 1 harter Clip
// @Param BlackLift    0.02   0   0.2  angehobenes Schwarz
// @Param OutputLinear 0      0   1    1 = Ergebnis wieder linear ausgeben
// @Output Float3
// =====================================================================

// Pre-Exposure: PostProcessInput0 ist vor dem Tonemapper "pre-exposed",
// der Material-Ausgang wird von UE wieder mit PreExposure multipliziert.
// Wir rechnen intern im pre-exposed Raum (Mittelgrau ~0.18) und geben
// am Ende durch PX geteilt zurueck. After Tonemapping: PX = 1.
#if POST_PROCESS_MATERIAL_BEFORE_TONEMAP
float PX = View.PreExposure;
#else
float PX = 1.0;
#endif
// Der SceneTexture-Node liefert PostProcessInput0 auch im Slot
// "Replacing the Tonemapper" ohne Pre-Exposure -> hier immer zurueckholen.
float3 x = max(In.rgb * View.PreExposure, 0.0) * exp2(Exposure);

// Highlight-Rolloff (erweitertes Reinhard mit Weisspunkt W)
float  W  = lerp(16.0, 1.2, Shoulder);
float3 y  = x * (1.0 + x / (W * W)) / (1.0 + x);
y = saturate(y);

// Kontrast im Log-Raum um 0.18
float3 lg = log2(max(y, 1e-6) / 0.18) * Contrast;
y = saturate(0.18 * exp2(lg));

// sRGB-OETF
float3 lo  = y * 12.92;
float3 hi  = 1.055 * pow(y, 1.0 / 2.4) - 0.055;
float3 enc = lerp(lo, hi, step(0.0031308, y));
enc = BlackLift + enc * (1.0 - BlackLift);

if (OutputLinear > 0.5)
{
    float3 dlo = enc / 12.92;
    float3 dhi = pow((enc + 0.055) / 1.055, 2.4);
    enc = lerp(dlo, dhi, step(0.04045, enc));
}
return (enc) / PX;
