// =====================================================================
// CamFX :: 12 Lateral Chromatic Aberration (spektral, "chaotisch")
// ---------------------------------------------------------------------
// Kein simpler R/G/B-Layer-Shift. Stattdessen:
//  * N Wellenlaengen-Samples (400-700 nm) mit eigener Vergroesserung,
//    per Spektral->RGB-Gewichtung wieder zusammengesetzt -> weiche,
//    regenbogenartige Saeume statt drei harter Kopien.
//  * Secondary: quadratischer Spektralterm (Sekundaerspektrum). Gruen
//    weicht anders ab als Rot/Blau -> lila/gruene Saeume wie bei echten
//    (teil-)korrigierten Objektiven.
//  * Nonlinear: Feldabhaengigkeit (r^2) -> Saeume wachsen zum Rand
//    ueberproportional.
//  * Prism: dezentriertes Linsenelement wirkt wie schwaches Prisma ->
//    konstanter Farbversatz, macht die CA asymmetrisch (links != rechts).
//  * Wobble: niederfrequentes Rauschfeld auf der Dispersion -> lokale
//    Unregelmaessigkeiten (gespritzte Kunststoff-Asphaeren, Toleranzen).
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping
// ---------------------------------------------------------------------
// @Input UV          TexCoord
// @Input Scene       SceneTexture
// @Input ViewSize    ViewSize
// @Param Amount      1.0   0   1     Mischung mit Original
// @Param CA_Pixels   2.0   0   12    Saumbreite violett<->rot in der Bildecke (px)
// @Param Secondary   0.6  -2   2     Sekundaerspektrum (lila/gruen statt rot/blau)
// @Param Nonlinear   0.5  -1   3     zusaetzliches Wachstum zum Rand (r^2)
// @Param PrismX      0.3  -4   4     konstanter Farbversatz X (px), Dezentrierung
// @Param PrismY     -0.2  -4   4     konstanter Farbversatz Y (px)
// @Param Wobble      0.6   0   4     chaotische lokale Abweichung (px)
// @Param WobbleScale 4.0   0.5 20    Frequenz des Wobble-Feldes
// @Param CenterX     0.0  -0.2 0.2   CA-Zentrum X (UV)
// @Param CenterY     0.0  -0.2 0.2   CA-Zentrum Y (UV)
// @Param Samples     12    3   32    Wellenlaengen-Samples (Qualitaet/Kosten)
// @Output Float3
// =====================================================================

struct CamFX
{
    float3 S(float2 uv)
    {
        float2 b = ClampSceneTextureUV(ViewportUVToSceneTextureUV(uv, 14), 14);
        return SceneTextureLookup(b, 14, true).rgb;
    }
    float Hash21(float2 p)
    {
        p = frac(p * float2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return frac(p.x * p.y);
    }
    float VNoise(float2 x) // glattes Value-Noise, -1..1
    {
        float2 i = floor(x);
        float2 f = frac(x);
        float2 u = f * f * (3.0 - 2.0 * f);
        float a = Hash21(i);
        float b = Hash21(i + float2(1, 0));
        float c = Hash21(i + float2(0, 1));
        float d = Hash21(i + float2(1, 1));
        return lerp(lerp(a, b, u.x), lerp(c, d, u.x), u.y) * 2.0 - 1.0;
    }
    float G(float x, float m, float w) { float t = (x - m) / w; return exp(-t * t); }
    // t: 0 = 400 nm (violett) ... 1 = 700 nm (rot). Violett traegt etwas Rot (-> lila).
    float3 Spec(float t)
    {
        return float3(G(t, 0.78, 0.17) + 0.30 * G(t, 0.02, 0.07),
                      G(t, 0.50, 0.15),
                      G(t, 0.20, 0.13));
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
float2 ctr    = 0.5 + float2(CenterX, CenterY);
float2 d      = (UV - ctr) * float2(aspect, 1.0);   // Bildhoehen-Einheiten
float  rc     = 0.5 * length(float2(aspect, 1.0));  // Eckdistanz
float  r      = length(d) / rc;                     // 0 Mitte .. 1 Ecke
float  px     = 1.0 / ViewSize.y;                   // 1 Pixel in d-Einheiten

float2 wob = float2(fx.VNoise(UV * float2(aspect, 1.0) * WobbleScale + 13.1),
                    fx.VNoise(UV * float2(aspect, 1.0) * WobbleScale + 71.7));

int    nS   = clamp((int)Samples, 3, 32);
float3 acc  = 0.0;
float3 wsum = 0.0;
[loop] for (int iS = 0; iS < nS; iS++)
{
    float t = (iS + 0.5) / nS;
    float s = t * 2.0 - 1.0;
    float f = s + Secondary * (s * s - 1.0 / 3.0);
    float m = 1.0 + 0.5 * CA_Pixels * f * px / rc * (1.0 + Nonlinear * r * r);
    float2 dd = d * m
              + 0.5 * f * px * (float2(PrismX, PrismY) + wob * Wobble * (0.3 + r));
    float2 suv = ctr + dd / float2(aspect, 1.0);
    float3 w = fx.Spec(t);
    acc  += fx.S(suv) * w;
    wsum += w;
}
float3 ca  = acc / max(wsum, 1e-5);
float3 src = fx.S(UV);
return (lerp(src, ca, Amount)) / PX;
