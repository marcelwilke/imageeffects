// =====================================================================
// CamFX :: 51 Color Grading (Lift/Gamma/Gain, Saettigung, Split-Toning)
// ---------------------------------------------------------------------
// Klassisches Grading nach der Kamera-Simulation. Display-Raum (0..1).
// Lift/Gamma/Gain als Farbvektoren (neutral: 0 / 1 / 1), Split-Toning
// mit Farben (neutral: 0.5 grau).
// Punkt-Effekt, verkettbar.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: After Tonemapping
// ---------------------------------------------------------------------
// @Input In             Chain
// @Color Lift           0.0 0.0 0.0   Schatten-Offset (pro Kanal)
// @Color GammaRGB       1.0 1.0 1.0   Mitten (pro Kanal, >1 heller)
// @Color Gain           1.0 1.0 1.0   Lichter (pro Kanal)
// @Param Contrast       1.0  0   2    Kontrast um 0.5
// @Param Saturation     1.0  0   2    Saettigung
// @Param Vibrance       0.0 -1   1    Saettigung bevorzugt fuer blasse Farben
// @Param HueShift       0.0 -180 180  Farbtonrotation (Grad)
// @Color ShadowTint     0.5 0.5 0.5   Split-Toning Schatten (0.5 = neutral)
// @Color HighlightTint  0.5 0.5 0.5   Split-Toning Lichter (0.5 = neutral)
// @Param SplitAmount    0.0  0   1    Staerke Split-Toning
// @Param Fade           0.0  0   1    mattes Schwarz (Film-Fade)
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
float3 c  = saturate((In.rgb * PX));
float3 lw = float3(0.2126, 0.7152, 0.0722);

c = c * Gain.rgb + Lift.rgb * (1.0 - c);
c = pow(max(c, 0.0), 1.0 / max(GammaRGB.rgb, 0.01));
c = (c - 0.5) * Contrast + 0.5;

// Farbtonrotation um die Grauachse (Rodrigues)
float  a = radians(HueShift);
float3 k = float3(0.57735, 0.57735, 0.57735);
c = c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a));

float l   = dot(c, lw);
float sat = max(max(c.r, c.g), c.b) - min(min(c.r, c.g), c.b);
c = lerp(l.xxx, c, Saturation * (1.0 + Vibrance * (1.0 - saturate(sat * 2.0))));

float l2 = saturate(dot(c, lw));
c += (ShadowTint.rgb - 0.5) * 2.0 * SplitAmount * (1.0 - l2) * 0.25;
c += (HighlightTint.rgb - 0.5) * 2.0 * SplitAmount * l2 * 0.25;

c = Fade * 0.12 + c * (1.0 - Fade * 0.2);
return (saturate(c)) / PX;
