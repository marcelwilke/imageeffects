// =====================================================================
// CamFX :: UBER - komplette Kamera in EINEM Custom Node
// ---------------------------------------------------------------------
// Physikalisch sortierte Pipeline, jede Stufe mit eigenem Regler:
//   1 Rolling Shutter (Zeilen-Zeitversatz, Jello, Licht-Flicker)
//   2 Objektiv: Verzeichnung, spektrale laterale CA (+Sekundaerspektrum,
//     Prisma/Dezentrierung, Wobble), axiale CA (Rot/Blau unscharf),
//     Feldunschaerfe + Astigmatismus, Vignette, Color Shading, Streulicht
//   3 Sensor: Bayer-Mosaik (je Pixel nur EIN Kanal wird optisch berechnet),
//     Schrot-/Ausleserauschen, PRNU, Zeilenrauschen, Hotpixel, Full-Well-
//     Clip im RAW-Raum (vor WB -> rosa Lichter)
//   4 ISP: bilineares Demosaic (Zipper/Falschfarben), Highlight-Recovery,
//     Crosstalk, WB-Fehler, Saettigung, Kamera-Tonkurve + sRGB
// Danach als eigene After-Tonemapping-Materialien: 33 Denoise ->
// 34 Sharpen -> 41 JPEG (die brauchen bereits fertige Nachbarpixel).
//
// Blendable Location:
//   ApplyToneCurve = 1 -> "Replacing the Tonemapper" (Ausgabe = sRGB)
//   ApplyToneCurve = 0 -> "Before Tonemapping" (Ausgabe linear, UE-Tonemapper)
// Kosten: ~90 Texturzugriffe/Pixel.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// ---------------------------------------------------------------------
// @Input UV             TexCoord
// @Input Scene          SceneTexture
// @Input ViewSize       ViewSize
// @Input TimeSec        Time
// @Param Master         1.0    0    1    Gesamtmischung (linear)
// @Param Exposure       0.0   -6    6    Belichtung (EV)
// @Param RS_Skew        0.0  -200  200   Rolling-Shutter-Schraeglage (px)
// @Param RS_Jello       0.0    0    20   Vibration (px)
// @Param RS_JelloFreq   3.0    0    20   Wellen pro Bildhoehe
// @Param Flicker        0.0    0    1    Licht-Flicker-Baender
// @Param FlickerBands   2.5    0    20   Baender pro Bildhoehe
// @Param Distortion     0.03  -0.5  0.5  Verzeichnung K1 (+ Tonne)
// @Param CA_Pixels      1.5    0    12   laterale CA in der Ecke (px)
// @Param CA_Secondary   0.6   -2    2    Sekundaerspektrum (lila/gruen)
// @Param CA_Prism       0.4    0    4    Dezentrierung: konstanter Versatz (px)
// @Param CA_PrismAngle  30    -180  180  Richtung der Dezentrierung (Grad)
// @Param CA_Wobble      0.6    0    4    chaotische lokale CA (px)
// @Param CA_WobbleScale 4.0    0.5  20   Frequenz des Wobble
// @Param LoCA_R         0.6    0    6    axiale CA: Unschaerfe Rot (px)
// @Param LoCA_B         1.4    0    6    axiale CA: Unschaerfe Blau (px)
// @Param Soft_Center    0.35   0    6    Grundunschaerfe Mitte (px)
// @Param Soft_Edge      1.6    0    12   Zusatzunschaerfe Ecke (px)
// @Param Astigmatism    0.3   -1    1    elliptische Randunschaerfe
// @Param Vignette       0.35   0    1    Randabfall
// @Param ColorShading   0.25   0    1    Farbstich am Rand
// @Color ShadeTint      1.08 0.90 1.05  Eckfarbe (CRA-Mismatch: rosa)
// @Param Glare          0.02   0    0.5  Streulicht (hebt Schatten)
// @Param Demosaic       1.0    0    1    0 aus .. 1 Bayer+bilineares Demosaic
// @Param Crosstalk      0.06   0    0.5  Kanal-Crosstalk (nimmt zum Rand zu)
// @Param Gain           1.0    0    16   analoge Verstaerkung (ISO)
// @Param Noise_Shot     0.015  0    0.2  Schrotrauschen
// @Param Noise_Read     0.004  0    0.05 Ausleserauschen
// @Param Noise_PRNU     0.008  0    0.1  feste Pixel-Empfindlichkeit
// @Param Noise_Row      0.002  0    0.02 Zeilenrauschen (wechselnd)
// @Param HotPixels      0.0001 0    0.01 Dichte heisser Pixel
// @Param FPS            30     1    240  Bildrate (Rauschen, Flicker)
// @Param FullWell       1.0    0.05 50   Saettigung im RAW (linear)
// @Param HighlightRecovery 0.6 0    1    Entsaettigen nahe Clip
// @Param WB_Temp        0.0   -1    1    Weissabgleich-Fehler warm/kalt
// @Param WB_Tint        0.0   -1    1    Weissabgleich-Fehler magenta/gruen
// @Param Saturation     0.8    0    2    Saettigung
// @Param ApplyToneCurve 1      0    1    1 Kamera-Kurve + sRGB, 0 linear raus
// @Param Contrast       1.15   0.5  2    Kontrast
// @Param Shoulder       0.5    0    1    Highlight-Haerte
// @Param BlackLift      0.02   0    0.2  angehobenes Schwarz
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
    float2 Vogel(int i, int n)
    {
        float r = sqrt((i + 0.5) / n);
        float a = i * 2.39996323;
        return r * float2(cos(a), sin(a));
    }
    int BayerCh(int2 ip) // RGGB: 0 R, 1 G, 2 B
    {
        int x = ip.x & 1;
        int y = ip.y & 1;
        return (x == 0 && y == 0) ? 0 : ((x == 1 && y == 1) ? 2 : 1);
    }

    // ---------- Optik: Wert EINES Farbkanals an Pixel q ----------
    // L0 = (Distortion, CA_Pixels, CA_Secondary, CA_Wobble)
    // L1 = (CA_WobbleScale, PrismX px, PrismY px, Astigmatism)
    // L2 = (LoCA_R, LoCA_B, Soft_Center, Soft_Edge)
    // L3 = (RS_Skew, RS_Jello, RS_JelloFreq, Zeit)
    // L4 = (Vignette, ColorShading, Flicker, FlickerBands)
    // L5 = (FlickerPhase, 0, 0, 0)
    float Opt(int ch, float2 q, float2 vs, float4 L0, float4 L1, float4 L2,
              float4 L3, float4 L4, float4 L5, float3 tint)
    {
        float  aspect = vs.x / vs.y;
        float  rc     = 0.5 * length(float2(aspect, 1.0));
        float2 uv     = (q + 0.5) / vs;

        // 1 Rolling Shutter
        float t = uv.y;
        uv.x += (L3.x * (t - 0.5) + L3.y * sin(6.2831853 * (L3.z * t + L3.w * 7.0))) / vs.x;

        // 2a Verzeichnung (normiert: Ecke = 1)
        float2 d  = (uv - 0.5) * float2(aspect, 1.0) / rc;
        float  r2 = dot(d, d);
        d *= 1.0 + L0.x * r2;
        float  r  = sqrt(r2);

        float2 wob = float2(VNoise(uv * float2(aspect, 1.0) * L1.x + 13.1),
                            VNoise(uv * float2(aspect, 1.0) * L1.x + 71.7));
        float2 er  = r > 1e-4 ? d / r : float2(1.0, 0.0);
        float2 et  = float2(-er.y, er.x);

        // Spektralband des Kanals (0 = 400 nm .. 1 = 700 nm)
        float2 band = (ch == 0) ? float2(0.62, 0.95) : ((ch == 1) ? float2(0.38, 0.66) : float2(0.04, 0.40));
        // axiale CA + Feldunschaerfe
        float  loca = (ch == 0) ? L2.x : ((ch == 2) ? L2.y : 0.0);
        float  soft = L2.z + L2.w * r2;
        float  rad  = sqrt(soft * soft + loca * loca);
        float  pxN  = 1.0 / (rc * vs.y);     // 1 px in normierten Einheiten
        float  ang  = R(int3(int2(q), 99)) * 6.2831853;
        float2 cs   = float2(cos(ang), sin(ang));

        float acc = 0.0;
        const int K = 6;
        [unroll] for (int k = 0; k < K; k++)
        {
            float tk = lerp(band.x, band.y, (k + 0.5) / K);
            float s  = tk * 2.0 - 1.0;
            float f  = s + L0.z * (s * s - 1.0 / 3.0);
            float2 dd = d * (1.0 + 0.5 * L0.y * f * pxN)
                      + 0.5 * f * pxN * (float2(L1.y, L1.z) + wob * L0.w * (0.3 + r));
            float2 v  = Vogel(k, K);
            v = float2(v.x * cs.x - v.y * cs.y, v.x * cs.y + v.y * cs.x);
            float2 offPx = (er * v.x * (1.0 + L1.w) + et * v.y * (1.0 - L1.w)) * rad;
            float2 suv = 0.5 + dd * rc / float2(aspect, 1.0) + offPx / vs;
            float3 smp = S(suv);
            acc += smp[ch];
        }
        float val = acc / K;

        // Vignette + Color Shading
        val *= lerp(1.0, pow(1.0 / (1.0 + r2), 2.0), L4.x);
        val *= lerp(1.0, tint[ch], L4.y * saturate(r2));
        // Flicker (zeilenabhaengig)
        val *= 1.0 - L4.z * 0.5 * (1.0 + sin(6.2831853 * (L4.w * t + L5.x)));
        return max(val, 0.0);
    }

    // ---------- Sensor: Rauschen + Full-Well im RAW ----------
    // N0 = (Shot, Read, PRNU, Row), N1 = (Gain, FullWell, HotPixels, 0)
    float Sensor(float v, int ch, int2 ip, int frame, float4 N0, float4 N1, float wbg)
    {
        float raw = v / wbg;                      // RAW-Raum (vor WB)
        int   tz  = 1000 + frame * 64;
        float sig = sqrt(N0.x * N0.x * raw * N1.x + (N0.y * N1.x) * (N0.y * N1.x));
        raw *= 1.0 + N0.z * N(int3(ip, 1 + ch));
        raw += sig * N(int3(ip, tz + ch));
        raw += N0.w * N1.x * N(int3(0, ip.y, tz + 9));
        if (R(int3(ip, 12)) < N1.z) raw += 2.0 * N1.y;
        raw = clamp(raw, 0.0, N1.y);
        return raw * wbg;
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

float2 vs    = ViewSize;
float  ev    = exp2(Exposure);
float2 pix   = floor(UV * vs);
int    frame = (int)floor(TimeSec * FPS);
float3 wbg   = float3(1.8, 1.0, 1.5);              // typische Daylight-WB-Gains

float  pa = radians(CA_PrismAngle);
float4 L0 = float4(Distortion, CA_Pixels, CA_Secondary, CA_Wobble);
float4 L1 = float4(CA_WobbleScale, CA_Prism * cos(pa), CA_Prism * sin(pa), Astigmatism);
float4 L2 = float4(LoCA_R, LoCA_B, Soft_Center, Soft_Edge);
float4 L3 = float4(RS_Skew, RS_Jello, RS_JelloFreq, TimeSec);
float4 L4 = float4(Vignette, ColorShading, Flicker, FlickerBands);
float4 L5 = float4(frame * 0.37, 0.0, 0.0, 0.0);
float4 N0 = float4(Noise_Shot, Noise_Read, Noise_PRNU, Noise_Row);
float4 N1 = float4(Gain, FullWell, HotPixels, 0.0);

// Streulicht: einmal pro Pixel (grossraeumig, fuer Nachbarn identisch)
float3 glare = 0.0;
[loop] for (int ig = 0; ig < 12; ig++)
    glare += fx.S(UV + fx.Vogel(ig, 12) * 0.3 * float2(vs.y / vs.x, 1.0));
glare *= Glare / 12.0;

// --- A: ohne Mosaik (alle 3 Kanaele am Pixel) ---
float3 rgbDirect = 0.0;
[unroll] for (int cc = 0; cc < 3; cc++)
{
    float o = (fx.Opt(cc, pix, vs, L0, L1, L2, L3, L4, L5, ShadeTint.rgb) + glare[cc]) * ev;
    rgbDirect[cc] = fx.Sensor(o, cc, int2(pix), frame, N0, N1, wbg[cc]);
}

// --- B: Bayer-Mosaik 3x3 + bilineares Demosaic ---
float3 rgbDem = rgbDirect;
if (Demosaic > 0.001)
{
    float m9[9];
    [unroll] for (int jj = -1; jj <= 1; jj++)
    {
        [unroll] for (int ii = -1; ii <= 1; ii++)
        {
            float2 q  = pix + float2(ii, jj);
            int2   iq = int2(q);
            int    ch = fx.BayerCh(iq);
            float  o  = (fx.Opt(ch, q, vs, L0, L1, L2, L3, L4, L5, ShadeTint.rgb) + glare[ch]) * ev;
            m9[(jj + 1) * 3 + (ii + 1)] = fx.Sensor(o, ch, iq, frame, N0, N1, wbg[ch]);
        }
    }
    float c  = m9[4];
    float cr = (m9[1] + m9[3] + m9[5] + m9[7]) * 0.25;
    float dg = (m9[0] + m9[2] + m9[6] + m9[8]) * 0.25;
    float hz = (m9[3] + m9[5]) * 0.5;
    float vt = (m9[1] + m9[7]) * 0.5;
    int2  ip = int2(pix);
    int   px = ip.x & 1;
    int   py = ip.y & 1;
    float3 dm;
    if (px == 0 && py == 0)      dm = float3(c, cr, dg);   // R
    else if (px == 1 && py == 1) dm = float3(dg, cr, c);   // B
    else if (py == 0)            dm = float3(hz, c, vt);   // G in R-Zeile
    else                         dm = float3(vt, c, hz);   // G in B-Zeile
    rgbDem = lerp(rgbDirect, dm, Demosaic);
}

// --- ISP ---
float3 lw = float3(0.2126, 0.7152, 0.0722);
float3 o3 = rgbDem;
float  mx = max(max(o3.r / wbg.r, o3.g / wbg.g), o3.b / wbg.b);
float  nearClip = saturate((mx - 0.85 * FullWell) / (0.15 * FullWell));
o3 = lerp(o3, dot(o3, lw).xxx, nearClip * HighlightRecovery);

float aspectI = vs.x / vs.y;
float2 dI = (UV - 0.5) * float2(aspectI, 1.0) / (0.5 * length(float2(aspectI, 1.0)));
o3 = lerp(o3, dot(o3, lw).xxx, saturate(Crosstalk * (1.0 + 2.0 * dot(dI, dI))));

float3 wb = float3(1.0 + 0.3 * WB_Temp, 1.0 - 0.2 * WB_Tint, 1.0 - 0.3 * WB_Temp);
o3 *= wb / dot(wb, lw);
o3 = max(lerp(dot(o3, lw).xxx, o3, Saturation), 0.0);

// Master-Mix im linearen Raum
o3 = lerp(fx.S(UV) * ev, o3, Master);

if (ApplyToneCurve > 0.5)
{
    float  W  = lerp(16.0, 1.2, Shoulder);
    float3 y  = saturate(o3 * (1.0 + o3 / (W * W)) / (1.0 + o3));
    y = saturate(0.18 * exp2(log2(max(y, 1e-6) / 0.18) * Contrast));
    float3 enc = lerp(y * 12.92, 1.055 * pow(y, 1.0 / 2.4) - 0.055, step(0.0031308, y));
    o3 = BlackLift + enc * (1.0 - BlackLift);
}
return (o3) / PX;
