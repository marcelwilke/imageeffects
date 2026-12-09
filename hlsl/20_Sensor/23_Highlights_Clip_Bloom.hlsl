// =====================================================================
// CamFX :: 23 Highlight-Clipping, Full-Well, Blooming
// ---------------------------------------------------------------------
// Der Sensor saettigt im RAW-Raum, also VOR dem Weissabgleich. Weil Rot
// und Blau danach mit ~1.5-2x verstaerkt werden, kippen geclippte
// Lichter in Magenta/Rosa oder Cyan/Gelb (typischer Billigkamera-Look).
// HighlightRecovery = was ein ISP dagegen tut (Entsaettigen nahe Clip).
// Bloom: Ueberlauf-Ladung leckt in Nachbarpixel. Smear: vertikaler
// Streifen (eher CCD, aber als Stilmittel nutzbar).
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping
// ---------------------------------------------------------------------
// @Input UV                TexCoord
// @Input Scene             SceneTexture
// @Input ViewSize          ViewSize
// @Param Exposure          0.0   -6   6    Belichtungskorrektur (EV) vor dem Clip
// @Param FullWell          1.0    0.05 50  Saettigungsgrenze (linear, RAW)
// @Param WB_R              1.8    1    3    WB-Gain Rot (Daylight ~1.6-2.0)
// @Param WB_B              1.5    1    3    WB-Gain Blau
// @Param HighlightRecovery 0.5    0    1    Entsaettigen nahe Clip (ISP)
// @Param Bloom             0.3    0    2    Ueberlauf in Nachbarpixel
// @Param BloomRadius       2.0    0.5  20   Reichweite (px)
// @Param Smear             0.0    0    1    vertikaler Ueberlaufstreifen
// @Param DebugClip         0      0    1    1 = geclippte Bereiche rot zeigen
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

float  ev    = exp2(Exposure);
float3 gains = float3(WB_R, 1.0, WB_B);
float3 raw   = max(fx.S(UV), 0.0) * ev / gains;

// Ueberlauf der Nachbarn einsammeln
const int N = 16;
float3 ov = 0.0;
[loop] for (int iT = 0; iT < N; iT++)
{
    float2 o = fx.Vogel(iT, N) * BloomRadius / ViewSize;
    ov += max(max(fx.S(UV + o), 0.0) * ev / gains - FullWell, 0.0);
}
ov /= N;

// vertikaler Smear: Ueberlauf entlang der Spalte
float3 sm = 0.0;
[loop] for (int iY = 0; iY < 16; iY++)
{
    float y = (iY + 0.5) / 16.0;
    sm += max(max(fx.S(float2(UV.x, y)), 0.0) * ev / gains - FullWell, 0.0);
}
sm /= 16.0;

float3 rawB = min(raw + ov * Bloom + sm * Smear, FullWell);
float3 o    = rawB * gains;

float  mx   = max(max(raw.r, raw.g), raw.b);
float  near = saturate((mx - 0.85 * FullWell) / (0.15 * FullWell));
float  l    = dot(o, float3(0.2126, 0.7152, 0.0722));
o = lerp(o, l.xxx, near * HighlightRecovery);

if (DebugClip > 0.5 && mx >= FullWell) o = float3(1.0, 0.0, 0.0) * FullWell;
return (o) / PX;
