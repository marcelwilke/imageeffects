// =====================================================================
// CamFX :: 11 Lens Distortion (Brown-Conrady, dezentriert)
// ---------------------------------------------------------------------
// Radiale (K1,K2) + tangentiale (P1,P2) Verzeichnung. Tangential-Anteil
// entsteht, wenn Linse und Sensor nicht exakt parallel sind (typisch bei
// billigen M12-/Handy-Objektiven). CenterX/Y versetzt die optische Achse.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: Before Tonemapping (zuerst in der Kette)
// ---------------------------------------------------------------------
// @Input UV        TexCoord
// @Input Scene     SceneTexture
// @Input ViewSize  ViewSize
// @Param K1        0.04   -0.5  0.5   radial: + = Tonne (barrel), - = Kissen
// @Param K2        0.0    -0.5  0.5   radial 4. Ordnung (Gegenvorzeichen zu K1 = Schnurrbart)
// @Param P1        0.0    -0.05 0.05  tangential (Verkippung vertikal)
// @Param P2        0.0    -0.05 0.05  tangential (Verkippung horizontal)
// @Param CenterX   0.0    -0.1  0.1   optische Achse X (UV-Einheiten)
// @Param CenterY   0.0    -0.1  0.1   optische Achse Y
// @Param Zoom      1.0     0.7  1.5   >1 schneidet schwarze Raender weg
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

float  aspect = ViewSize.x / ViewSize.y;
float2 ctr    = 0.5 + float2(CenterX, CenterY);
float  nrm    = 0.5 * length(float2(aspect, 1.0));          // Bildecke -> r = 1
float2 p      = (UV - ctr) * float2(aspect, 1.0) / nrm;
float  r2     = dot(p, p);
float  radial = 1.0 + K1 * r2 + K2 * r2 * r2;
float2 tang   = float2(2.0 * P1 * p.x * p.y + P2 * (r2 + 2.0 * p.x * p.x),
                       P1 * (r2 + 2.0 * p.y * p.y) + 2.0 * P2 * p.x * p.y);
float2 q      = (p * radial + tang) / max(Zoom, 1e-3);
float2 suv    = ctr + q * nrm / float2(aspect, 1.0);

// weicher Rand statt harter Kante ausserhalb des Bildes
float edge = min(min(suv.x, 1.0 - suv.x), min(suv.y, 1.0 - suv.y));
float mask = saturate(edge * ViewSize.y + 0.5);
return (fx.S(suv) * mask) / PX;
