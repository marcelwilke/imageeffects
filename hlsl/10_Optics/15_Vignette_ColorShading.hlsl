// =====================================================================
// CamFX :: 15 Vignettierung + Color Shading + ALSC-Restfehler
// ---------------------------------------------------------------------
// * Vignette: natuerlicher Randlichtabfall (~cos^4).
// * Color Shading: Farbstich zum Rand. Entsteht, wenn der Hauptstrahl-
//   winkel (CRA) des Objektivs nicht zu den Mikrolinsen des Sensors passt
//   -> Licht leckt in Nachbarpixel anderer Farbe; typisch rosa/magenta
//   Ecken, je nach Objektiv auch gruen/cyan.
// * Blotch: ISPs korrigieren das ueber ein grobes Gitter (Raspberry Pi
//   ALSC: 16x12 Zellen). Rest-Fehler = weiche, fleckige Farbwolken.
// Punkt-Effekt: verkettbar ueber "In".
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping
// ---------------------------------------------------------------------
// @Input In            Chain     vorheriger Custom Node ODER SceneTexture Color
// @Input UV            TexCoord
// @Input ViewSize      ViewSize
// @Param Vignette      0.4   0   1    Staerke Randabfall
// @Param VignettePower 2.0   0.5 6    2 = cos^4-Gesetz
// @Param ShadeAmount   0.3   0   1    Staerke Farbstich am Rand
// @Color ShadeTint     1.08 0.90 1.05 Farbe in der Ecke (Faktor pro Kanal)
// @Param Blotch        0.03  0   0.2  ALSC-Restfehler (Farbwolken)
// @Param BlotchScale   1.0   0.25 4   1 = 16x12-Gitter
// @Param CenterX       0.0  -0.2 0.2  optische Mitte X
// @Param CenterY       0.0  -0.2 0.2  optische Mitte Y
// @Param Seed          0.0   0   100  anderes Fleckenmuster
// @Output Float3
// =====================================================================

struct CamFX
{
    float Hash21(float2 p)
    {
        p = frac(p * float2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return frac(p.x * p.y);
    }
    float VNoise(float2 x)
    {
        float2 i = floor(x);
        float2 f = frac(x);
        float2 u = f * f * (3.0 - 2.0 * f);
        return lerp(lerp(Hash21(i), Hash21(i + float2(1, 0)), u.x),
                    lerp(Hash21(i + float2(0, 1)), Hash21(i + float2(1, 1)), u.x), u.y) * 2.0 - 1.0;
    }
};

CamFX fx;
// Pre-Exposure: PostProcessInput0 ist vor dem Tonemapper "pre-exposed",
// der Material-Ausgang wird von UE wieder mit PreExposure multipliziert.
// Wir rechnen intern im pre-exposed Raum (Mittelgrau ~0.18) und geben
// am Ende durch PX geteilt zurueck. After Tonemapping: PX = 1.
#if POST_PROCESS_MATERIAL_BEFORE_TONEMAP
float PX = View.PreExposure;
#else
float PX = 1.0;
#endif

float  aspect = ViewSize.x / ViewSize.y;
float2 d      = (UV - 0.5 - float2(CenterX, CenterY)) * float2(aspect, 1.0);
float  r      = length(d) / (0.5 * length(float2(aspect, 1.0)));
float  r2     = r * r;

float  vig   = pow(1.0 / (1.0 + r2), VignettePower);
float  v     = lerp(1.0, vig, Vignette);
float3 shade = lerp(float3(1.0, 1.0, 1.0), ShadeTint.rgb, ShadeAmount * saturate(r2));

float2 g  = UV * float2(16.0, 12.0) * BlotchScale + Seed;
float3 bl = float3(fx.VNoise(g), fx.VNoise(g + 31.7), fx.VNoise(g + 77.3));
bl -= dot(bl, float3(1.0, 1.0, 1.0) / 3.0);   // nur Farbe, keine Helligkeit

return ((In.rgb * PX) * v * shade * (1.0 + Blotch * bl)) / PX;
