// =====================================================================
// CamFX :: 24 Rolling Shutter + Licht-Flicker-Banding
// ---------------------------------------------------------------------
// CMOS-Sensoren wie in Pi-Kameras lesen Zeile fuer Zeile aus. Bewegt
// sich die Kamera waehrend der Auslese -> Schraeglage (Skew), Stauchung
// (Stretch) oder bei Vibration "Jello"-Wabbeln. Unter Kunstlicht (LED/
// Leuchtstoff, 100/120 Hz) entstehen bei kurzer Belichtung horizontale
// Helligkeitsbaender, die durchs Bild wandern.
// Ohne Velocity-Buffer: parametrisch (Kamerabewegung), gut fuer Stills.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping
// ---------------------------------------------------------------------
// @Input UV            TexCoord
// @Input Scene         SceneTexture
// @Input ViewSize      ViewSize
// @Input TimeSec       Time
// @Param Skew          0.0   -200 200  horizontaler Versatz oben->unten (px), Kameraschwenk
// @Param Stretch       0.0   -0.3 0.3  vertikale Stauchung/Dehnung (Neigen)
// @Param Jello         0.0    0   20   Vibrationsamplitude (px)
// @Param JelloFreq     3.0    0   20   Wellen pro Bildhoehe
// @Param VibrationHz   7.0    0   60   wie schnell das Wabbeln wandert
// @Param Flicker       0.0    0   1    Tiefe der Lichtbaender
// @Param FlickerBands  2.5    0   20   Baender pro Bildhoehe
// @Param FlickerRoll   0.37   0   1    Wanderung pro Bild
// @Param FPS           30     1   240  Bildrate
// @Output Float3
// =====================================================================

struct CamFX
{
    float3 S(float2 uv)
    {
        float2 b = ClampSceneTextureUV(ViewportUVToSceneTextureUV(uv, 14), 14);
        return SceneTextureLookup(b, 14, true).rgb;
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

float t     = UV.y;                         // Auslesezeitpunkt der Zeile (0 oben .. 1 unten)
float frame = floor(TimeSec * FPS);
float dx    = Skew * (t - 0.5) + Jello * sin(6.2831853 * (JelloFreq * t + TimeSec * VibrationHz));
float2 suv  = float2(UV.x + dx / ViewSize.x, 0.5 + (UV.y - 0.5) * (1.0 + Stretch));
float3 c    = fx.S(suv);
float  fl   = 1.0 - Flicker * 0.5 * (1.0 + sin(6.2831853 * (FlickerBands * t + frame * FlickerRoll)));
return (c * fl) / PX;
