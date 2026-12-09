// =====================================================================
// CamFX :: 25 Sensor-Aufloesung / Binning / Skalierer
// ---------------------------------------------------------------------
// Schnelle Kameramodi lesen oft gebinnt oder mit niedriger Aufloesung
// aus (z.B. 640x480 / 1332x990 @ 120 fps) und skalieren dann hoch. Das
// kostet Detail und erzeugt weiche bzw. treppige Kanten.
// Box-Downsample auf SensorWidth, dann nearest oder bilinear hoch.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping (vor Bayer-Node)
// oder After Tonemapping (als Ausgabe-Skalierer)
// ---------------------------------------------------------------------
// @Input UV           TexCoord
// @Input Scene        SceneTexture
// @Input ViewSize     ViewSize
// @Param SensorWidth  1280  64  8192  interne Breite in Pixeln
// @Param Upscale      1.0   0   1     0 nearest (Pixel) .. 1 bilinear (weich)
// @Output Float3
// =====================================================================

struct CamFX
{
    float3 S(float2 uv)
    {
        float2 b = ClampSceneTextureUV(ViewportUVToSceneTextureUV(uv, 14), 14);
        return SceneTextureLookup(b, 14, true).rgb;
    }
    // Mittelwert eines Low-Res-Pixels (4x4 Taps)
    float3 Box(float2 lp, float s, float2 vs)
    {
        float3 a = 0.0;
        [unroll] for (int j = 0; j < 4; j++)
            [unroll] for (int i = 0; i < 4; i++)
                a += S(((lp + (float2(i, j) + 0.5) / 4.0) * s) / vs);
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

float  s  = max(ViewSize.x / max(SensorWidth, 16.0), 1.0);
float2 ls = ViewSize / s;
float2 lp = UV * ls - 0.5;
float2 i0 = floor(lp);
float2 f  = frac(lp);
f = lerp(step(0.5, f), f, Upscale);
float3 a = fx.Box(i0, s, ViewSize);
float3 b = fx.Box(i0 + float2(1, 0), s, ViewSize);
float3 c = fx.Box(i0 + float2(0, 1), s, ViewSize);
float3 d = fx.Box(i0 + float2(1, 1), s, ViewSize);
return (lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y)) / PX;
