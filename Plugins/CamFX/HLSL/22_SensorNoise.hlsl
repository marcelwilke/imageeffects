// =====================================================================
// CamFX :: 22 Sensor-Rauschen (physikalisch angelehnt)
// ---------------------------------------------------------------------
// Komponenten:
//  * Shot  : Photonen-Schrotrauschen, sigma ~ sqrt(Signal)
//  * Read  : Auslese-/Elektronikrauschen, signalunabhaengig
//  * PRNU  : feste Empfindlichkeitsunterschiede pro Pixel (~ Signal)
//  * DSNU  : fester Dunkel-Offset pro Pixel
//  * Row/Col FPN : feste Zeilen-/Spaltenstreifen (CMOS-Auslese)
//  * RowTemporal : pro Bild wechselnde Zeilenstreifen (Banding)
//  * HotPixels   : einzelne heisse Pixel (je ein Farbkanal)
//  * Chroma/Grain: Farbrauschen, grobkoernig wie nach ISP-Verarbeitung
// Gain = analoge Verstaerkung (hohe ISO / kurze Belichtung bei hoher FPS).
// Punkt-Effekt, verkettbar. Fuer maximalen Realismus Rauschen eher im
// Bayer-Node (21) vor dem Demosaic, dieses Modul fuer FPN/Hotpixel/Chroma.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping (lineares Licht)
// ---------------------------------------------------------------------
// @Input In           Chain
// @Input UV           TexCoord
// @Input ViewSize     ViewSize
// @Input TimeSec      Time
// @Param Gain         1.0    0   16    analoge Verstaerkung (ISO-Faktor)
// @Param Shot         0.02   0   0.2   Schrotrauschen
// @Param Read         0.004  0   0.05  Ausleserauschen
// @Param PRNU         0.01   0   0.1   feste Empfindlichkeitsstreuung
// @Param DSNU         0.002  0   0.02  fester Dunkeloffset
// @Param RowFPN       0.002  0   0.02  feste Zeilenstreifen
// @Param ColFPN       0.002  0   0.02  feste Spaltenstreifen
// @Param RowTemporal  0.002  0   0.02  wechselnde Zeilenstreifen
// @Param HotPixels    0.0002 0   0.01  Dichte heisser Pixel
// @Param HotStrength  2.0    0   20    Helligkeit heisser Pixel (linear)
// @Param ChromaNoise  0.6    0   1     0 nur Luma .. 1 voll farbig
// @Param ChromaGrain  2.0    1   8     Korngroesse Farbrauschen (px)
// @Param FPS          30     1   240   Bildrate
// @Param Animate      1      0   1     0 = eingefrorenes Rauschen
// @Output Float3
// =====================================================================

struct CamFX
{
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
    float3 N3(int2 p, int z) { return float3(N(int3(p, z)), N(int3(p, z + 1)), N(int3(p, z + 2))); }
    float3 SmoothN3(float2 x, int z) // grobkoerniges, weich interpoliertes Gauss-Rauschen
    {
        float2 i = floor(x);
        float2 f = frac(x);
        float2 u = f * f * (3.0 - 2.0 * f);
        int2   b = int2(i);
        float3 a  = N3(b, z),               bb = N3(b + int2(1, 0), z);
        float3 cc = N3(b + int2(0, 1), z),  dd = N3(b + int2(1, 1), z);
        return lerp(lerp(a, bb, u.x), lerp(cc, dd, u.x), u.y) * 1.6;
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

int2  ip    = int2(floor(UV * ViewSize));
int   frame = (Animate > 0.5) ? (int)floor(TimeSec * FPS) : 0;
int   tz    = 1000 + frame * 64;            // Saat fuer zeitliches Rauschen
float3 c    = max((In.rgb * PX), 0.0);

// feste Muster (bildunabhaengig)
float3 prnu = fx.N3(ip, 1);
float3 dsnu = fx.N3(ip, 4);
float  rowF = fx.N(int3(0, ip.y, 7));
float  colF = fx.N(int3(ip.x, 0, 8));
float  rowT = fx.N(int3(0, ip.y, tz + 9));

// zeitliches Rauschen: Luma-Anteil + Farbanteil
float  nl  = fx.N(int3(ip, tz + 10));
float3 pc  = fx.N3(ip, tz + 11);
float3 bc  = fx.SmoothN3(float2(ip) / max(ChromaGrain, 1.0), tz + 20);
float3 chn = lerp(pc, bc, saturate(ChromaGrain - 1.0));
float3 n3  = lerp(nl.xxx, chn, ChromaNoise);

float3 sigma = sqrt(Shot * Shot * c * Gain + (Read * Gain) * (Read * Gain));
float3 o = c * (1.0 + PRNU * prnu)
         + DSNU * dsnu * Gain
         + (rowF * RowFPN + colF * ColFPN + rowT * RowTemporal) * Gain
         + sigma * n3;

// heisse Pixel (je ein Kanal, da Bayer)
float hr = fx.R(int3(ip, 12));
if (hr < HotPixels)
{
    float pick = fx.R(int3(ip, 13));
    float3 hc = pick < 0.25 ? float3(1, 0, 0) : (pick < 0.75 ? float3(0, 1, 0) : float3(0, 0, 1));
    o += hc * HotStrength * (0.5 + fx.R(int3(ip, 14)));
}
return (max(o, 0.0)) / PX;   // Schwarzwert-Clipping
