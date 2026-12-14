// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#pragma once

#include "CoreMinimal.h"
#include "CamFXTypes.generated.h"

class UMaterialInterface;

UENUM(BlueprintType)
enum class ECamFXParamMode : uint8
{
	Fixed,
	Range
};

UENUM(BlueprintType)
enum class ECamFXUnseeded : uint8
{
	Defaults,
	Disabled
};

USTRUCT(BlueprintType)
struct CAMFX_API FCamFXScalarParam
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	FName Name;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	ECamFXParamMode Mode = ECamFXParamMode::Fixed;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	float Value = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX", meta = (EditCondition = "Mode == ECamFXParamMode::Range", EditConditionHides))
	float Min = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX", meta = (EditCondition = "Mode == ECamFXParamMode::Range", EditConditionHides))
	float Max = 1.0f;
};

USTRUCT(BlueprintType)
struct CAMFX_API FCamFXVectorParam
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	FName Name;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	ECamFXParamMode Mode = ECamFXParamMode::Fixed;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	FLinearColor Value = FLinearColor::White;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX", meta = (EditCondition = "Mode == ECamFXParamMode::Range", EditConditionHides))
	FLinearColor Min = FLinearColor::White;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX", meta = (EditCondition = "Mode == ECamFXParamMode::Range", EditConditionHides))
	FLinearColor Max = FLinearColor::White;
};

USTRUCT(BlueprintType)
struct CAMFX_API FCamFXSlot
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	FName Key;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	TObjectPtr<UMaterialInterface> Material = nullptr;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX")
	bool bEnabled = true;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX", meta = (ClampMin = "0", ClampMax = "1", UIMin = "0", UIMax = "1"))
	float Probability = 1.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX", meta = (TitleProperty = "Name"))
	TArray<FCamFXScalarParam> Scalars;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "CamFX", meta = (TitleProperty = "Name"))
	TArray<FCamFXVectorParam> Vectors;

	FName GetKey() const;
};

USTRUCT(BlueprintType)
struct CAMFX_API FCamFXResolvedSlot
{
	GENERATED_BODY()

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "CamFX")
	FName Key;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "CamFX")
	TObjectPtr<UMaterialInterface> Material = nullptr;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "CamFX")
	bool bActive = false;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "CamFX")
	TMap<FName, float> Scalars;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "CamFX")
	TMap<FName, FLinearColor> Vectors;
};

namespace CamFX
{
	CAMFX_API uint32 Hash(int32 Seed, FName Key, const FString& Name);
	CAMFX_API float Unit(uint32 Hash);
	CAMFX_API FCamFXResolvedSlot Resolve(const FCamFXSlot& Slot, int32 Seed, bool bSeeded);
	CAMFX_API FString ToJson(int32 Seed, bool bSeeded, const TArray<FCamFXResolvedSlot>& Slots);

#if WITH_EDITOR
	CAMFX_API void SyncParameters(FCamFXSlot& Slot);
#endif
}
