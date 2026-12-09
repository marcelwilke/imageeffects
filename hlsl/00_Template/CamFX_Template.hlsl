// =====================================================================
// CamFX :: Template (Passthrough)
// ---------------------------------------------------------------------
// Grundgeruest fuer eigene Effekte. Gibt das Bild unveraendert zurueck.
// UE 5.7 | Material Domain: Post Process | Custom Node | Output: CMOT Float3
// Blendable Location: beliebig
// ---------------------------------------------------------------------
// Inputs (Reihenfolge = Reihenfolge im Custom Node):
// @Input UV        TexCoord      TextureCoordinate (Index 0) = Viewport-UV
// @Input Scene     SceneTexture  SceneTexture:PostProcessInput0 -> Color (Anker, muss verbunden sein!)
// @Input ViewSize  ViewSize      ViewSize-Node (Pixel)
// @Param Amount    1.0  0  1     Gesamtstaerke
// @Output Float3
// =====================================================================

struct CamFX
{
    // Bilinear gefiltertes Sample von PostProcessInput0 an einer Viewport-UV.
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

float3 src = fx.S(UV);
return (lerp(src, src, Amount)) / PX;
