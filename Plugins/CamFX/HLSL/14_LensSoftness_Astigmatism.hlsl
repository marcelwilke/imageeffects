// =====================================================================
// CamFX :: 14 Lens Softness / Bildfeldwoelbung / Astigmatismus
// ---------------------------------------------------------------------
// Billige Objektive sind in der Mitte brauchbar, zum Rand weich.
// Astigmatismus: Unschaerfe ist am Rand elliptisch (radial vs.
// tangential unterschiedlich) -> Punkte werden zu "Kometen"/Strichen.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping
// ---------------------------------------------------------------------
// @Input UV           TexCoord
// @Input Scene        SceneTexture
// @Input ViewSize     ViewSize
// @Param BlurCenter   0.4   0   6    Unschaerfe Bildmitte (px)
// @Param BlurEdge     2.0   0   12   zusaetzliche Unschaerfe in der Ecke (px)
// @Param EdgePower    2.0   0.5 6    Verlauf Mitte->Rand
// @Param Astigmatism  0.35 -1   1    + radial gestreckt, - tangential gestreckt
// @Param CenterX      0.0  -0.2 0.2  Schaerfezentrum X (verkippte Linse)
// @Param CenterY      0.0  -0.2 0.2  Schaerfezentrum Y
// @Param Samples      24    4   64   Qualitaet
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
float  rc     = 0.5 * length(float2(aspect, 1.0));
float  r      = saturate(length(d) / rc);
float  rad    = BlurCenter + BlurEdge * pow(r, EdgePower);
float2 er     = length(d) > 1e-5 ? normalize(d) : float2(1.0, 0.0);
float2 et     = float2(-er.y, er.x);
float  ra     = rad * (1.0 + Astigmatism);
float  ta     = rad * (1.0 - Astigmatism);

int    nS  = clamp((int)Samples, 4, 64);
float3 acc = 0.0;
float  ws  = 0.0;
[loop] for (int iS = 0; iS < nS; iS++)
{
    float2 v   = fx.Vogel(iS, nS);
    float2 off = er * v.x * ra + et * v.y * ta;   // Pixel
    float  w   = exp(-2.0 * dot(v, v));
    acc += fx.S(UV + off / ViewSize) * w;
    ws  += w;
}
return (acc / ws) / PX;
