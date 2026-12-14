// =====================================================================
// CamFX :: 33 ISP-Rauschunterdrueckung ("Aquarell"-Look, Farbbluten)
// ---------------------------------------------------------------------
// Kamera-ISPs entrauschen Luma vorsichtig (kantenerhaltend) und Chroma
// sehr aggressiv. Folge: wachsige Flaechen, verlorene Feintextur und
// Farbe, die ueber Kanten "blutet". Bilateralfilter in YCbCr.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: After Tonemapping (Display-Werte 0..1)
// ---------------------------------------------------------------------
// @Input UV            TexCoord
// @Input Scene         SceneTexture
// @Input ViewSize      ViewSize
// @Param LumaDenoise   0.4   0   1    Luma-Glaettung
// @Param ChromaDenoise 0.8   0   1    Chroma-Glaettung
// @Param Radius        3.0   0.5 12   Filterradius (px)
// @Param RangeSigma    0.06  0.005 0.5 Kantenschwelle (kleiner = kantentreuer)
// @Output Float3
// =====================================================================

struct CamFX
{
    float3 S(float2 uv)
    {
        float2 b = ClampSceneTextureUV(ViewportUVToSceneTextureUV(uv, 14), 14);
        return SceneTextureLookup(b, 14, true).rgb;
    }
    float3 ToYCC(float3 c)
    {
        return float3(dot(c, float3(0.299, 0.587, 0.114)),
                      dot(c, float3(-0.168736, -0.331264, 0.5)),
                      dot(c, float3(0.5, -0.418688, -0.081312)));
    }
    float3 ToRGB(float3 y)
    {
        return float3(y.x + 1.402 * y.z,
                      y.x - 0.344136 * y.y - 0.714136 * y.z,
                      y.x + 1.772 * y.y);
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

float3 y0 = fx.ToYCC(fx.S(UV));
float  ya = 0.0, wy = 0.0;
float2 ca = 0.0;
float  wc = 0.0;
float  is2 = 1.0 / (2.0 * RangeSigma * RangeSigma);
float  ic2 = is2 / 16.0;               // Chroma ignoriert Kanten weitgehend
float  st  = Radius / 3.0;
[loop] for (int jj = -3; jj <= 3; jj++)
{
    [loop] for (int ii = -3; ii <= 3; ii++)
    {
        float3 yc = fx.ToYCC(fx.S(UV + float2(ii, jj) * st / ViewSize));
        float  ws = exp(-(ii * ii + jj * jj) / 4.5);
        float  dl = yc.x - y0.x;
        float  w1 = ws * exp(-dl * dl * is2);
        float  w2 = ws * exp(-dl * dl * ic2);
        ya += yc.x * w1;  wy += w1;
        ca += yc.yz * w2; wc += w2;
    }
}
float3 o = float3(lerp(y0.x, ya / wy, LumaDenoise), lerp(y0.yz, ca / wc, ChromaDenoise));
return (fx.ToRGB(o)) / PX;
