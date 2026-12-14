// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#include "CamFXPreset.h"

#if WITH_EDITOR
void UCamFXPreset::PostEditChangeProperty(FPropertyChangedEvent& Event)
{
	Super::PostEditChangeProperty(Event);
	for (FCamFXSlot& Slot : Slots)
	{
		CamFX::SyncParameters(Slot);
	}
}
#endif
