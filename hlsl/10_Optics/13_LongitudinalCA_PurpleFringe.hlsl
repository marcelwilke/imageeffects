// =====================================================================
// CamFX :: 13 Longitudinal (axiale) CA + Purple Fringing
// ---------------------------------------------------------------------
// Axiale CA: Wellenlaengen fokussieren in verschiedenen Ebenen. Die
// Fokussierung sitzt meist auf Gruen, Rot und v.a. Blau/Violett sind
// unscharf -> farbige Saeume RUNDUM an Kontrastkanten, auch in der
// Bildmitte (Unterschied zur lateralen CA, die radial waechst).
// Purple Fringe: lila Halo neben hellen/ueberstrahlten Flaechen
// (Zweige vor Himmel, Fensterrahmen). Hier ueber Highlight-Energie.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping (braucht HDR)
// ---------------------------------------------------------------------
// @Input UV              TexCoord
// @Input Scene           SceneTexture
// @Input ViewSize        ViewSize
// @Param BlurR           0.8   0   8     Unschaerferadius Rot (px)
// @Param BlurG           0.0   0   8     Unschaerferadius Gruen (px, meist Fokus)
// @Param BlurB           1.8   0   8     Unschaerferadius Blau (px)
// @Param FringeAmount    0.6   0   4     Staerke Purple Fringe
// @Param FringeRadius    5.0   0.5 30    Reichweite des Saums (px)
// @Param FringeThreshold 1.0   0.05 20   ab dieser Luminanz zaehlt ein Highlight (linear)
// @Color FringeTint      0.55 0.12 1.0   Farbe des Saums
// @Output Float3
// =====================================================================

struct CamFX
{
    float3 S(float2 uv)
    {
        float2 b = ClampSceneTextureUV(ViewportUVToSceneTextureUV(uv, 14), 14);
        return SceneTextureLookup(b, 14, true).rgb;
    }
    float2 Vogel(int i, int n)
    {
        float r = sqrt((i + 0.5) / n);
        float a = i * 2.39996323;
        return r * float2(cos(a), sin(a));
    }
    float Lum(float3 c) { return dot(c, float3(0.2126, 0.7152, 0.0722)); }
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

float2 ip = 1.0 / ViewSize;
const int N = 24;

float3 col  = 0.0;
float  hiE  = 0.0;
[loop] for (int iT = 0; iT < N; iT++)
{
    float2 v = fx.Vogel(iT, N);
    col.r += fx.S(UV + v * BlurR * ip).r;
    col.g += fx.S(UV + v * BlurG * ip).g;
    col.b += fx.S(UV + v * BlurB * ip).b;
    float3 h = fx.S(UV + v * FringeRadius * ip);
    hiE += max(fx.Lum(h) - FringeThreshold, 0.0);
}
col /= N;
hiE /= N;

// kein Saum IN der hellen Flaeche selbst, nur daneben
float  l0     = fx.Lum(fx.S(UV));
float  inside = saturate((l0 - FringeThreshold) / max(FringeThreshold, 1e-3));
float3 fringe = FringeTint.rgb * hiE * FringeAmount * (1.0 - inside);
return (col + fringe) / PX;
