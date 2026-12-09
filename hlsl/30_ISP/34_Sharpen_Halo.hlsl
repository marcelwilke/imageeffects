// =====================================================================
// CamFX :: 34 ISP-Nachschaerfung (Unsharp Mask mit Halos)
// ---------------------------------------------------------------------
// Fast jede kleine Kamera schaerft nach. Ergebnis: helle/dunkle Saeume
// (Halos) an Kanten, verstaerktes Rauschen und - wenn in RGB statt nur
// Luma geschaerft wird - verstaerkte Farbsaeume aus CA und Demosaic.
// UE 5.7 | Post Process | Custom Node | Output: CMOT Float3
// Empfohlene Blendable Location: After Tonemapping (nach Denoise)
// ---------------------------------------------------------------------
// @Input UV          TexCoord
// @Input Scene       SceneTexture
// @Input ViewSize    ViewSize
// @Param Amount      1.0   0   5    Schaerfestaerke
// @Param Radius      1.0   0.5 4    Radius (px)
// @Param Threshold   0.01  0   0.2  Coring: Rauschen unter Schwelle nicht schaerfen
// @Param LumaOnly    0.5   0   1    0 RGB (verstaerkt Farbsaeume) .. 1 nur Luma
// @Param HaloClamp   0.0   0   1    0 volle Halos .. 1 auf lokale Min/Max begrenzt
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

float2 o  = Radius / ViewSize;
float3 c0 = fx.S(UV);
float3 mn = c0, mx = c0;
float3 bl = c0 * 4.0;
[unroll] for (int jj = -1; jj <= 1; jj++)
{
    [unroll] for (int ii = -1; ii <= 1; ii++)
    {
        if (ii == 0 && jj == 0) continue;
        float3 s = fx.S(UV + float2(ii, jj) * o);
        float  w = (ii == 0 || jj == 0) ? 2.0 : 1.0;
        bl += s * w;
        mn = min(mn, s);
        mx = max(mx, s);
    }
}
bl /= 16.0;

float3 det = c0 - bl;
float  dl  = dot(det, float3(0.2126, 0.7152, 0.0722));
det = lerp(det, dl.xxx, LumaOnly);
float  th  = max(Threshold, 1e-5);
det *= smoothstep(th, 2.0 * th, abs(dl));

float3 r = c0 + Amount * det;
return (lerp(r, clamp(r, mn, mx), HaloClamp)) / PX;
