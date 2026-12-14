// =====================================================================
// CamFX :: 31 Weissabgleich-Fehler + Farbmatrix (CCM) + Saettigung
// ---------------------------------------------------------------------
// Billige Farbfilter lassen Nachbarfarben durch (spektraler Crosstalk);
// die Farbmatrix des ISP korrigiert das nur teilweise -> Farben wirken
// entsaettigt und ungleichmaessig verschoben (Gruen/Rot leiden zuerst).
// AWB (Grey World o.ae.) liegt oft daneben -> Temperatur/Tint-Stich.
// Punkt-Effekt, verkettbar.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping (linear)
// ---------------------------------------------------------------------
// @Input In           Chain
// @Param Temperature  0.0  -1   1   + waermer (orange), - kuehler (blau)
// @Param Tint         0.0  -1   1   + magenta, - gruen
// @Param Crosstalk    0.12  0   0.5 Kanalmischung (unvollstaendige CCM)
// @Param Saturation   0.85  0   2   Saettigung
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
float3 c  = max((In.rgb * PX), 0.0);
float3 lw = float3(0.2126, 0.7152, 0.0722);

float3 wb = float3(1.0 + 0.3 * Temperature, 1.0 - 0.2 * Tint, 1.0 - 0.3 * Temperature);
wb /= dot(wb, lw);
c *= wb;

float x = Crosstalk;
float3x3 M = float3x3(1.0 - 1.4 * x, 1.0 * x,       0.4 * x,
                      0.6 * x,       1.0 - 1.2 * x, 0.6 * x,
                      0.3 * x,       1.1 * x,       1.0 - 1.4 * x);
c = mul(M, c);

float l = dot(c, lw);
return (max(lerp(l.xxx, c, Saturation), 0.0)) / PX;
