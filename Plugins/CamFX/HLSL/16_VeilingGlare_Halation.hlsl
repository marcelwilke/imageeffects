// =====================================================================
// CamFX :: 16 Veiling Glare (Streulicht) + Halation
// ---------------------------------------------------------------------
// Veiling Glare: Streulicht im Objektiv (unvergütete/verschmutzte
// Kunststofflinsen, Schutzfenster) hebt die Schatten an, Kontrast sinkt.
// Halation: weicher, getoenter Schein um sehr helle Stellen.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping (braucht HDR)
// ---------------------------------------------------------------------
// @Input UV                 TexCoord
// @Input Scene              SceneTexture
// @Input ViewSize           ViewSize
// @Param Glare              0.03  0   0.5  Anteil Streulicht (hebt Schwarz)
// @Param GlareRadius        0.25  0.02 1   Reichweite in Bildhoehen
// @Param Halation           0.15  0   2    Staerke Schein um Highlights
// @Param HalationRadius     10    1   80   Radius (px)
// @Param HalationThreshold  1.0   0   20   ab welcher Luminanz (linear)
// @Color HalationTint       1.0 0.55 0.35  Farbe des Scheins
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
const int N = 32;
float3 c0 = fx.S(UV);
float3 gl = 0.0;
float3 ha = 0.0;
[loop] for (int iT = 0; iT < N; iT++)
{
    float2 v = fx.Vogel(iT, N);
    gl += fx.S(UV + v * GlareRadius * ViewSize.y * ip);
    float3 h = fx.S(UV + v * HalationRadius * ip);
    ha += h * saturate(fx.Lum(h) - HalationThreshold);
}
gl /= N;
ha /= N;
return (c0 + gl * Glare + ha * HalationTint.rgb * Halation) / PX;
