// =====================================================================
// CamFX :: 41 JPEG / Video-Intra-Kompression (echte 8x8-DCT, 1 Pass)
// ---------------------------------------------------------------------
// Pro Pixel wird sein kompletter 8x8-Block gelesen, DCT-transformiert,
// mit den Standard-JPEG-Tabellen (Annex K, IJG-Qualitaetsskalierung)
// quantisiert und rekonstruiert. Ergebnis sind echte Blockkanten,
// Ringing/Mosquito-Rauschen an Kanten und Farbverlust durch 4:2:0.
// QualityJitter variiert die Qualitaet pro 16x16-Makroblock (und mit
// JitterAnimate pro Bild) -> eher Video-Codec-Charakter (H.264/MJPEG
// bei knapper Bitrate).
// Kosten: 128 Texturzugriffe + ~3.5k MACs/Pixel. Fuer Stills/MRQ ok.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: After Tonemapping (als LETZTER Schritt)
// ---------------------------------------------------------------------
// @Input UV             TexCoord
// @Input Scene          SceneTexture
// @Input ViewSize       ViewSize
// @Input TimeSec        Time
// @Param Amount         1.0  0   1    Mischung mit Original
// @Param Quality        40   1   100  JPEG-Qualitaet (IJG-Skala)
// @Param ChromaQuality  40   1   100  Qualitaet der Farbkanaele
// @Param Subsampling    1    0   1    1 = 4:2:0, 0 = 4:4:4
// @Param QualityJitter  0    0   50   Qualitaetsschwankung pro Makroblock
// @Param JitterAnimate  0    0   1    1 = Schwankung wechselt pro Bild
// @Param FPS            30   1   240  Bildrate fuer JitterAnimate
// @Param InputIsLinear  0    0   1    1 = Node sitzt vor dem Tonemapper
// @Output Float3
// =====================================================================

struct CamFX
{
    float3 S(float2 uv)
    {
        float2 b = ClampSceneTextureUV(ViewportUVToSceneTextureUV(uv, 14), 14);
        return SceneTextureLookup(b, 14, true).rgb;
    }
    uint H(uint v)
    {
        v = v * 747796405u + 2891336453u;
        uint w = ((v >> ((v >> 28u) + 4u)) ^ v) * 277803737u;
        return (w >> 22u) ^ w;
    }
    float R(int3 p) { return float(H(uint(p.x) + H(uint(p.y) + H(uint(p.z))))) * (1.0 / 4294967295.0); }
    float3 ToSRGB(float3 y)
    {
        y = saturate(y);
        return lerp(y * 12.92, 1.055 * pow(y, 1.0 / 2.4) - 0.055, step(0.0031308, y));
    }
    float3 ToLin(float3 e)
    {
        return lerp(e / 12.92, pow((e + 0.055) / 1.055, 2.4), step(0.04045, e));
    }
    float QStep(float t, float q)
    {
        float s = (q < 50.0) ? 5000.0 / q : 200.0 - 2.0 * q;
        return clamp(floor((t * s + 50.0) / 100.0), 1.0, 255.0);
    }
    // Vorwaerts-DCT, Quantisierung, Rueckwaerts-DCT nur fuer Pixel p.
    float DCTQ(float b[64], float Ct[64], float Qt[64], float q, int2 p)
    {
        float tmp[64];
        [loop] for (int y = 0; y < 8; y++)
            [unroll] for (int u = 0; u < 8; u++)
            {
                float s = 0.0;
                [unroll] for (int x = 0; x < 8; x++) s += Ct[u * 8 + x] * b[y * 8 + x];
                tmp[y * 8 + u] = s;
            }
        float res = 0.0;
        [loop] for (int v = 0; v < 8; v++)
            [unroll] for (int u2 = 0; u2 < 8; u2++)
            {
                float F = 0.0;
                [unroll] for (int y2 = 0; y2 < 8; y2++) F += Ct[v * 8 + y2] * tmp[y2 * 8 + u2];
                float qq = QStep(Qt[v * 8 + u2], q);
                F = round(F / qq) * qq;
                res += Ct[v * 8 + p.y] * Ct[u2 * 8 + p.x] * F;
            }
        return res;
    }
};

