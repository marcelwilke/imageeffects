// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#include "CamFXStack.h"
#include "CamFXPreset.h"
#include "Components/PostProcessComponent.h"
#include "Components/SceneComponent.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "UObject/Package.h"

ACamFXStack::ACamFXStack()
{
	PrimaryActorTick.bCanEverTick = false;

	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));

	PostProcess = CreateDefaultSubobject<UPostProcessComponent>(TEXT("PostProcess"));
	PostProcess->SetupAttachment(RootComponent);
	PostProcess->bUnbound = true;
}

void ACamFXStack::ApplySeed(int32 Seed)
{
	CurrentSeed = Seed;
	bHasSeed = true;
	Refresh();
	OnApplied.Broadcast(Seed);
}

void ACamFXStack::ClearSeed()
{
	bHasSeed = false;
	Refresh();
}

void ACamFXStack::SetPreset(UCamFXPreset* InPreset)
{
	Preset = InPreset;
	if (Preset)
	{
		Slots = Preset->Slots;
	}
	Refresh();
}

FString ACamFXStack::GetResolvedJson() const
{
	return CamFX::ToJson(CurrentSeed, bHasSeed, Resolved);
}

void ACamFXStack::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	Refresh();
}

void ACamFXStack::BeginPlay()
{
	Super::BeginPlay();
	Refresh();
}

void ACamFXStack::Refresh()
{
	int32 Seed = CurrentSeed;
	bool bSeeded = bHasSeed;

#if WITH_EDITORONLY_DATA
	const UWorld* World = GetWorld();
	if (bPreviewDebugSeed && World && !World->IsGameWorld())
	{
		Seed = DebugSeed;
		bSeeded = true;
	}
#endif

	Resolved.Reset(Slots.Num());
	Instances.SetNum(Slots.Num());

	TArray<FWeightedBlendable> Blendables;
	const bool bShow = bStackEnabled && (bSeeded || Unseeded == ECamFXUnseeded::Defaults);

	for (int32 Index = 0; Index < Slots.Num(); ++Index)
	{
		const FCamFXSlot& Slot = Slots[Index];
		FCamFXResolvedSlot Result = CamFX::Resolve(Slot, Seed, bSeeded);

		if (bShow && Result.bActive)
		{
			TObjectPtr<UMaterialInstanceDynamic>& Instance = Instances[Index];
			if (!Instance || Instance->Parent != Slot.Material)
			{
				Instance = UMaterialInstanceDynamic::Create(Slot.Material, GetTransientPackage());
			}
			for (const TPair<FName, float>& Pair : Result.Scalars)
			{
				Instance->SetScalarParameterValue(Pair.Key, Pair.Value);
			}
			for (const TPair<FName, FLinearColor>& Pair : Result.Vectors)
			{
				Instance->SetVectorParameterValue(Pair.Key, Pair.Value);
			}
			Blendables.Emplace(1.0f, Instance.Get());
		}

		Resolved.Add(MoveTemp(Result));
	}

	PostProcess->Priority = Priority;
	PostProcess->Settings.WeightedBlendables.Array = MoveTemp(Blendables);
}

#if WITH_EDITOR
void ACamFXStack::PreviewSeed()
{
	bPreviewDebugSeed = true;
	Refresh();
}

void ACamFXStack::PreviewNextSeed()
{
	++DebugSeed;
	PreviewSeed();
}

void ACamFXStack::PreviewDefaults()
{
	bPreviewDebugSeed = false;
	bHasSeed = false;
	Refresh();
}

void ACamFXStack::LoadPreset()
{
	if (Preset)
	{
		Modify();
		Slots = Preset->Slots;
		Refresh();
	}
}

void ACamFXStack::SaveToPreset()
{
	if (Preset)
	{
		Preset->Modify();
		Preset->Slots = Slots;
		Preset->MarkPackageDirty();
	}
}

void ACamFXStack::SyncParameters()
{
	Modify();
	for (FCamFXSlot& Slot : Slots)
	{
		CamFX::SyncParameters(Slot);
	}
	Refresh();
}

void ACamFXStack::PostEditChangeProperty(FPropertyChangedEvent& Event)
{
	Super::PostEditChangeProperty(Event);
	if (Event.GetPropertyName() == GET_MEMBER_NAME_CHECKED(ACamFXStack, Preset) && Preset && Slots.Num() == 0)
	{
		Slots = Preset->Slots;
	}
	for (FCamFXSlot& Slot : Slots)
	{
		CamFX::SyncParameters(Slot);
	}
	Refresh();
}
#endif
