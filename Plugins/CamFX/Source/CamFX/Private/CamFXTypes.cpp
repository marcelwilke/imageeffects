// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#include "CamFXTypes.h"
#include "Materials/MaterialInterface.h"
#include "Misc/Crc.h"

namespace
{
	uint32 Mix(uint32 H)
	{
		H ^= H >> 16;
		H *= 0x7feb352dU;
		H ^= H >> 15;
		H *= 0x846ca68bU;
		H ^= H >> 16;
		return H;
	}

	FString Number(float Value)
	{
		return FString::SanitizeFloat(Value);
	}
}

FName FCamFXSlot::GetKey() const
{
	if (!Key.IsNone())
	{
		return Key;
	}
	return Material ? Material->GetFName() : NAME_None;
}

uint32 CamFX::Hash(int32 Seed, FName Key, const FString& Name)
{
	uint32 H = Mix(static_cast<uint32>(Seed) + 0x9e3779b9U);
	H = Mix(H ^ FCrc::StrCrc32(*Key.ToString()));
	H = Mix(H ^ FCrc::StrCrc32(*Name));
	return H;
}

float CamFX::Unit(uint32 InHash)
{
	return static_cast<float>(InHash >> 8) / 16777216.0f;
}

FCamFXResolvedSlot CamFX::Resolve(const FCamFXSlot& Slot, int32 Seed, bool bSeeded)
{
	FCamFXResolvedSlot Result;
	Result.Key = Slot.GetKey();
	Result.Material = Slot.Material;
	Result.bActive = Slot.bEnabled && Slot.Material && (!bSeeded || Unit(Hash(Seed, Result.Key, TEXT("@active"))) < Slot.Probability);

	for (const FCamFXScalarParam& Param : Slot.Scalars)
	{
		float Value = Param.Value;
		if (bSeeded && Param.Mode == ECamFXParamMode::Range)
		{
			Value = FMath::Lerp(Param.Min, Param.Max, Unit(Hash(Seed, Result.Key, Param.Name.ToString())));
		}
		Result.Scalars.Add(Param.Name, Value);
	}

	for (const FCamFXVectorParam& Param : Slot.Vectors)
	{
		FLinearColor Value = Param.Value;
		if (bSeeded && Param.Mode == ECamFXParamMode::Range)
		{
			const FString Name = Param.Name.ToString();
			Value.R = FMath::Lerp(Param.Min.R, Param.Max.R, Unit(Hash(Seed, Result.Key, Name + TEXT(".R"))));
			Value.G = FMath::Lerp(Param.Min.G, Param.Max.G, Unit(Hash(Seed, Result.Key, Name + TEXT(".G"))));
			Value.B = FMath::Lerp(Param.Min.B, Param.Max.B, Unit(Hash(Seed, Result.Key, Name + TEXT(".B"))));
			Value.A = FMath::Lerp(Param.Min.A, Param.Max.A, Unit(Hash(Seed, Result.Key, Name + TEXT(".A"))));
		}
		Result.Vectors.Add(Param.Name, Value);
	}

	return Result;
}

FString CamFX::ToJson(int32 Seed, bool bSeeded, const TArray<FCamFXResolvedSlot>& Slots)
{
	FString Json = FString::Printf(TEXT("{\"seed\":%s,\"slots\":["), bSeeded ? *FString::FromInt(Seed) : TEXT("null"));

	for (int32 Index = 0; Index < Slots.Num(); ++Index)
	{
		const FCamFXResolvedSlot& Slot = Slots[Index];
		Json += FString::Printf(TEXT("%s{\"key\":\"%s\",\"material\":\"%s\",\"active\":%s,\"scalars\":{"),
			Index > 0 ? TEXT(",") : TEXT(""),
			*Slot.Key.ToString(),
			Slot.Material ? *Slot.Material->GetPathName() : TEXT(""),
			Slot.bActive ? TEXT("true") : TEXT("false"));

		int32 Count = 0;
		for (const TPair<FName, float>& Pair : Slot.Scalars)
		{
			Json += FString::Printf(TEXT("%s\"%s\":%s"), Count++ > 0 ? TEXT(",") : TEXT(""), *Pair.Key.ToString(), *Number(Pair.Value));
		}

		Json += TEXT("},\"vectors\":{");
		Count = 0;
		for (const TPair<FName, FLinearColor>& Pair : Slot.Vectors)
		{
			const FLinearColor& C = Pair.Value;
			Json += FString::Printf(TEXT("%s\"%s\":[%s,%s,%s,%s]"), Count++ > 0 ? TEXT(",") : TEXT(""), *Pair.Key.ToString(),
				*Number(C.R), *Number(C.G), *Number(C.B), *Number(C.A));
		}
		Json += TEXT("}}");
	}

	Json += TEXT("]}");
	return Json;
}

#if WITH_EDITOR
void CamFX::SyncParameters(FCamFXSlot& Slot)
{
	if (!Slot.Material)
	{
		Slot.Scalars.Reset();
		Slot.Vectors.Reset();
		return;
	}

	using FParam = TPair<FMaterialParameterInfo, FMaterialParameterMetadata>;
	auto Sorted = [](const TMap<FMaterialParameterInfo, FMaterialParameterMetadata>& Map)
	{
		TArray<FParam> Array = Map.Array();
		Array.Sort([](const FParam& A, const FParam& B)
		{
			if (A.Value.SortPriority != B.Value.SortPriority)
			{
				return A.Value.SortPriority < B.Value.SortPriority;
			}
			return A.Key.Name.LexicalLess(B.Key.Name);
		});
		return Array;
	};

	TMap<FMaterialParameterInfo, FMaterialParameterMetadata> ScalarMap;
	Slot.Material->GetAllParametersOfType(EMaterialParameterType::Scalar, ScalarMap);
	TArray<FCamFXScalarParam> Scalars;
	for (const FParam& Pair : Sorted(ScalarMap))
	{
		if (const FCamFXScalarParam* Existing = Slot.Scalars.FindByPredicate([&](const FCamFXScalarParam& P) { return P.Name == Pair.Key.Name; }))
		{
			Scalars.Add(*Existing);
			continue;
		}
		FCamFXScalarParam Param;
		Param.Name = Pair.Key.Name;
		Param.Value = Pair.Value.Value.AsScalar();
		const bool bHasRange = Pair.Value.ScalarMax > Pair.Value.ScalarMin;
		Param.Min = bHasRange ? Pair.Value.ScalarMin : Param.Value;
		Param.Max = bHasRange ? Pair.Value.ScalarMax : Param.Value;
		Scalars.Add(Param);
	}
	Slot.Scalars = MoveTemp(Scalars);

	TMap<FMaterialParameterInfo, FMaterialParameterMetadata> VectorMap;
	Slot.Material->GetAllParametersOfType(EMaterialParameterType::Vector, VectorMap);
	TArray<FCamFXVectorParam> Vectors;
	for (const FParam& Pair : Sorted(VectorMap))
	{
		if (const FCamFXVectorParam* Existing = Slot.Vectors.FindByPredicate([&](const FCamFXVectorParam& P) { return P.Name == Pair.Key.Name; }))
		{
			Vectors.Add(*Existing);
			continue;
		}
		FCamFXVectorParam Param;
		Param.Name = Pair.Key.Name;
		Param.Value = Pair.Value.Value.AsLinearColor();
		Param.Min = Param.Value;
		Param.Max = Param.Value;
		Vectors.Add(Param);
	}
	Slot.Vectors = MoveTemp(Vectors);
}
#endif
