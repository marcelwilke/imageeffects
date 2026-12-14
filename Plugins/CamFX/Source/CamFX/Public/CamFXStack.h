// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "CamFXTypes.h"
#include "CamFXStack.generated.h"

class UCamFXPreset;
class UMaterialInstanceDynamic;
class UPostProcessComponent;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FCamFXAppliedSignature, int32, Seed);

UCLASS(ClassGroup = Rendering, hidecategories = (Collision, Physics, Input, LOD, Cooking, HLOD, Replication, Networking, Actor))
class CAMFX_API ACamFXStack : public AActor
{
	GENERATED_BODY()

public:
	ACamFXStack();

	UFUNCTION(BlueprintCallable, Category = "CamFX")
	void ApplySeed(int32 Seed);

	UFUNCTION(BlueprintCallable, Category = "CamFX")
	void ClearSeed();

	UFUNCTION(BlueprintCallable, Category = "CamFX")
	void SetPreset(UCamFXPreset* InPreset);

	UFUNCTION(BlueprintPure, Category = "CamFX")
	bool HasSeed() const { return bHasSeed; }

	UFUNCTION(BlueprintPure, Category = "CamFX")
	int32 GetSeed() const { return CurrentSeed; }

	UFUNCTION(BlueprintPure, Category = "CamFX")
	TArray<FCamFXResolvedSlot> GetResolvedSlots() const { return Resolved; }

	UFUNCTION(BlueprintPure, Category = "CamFX")
	FString GetResolvedJson() const;

	UPROPERTY(BlueprintAssignable, Category = "CamFX")
	FCamFXAppliedSignature OnApplied;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	bool bStackEnabled = true;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	FName Channel;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	ECamFXUnseeded Unseeded = ECamFXUnseeded::Defaults;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	float Priority = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	TObjectPtr<UCamFXPreset> Preset;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX", meta = (TitleProperty = "Key"))
	TArray<FCamFXSlot> Slots;

#if WITH_EDITORONLY_DATA
	UPROPERTY(EditAnywhere, Category = "CamFX|Debug")
	bool bPreviewDebugSeed = false;

	UPROPERTY(EditAnywhere, Category = "CamFX|Debug")
	int32 DebugSeed = 0;
#endif

#if WITH_EDITOR
	UFUNCTION(CallInEditor, Category = "CamFX|Debug")
	void PreviewSeed();

	UFUNCTION(CallInEditor, Category = "CamFX|Debug")
	void PreviewNextSeed();

	UFUNCTION(CallInEditor, Category = "CamFX|Debug")
	void PreviewDefaults();

	UFUNCTION(CallInEditor, Category = "CamFX")
	void LoadPreset();

	UFUNCTION(CallInEditor, Category = "CamFX")
	void SaveToPreset();

	UFUNCTION(CallInEditor, Category = "CamFX")
	void SyncParameters();

	virtual void PostEditChangeProperty(FPropertyChangedEvent& Event) override;
#endif

protected:
	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;

private:
	void Refresh();

	UPROPERTY(VisibleAnywhere, Category = "CamFX")
	TObjectPtr<UPostProcessComponent> PostProcess;

	UPROPERTY(VisibleInstanceOnly, Transient, Category = "CamFX|Resolved")
	bool bHasSeed = false;

	UPROPERTY(VisibleInstanceOnly, Transient, Category = "CamFX|Resolved")
	int32 CurrentSeed = 0;

	UPROPERTY(VisibleInstanceOnly, Transient, Category = "CamFX|Resolved", meta = (TitleProperty = "Key"))
	TArray<FCamFXResolvedSlot> Resolved;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UMaterialInstanceDynamic>> Instances;
};
