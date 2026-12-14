// =====================================================================
// CamFX :: 42 Chroma-Subsampling + Farbversatz (schnell, ohne DCT)
// ---------------------------------------------------------------------
// Farbe wird in geringerer Aufloesung gespeichert (4:2:0 = halbe
// Breite+Hoehe, 4:1:1 = Viertel Breite). Kanten verlieren Farbe, Farbe
// laeuft ueber Kanten. ChromaShift verschiebt die Farbebene (billige
// Skalierer/Analogstrecken).
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: After Tonemapping
// ---------------------------------------------------------------------
// @Input UV           TexCoord
// @Input Scene        SceneTexture
// @Input ViewSize     ViewSize
// @Param Amount       1.0  0   1   Mischung
// @Param FactorX      2    1   4   Chroma-Teiler horizontal (2 = 4:2:x, 4 = 4:1:1)
// @Param FactorY      2    1   4   Chroma-Teiler vertikal (2 = 4:2:0)
// @Param Smooth       1.0  0   1   0 blockig (nearest) .. 1 bilinear
// @Param ChromaShiftX 0.0 -8   8   Farbversatz X (px)
// @Param ChromaShiftY 0.0 -8   8   Farbversatz Y (px)
// @Output Float3
// =====================================================================

struct CamFX
{
    float3 S(float2 uv)
    {
        float2 b = ClampSceneTextureUV(ViewportUVToSceneTextureUV(uv, 14), 14);
        return SceneTextureLookup(b, 14, true).rgb;
    }
    float2 CbCr(float3 c)
    {
        return float2(dot(c, float3(-0.168736, -0.331264, 0.5)),
                      dot(c, float3(0.5, -0.418688, -0.081312)));
    }
    // Mittelwert der Chroma ueber eine fx*fy-Zelle (max. 4x4 Taps)
    float2 Cell(float2 cell, float2 f, float2 vs)
    {
        float2 a = 0.0;
        [unroll] for (int j = 0; j < 4; j++)
            [unroll] for (int i = 0; i < 4; i++)
                a += CbCr(S((cell * f + (float2(i, j) + 0.5) / 4.0 * f) / vs));
        return a / 16.0;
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

float3 c0 = fx.S(UV);
float  Y  = dot(c0, float3(0.299, 0.587, 0.114));
float2 f  = max(floor(float2(FactorX, FactorY) + 0.5), 1.0);
float2 lp = (UV * ViewSize - float2(ChromaShiftX, ChromaShiftY)) / f - 0.5;
float2 i0 = floor(lp);
float2 t  = lerp(step(0.5, frac(lp)), frac(lp), Smooth);
float2 a  = fx.Cell(i0, f, ViewSize);
float2 b  = fx.Cell(i0 + float2(1, 0), f, ViewSize);
float2 c  = fx.Cell(i0 + float2(0, 1), f, ViewSize);
float2 d  = fx.Cell(i0 + float2(1, 1), f, ViewSize);
float2 C  = lerp(lerp(a, b, t.x), lerp(c, d, t.x), t.y);
float3 o  = float3(Y + 1.402 * C.y, Y - 0.344136 * C.x - 0.714136 * C.y, Y + 1.772 * C.x);
return (lerp(c0, o, Amount)) / PX;
