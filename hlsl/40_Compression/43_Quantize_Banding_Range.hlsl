// =====================================================================
// CamFX :: 43 Bittiefe, Banding, Full/Limited-Range-Fehler
// ---------------------------------------------------------------------
// * Bits: Quantisierung (8 bit -> Banding in Verlaeufen, 6 bit -> stark)
// * Dither: Rauschen vor der Quantisierung (versteckt Banding)
// * RangeMismatch: Video-Range (16-235) falsch interpretiert.
//   +1 = ausgewaschen (Limited als Full gelesen), -1 = abgesoffen.
// Punkt-Effekt, verkettbar.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: After Tonemapping
// ---------------------------------------------------------------------
// @Input In            Chain
// @Input UV            TexCoord
// @Input ViewSize      ViewSize
// @Param Bits          8    2   10   Bittiefe pro Kanal
// @Param Dither        0.0  0   1    Dither-Staerke
// @Param RangeMismatch 0.0 -1   1    + ausgewaschen, - abgesoffen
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
float3 c  = (In.rgb * PX);
float  lo = 16.0 / 255.0;
float  hi = 235.0 / 255.0;
if (RangeMismatch >= 0.0) c = lerp(c, lo + c * (hi - lo), RangeMismatch);
else                      c = lerp(c, (c - lo) / (hi - lo), -RangeMismatch);
c = saturate(c);

float2 p = floor(UV * ViewSize);
float  n = frac(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453) - 0.5;
float  L = exp2(floor(Bits + 0.5)) - 1.0;
return (floor(c * L + 0.5 + n * Dither) / L) / PX;