static const float QL[64] = {
    16, 11, 10, 16, 24, 40, 51, 61,
    12, 12, 14, 19, 26, 58, 60, 55,
    14, 13, 16, 24, 40, 57, 69, 56,
    14, 17, 22, 29, 51, 87, 80, 62,
    18, 22, 37, 56, 68,109,103, 77,
    24, 35, 55, 64, 81,104,113, 92,
    49, 64, 78, 87,103,121,120,101,
    72, 92, 95, 98,112,100,103, 99 };
static const float QC[64] = {
    17, 18, 24, 47, 99, 99, 99, 99,
    18, 21, 26, 66, 99, 99, 99, 99,
    24, 26, 56, 99, 99, 99, 99, 99,
    47, 66, 99, 99, 99, 99, 99, 99,
    99, 99, 99, 99, 99, 99, 99, 99,
    99, 99, 99, 99, 99, 99, 99, 99,
    99, 99, 99, 99, 99, 99, 99, 99,
    99, 99, 99, 99, 99, 99, 99, 99 };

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

float2 pxl = floor(UV * ViewSize);

// Kosinus-Basis (orthonormal, entspricht JPEG-Normierung)
float Ct[64];
[unroll] for (int cu = 0; cu < 8; cu++)
    [unroll] for (int cx = 0; cx < 8; cx++)
        Ct[cu * 8 + cx] = (cu == 0 ? 0.35355339 : 0.5) * cos((2.0 * cx + 1.0) * cu * 3.14159265 / 16.0);

// Qualitaet pro Makroblock
int2  mb  = int2(floor(pxl / 16.0));
int   frm = (int)floor(TimeSec * FPS * JitterAnimate);
float jit = (fx.R(int3(mb, frm)) * 2.0 - 1.0) * QualityJitter;
float qY  = clamp(Quality + jit, 1.0, 100.0);
float qC  = clamp(ChromaQuality + jit, 1.0, 100.0);

// Luma-Block
float2 bo = floor(pxl / 8.0) * 8.0;
int2   lp = int2(pxl - bo);
// Chroma-Block (4:2:0 -> 16x16 Pixel, je 2x2 gemittelt)
bool   sub = Subsampling > 0.5;
float2 co  = sub ? floor(pxl / 16.0) * 16.0 : bo;
int2   cp  = sub ? int2((pxl - co) / 2.0) : lp;
float  cs  = sub ? 2.0 : 1.0;      // Schrittweite
float  ch  = sub ? 1.0 : 0.5;      // Offset: Ecke zwischen 4 Pixeln = 2x2-Mittel

float bY[64], bCb[64], bCr[64];
[loop] for (int bj = 0; bj < 8; bj++)
{
    [loop] for (int bi = 0; bi < 8; bi++)
    {
        float3 c = fx.S((bo + float2(bi, bj) + 0.5) / ViewSize);
        if (InputIsLinear > 0.5) c = fx.ToSRGB(c);
        bY[bj * 8 + bi] = dot(saturate(c), float3(0.299, 0.587, 0.114)) * 255.0 - 128.0;

        float3 k = fx.S((co + float2(bi, bj) * cs + ch) / ViewSize);
        if (InputIsLinear > 0.5) k = fx.ToSRGB(k);
        k = saturate(k);
        bCb[bj * 8 + bi] = dot(k, float3(-0.168736, -0.331264, 0.5)) * 255.0;
        bCr[bj * 8 + bi] = dot(k, float3(0.5, -0.418688, -0.081312)) * 255.0;
    }
}

float Y  = (fx.DCTQ(bY,  Ct, QL, qY, lp) + 128.0) / 255.0;
float Cb =  fx.DCTQ(bCb, Ct, QC, qC, cp) / 255.0;
float Cr =  fx.DCTQ(bCr, Ct, QC, qC, cp) / 255.0;
float3 rgb = saturate(float3(Y + 1.402 * Cr,
                             Y - 0.344136 * Cb - 0.714136 * Cr,
                             Y + 1.772 * Cb));
if (InputIsLinear > 0.5) rgb = fx.ToLin(rgb);

float3 src = fx.S(UV);
return (lerp(src, rgb, Amount)) / PX;
