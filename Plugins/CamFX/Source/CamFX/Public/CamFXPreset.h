// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#pragma once

#include "CoreMinimal.h"
#include "Engine/DataAsset.h"
#include "CamFXTypes.h"
#include "CamFXPreset.generated.h"

UCLASS(BlueprintType)
class CAMFX_API UCamFXPreset : public UPrimaryDataAsset
{
	GENERATED_BODY()

public:
	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "CamFX", meta = (TitleProperty = "Key"))
	TArray<FCamFXSlot> Slots;

#if WITH_EDITOR
	virtual void PostEditChangeProperty(FPropertyChangedEvent& Event) override;
#endif
};
