// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#include "CamFXSubsystem.h"
#include "CamFXStack.h"
#include "Engine/World.h"
#include "EngineUtils.h"

int32 UCamFXSubsystem::ApplySeed(int32 Seed, FName Channel)
{
	const TArray<ACamFXStack*> Stacks = GetStacks(Channel);
	for (ACamFXStack* Stack : Stacks)
	{
		Stack->ApplySeed(Seed);
	}
	return Stacks.Num();
}

int32 UCamFXSubsystem::ClearSeed(FName Channel)
{
	const TArray<ACamFXStack*> Stacks = GetStacks(Channel);
	for (ACamFXStack* Stack : Stacks)
	{
		Stack->ClearSeed();
	}
	return Stacks.Num();
}

TArray<ACamFXStack*> UCamFXSubsystem::GetStacks(FName Channel) const
{
	TArray<ACamFXStack*> Stacks;
	if (UWorld* World = GetWorld())
	{
		for (TActorIterator<ACamFXStack> It(World); It; ++It)
		{
			if (Channel.IsNone() || It->Channel == Channel)
			{
				Stacks.Add(*It);
			}
		}
	}
	return Stacks;
}

int32 UCamFXSubsystem::ApplySeedInWorld(UWorld* World, int32 Seed, FName Channel)
{
	UCamFXSubsystem* Subsystem = World ? World->GetSubsystem<UCamFXSubsystem>() : nullptr;
	return Subsystem ? Subsystem->ApplySeed(Seed, Channel) : 0;
}
