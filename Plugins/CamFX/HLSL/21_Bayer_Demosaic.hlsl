// =====================================================================
// CamFX :: 21 Bayer-Mosaik + Demosaicing (+ Crosstalk, + Raw-Rauschen)
// ---------------------------------------------------------------------
// Jeder Sensorpixel sieht nur EINE Farbe (RGGB). Das ISP rekonstruiert
// die fehlenden zwei. Das ist die Hauptquelle fuer "chaotische" Farb-
// saeume an feinen Kanten: Zipper (Reissverschluss-Muster), Falschfarben
// (bunte Einzelpixel an Haaren, Draht, Schrift), Farbmoire.
//  Demosaic 0 = bilinear (billig, viele Artefakte)
//  Demosaic 1 = Malvar-He-Cutler 5x5 (besser, aber Ueberschwinger)
// Rauschen wird optional VOR dem Demosaicing pro Rohpixel addiert -> es
// wird dabei verschmiert wie echtes Kamerarauschen (farbige "Wuermer").
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping
// ---------------------------------------------------------------------
// @Input UV            TexCoord
// @Input Scene         SceneTexture
// @Input ViewSize      ViewSize
// @Input TimeSec       Time
// @Param Amount        1.0   0   1    Mischung mit Original
// @Param Demosaic      0.0   0   1    0 bilinear .. 1 Malvar-He-Cutler
// @Param Crosstalk     0.04  0   0.5  Farbmischung zwischen Nachbarpixeln
// @Param CrosstalkEdge 0.10  0   0.5  zusaetzlicher Crosstalk zum Rand (CRA)
// @Param Phase         0     0   3    Bayer-Phase (0 RGGB,1 GRBG,2 GBRG,3 BGGR)
// @Param SensorScale   1     1   8    Sensorpixel in Bildschirmpixeln (grob)
// @Param NoiseShot     0.0   0   0.1  Schrotrauschen im Raw (vor Demosaic)
// @Param NoiseRead     0.0   0   0.05 Ausleserauschen im Raw
// @Param FPS           30    1   240  Bildrate fuer animiertes Rauschen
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
    float N(int3 p)
    {
        float u1 = max(R(p), 1e-7);
        float u2 = R(p + int3(17, 31, 7));
        return sqrt(-2.0 * log(u1)) * cos(6.2831853 * u2);
    }
    int Ch(int2 ip, int phase) // 0 R, 1 G, 2 B
    {
        int x = (ip.x + (phase & 1)) & 1;
        int y = (ip.y + (phase >> 1)) & 1;
        return (x == 0 && y == 0) ? 0 : ((x == 1 && y == 1) ? 2 : 1);
    }
    // Rohwert eines Sensorpixels
    float M(float2 sp, float scale, float2 vs, int phase, float xt, float xtEdge,
            float shot, float rd, int frame)
    {
        float2 uv = (sp + 0.5) * scale / vs;
        float3 c  = max(S(uv), 0.0);
        float2 d  = (uv - 0.5) * 2.0;
        float  x  = xt + xtEdge * saturate(dot(d, d) * 0.5);
        c = lerp(c, dot(c, float3(1.0, 1.0, 1.0) / 3.0).xxx, x);
        int2 ip = int2(sp);
        int  ch = Ch(ip, phase);
        float v = c[ch];
        v += sqrt(shot * shot * v + rd * rd) * N(int3(ip, frame));
        return max(v, 0.0);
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

float s     = max(1.0, floor(SensorScale + 0.5));
float2 sp   = floor(UV * ViewSize / s);
int   ph    = clamp((int)(Phase + 0.5), 0, 3);
int   frame = (int)floor(TimeSec * FPS);

float m[25];
[unroll] for (int jj = -2; jj <= 2; jj++)
{
    [unroll] for (int ii = -2; ii <= 2; ii++)
    {
        m[(jj + 2) * 5 + (ii + 2)] = fx.M(sp + float2(ii, jj), s, ViewSize, ph,
                                          Crosstalk, CrosstalkEdge, NoiseShot, NoiseRead, frame);
    }
}
// Nachbarn benennen
float c  = m[12];
float n  = m[7],  so = m[17], w  = m[11], e  = m[13];
float nw = m[6],  ne = m[8],  sw = m[16], se = m[18];
float nn = m[2],  ss = m[22], ww = m[10], ee = m[14];
float cross4 = n + so + w + e;
float diag4  = nw + ne + sw + se;
float axial2 = nn + ss + ww + ee;

int2 ip  = int2(sp);
int  px  = (ip.x + (ph & 1)) & 1;
int  py  = (ip.y + (ph >> 1)) & 1;

float3 bil, mhc;
// MHC Grundterme (/8)
float gAtRB  = (4.0 * c + 2.0 * cross4 - axial2) / 8.0;
float rbAtRB = (6.0 * c + 2.0 * diag4 - 1.5 * axial2) / 8.0;
float hRow   = (5.0 * c + 4.0 * (w + e) - (ww + ee) - diag4 + 0.5 * (nn + ss)) / 8.0; // Farbe links/rechts
float vCol   = (5.0 * c + 4.0 * (n + so) - (nn + ss) - diag4 + 0.5 * (ww + ee)) / 8.0; // Farbe oben/unten

if (px == 0 && py == 0)        // R-Pixel
{
    bil = float3(c, cross4 * 0.25, diag4 * 0.25);
    mhc = float3(c, gAtRB, rbAtRB);
}
else if (px == 1 && py == 1)   // B-Pixel
{
    bil = float3(diag4 * 0.25, cross4 * 0.25, c);
    mhc = float3(rbAtRB, gAtRB, c);
}
else if (py == 0)              // G in R-Zeile (R links/rechts, B oben/unten)
{
    bil = float3((w + e) * 0.5, c, (n + so) * 0.5);
    mhc = float3(hRow, c, vCol);
}
else                           // G in B-Zeile (B links/rechts, R oben/unten)
{
    bil = float3((n + so) * 0.5, c, (w + e) * 0.5);
    mhc = float3(vCol, c, hRow);
}

float3 dem = max(lerp(bil, mhc, Demosaic), 0.0);
float3 src = fx.S(UV);
return (lerp(src, dem, Amount)) / PX;
