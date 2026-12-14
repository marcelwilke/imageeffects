// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "CamFXSubsystem.generated.h"

class ACamFXStack;

UCLASS()
class CAMFX_API UCamFXSubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	UFUNCTION(BlueprintCallable, Category = "CamFX")
	int32 ApplySeed(int32 Seed, FName Channel = NAME_None);

	UFUNCTION(BlueprintCallable, Category = "CamFX")
	int32 ClearSeed(FName Channel = NAME_None);

	UFUNCTION(BlueprintPure, Category = "CamFX")
	TArray<ACamFXStack*> GetStacks(FName Channel = NAME_None) const;

	static int32 ApplySeedInWorld(UWorld* World, int32 Seed, FName Channel = NAME_None);
};
