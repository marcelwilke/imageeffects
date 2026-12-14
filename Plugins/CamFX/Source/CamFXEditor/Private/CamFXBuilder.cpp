// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#include "CamFXBuilder.h"
#include "CamFXPreset.h"
#include "AssetRegistry/AssetRegistryModule.h"
#include "AssetToolsModule.h"
#include "Dom/JsonObject.h"
#include "Factories/MaterialFactoryNew.h"
#include "FileHelpers.h"
#include "HAL/FileManager.h"
#include "IAssetTools.h"
#include "Interfaces/IPluginManager.h"
#include "MaterialEditingLibrary.h"
#include "Engine/BlendableInterface.h"
#include "MaterialDomain.h"
#include "Materials/Material.h"
#include "Materials/MaterialExpressionCustom.h"
#include "Materials/MaterialExpressionScalarParameter.h"
#include "Materials/MaterialExpressionSceneTexture.h"
#include "Materials/MaterialExpressionTextureCoordinate.h"
#include "Materials/MaterialExpressionTime.h"
#include "Materials/MaterialExpressionVectorParameter.h"
#include "Materials/MaterialExpressionViewSize.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "UObject/Package.h"

DEFINE_LOG_CATEGORY_STATIC(LogCamFXBuilder, Log, All);

namespace
{
	const TCHAR* MaterialPath = TEXT("/CamFX/Materials");
	const TCHAR* PresetPath = TEXT("/CamFX/Presets");

	enum class EInputKind : uint8
	{
		Engine,
		Scalar,
		Vector
	};

	struct FInputSpec
	{
		EInputKind Kind = EInputKind::Engine;
		FString Name;
		FString Source;
		float Default = 0.0f;
		float Min = 0.0f;
		float Max = 1.0f;
		FLinearColor Color = FLinearColor::White;
	};

	FString PluginDir()
	{
		const TSharedPtr<IPlugin> Plugin = IPluginManager::Get().FindPlugin(TEXT("CamFX"));
		return Plugin.IsValid() ? Plugin->GetBaseDir() : FString();
	}

	float ToFloat(const FString& Text)
	{
		float Value = 0.0f;
		LexFromString(Value, *Text);
		return Value;
	}

	TArray<FInputSpec> ParseInputs(const FString& Code)
	{
		TArray<FInputSpec> Inputs;
		TArray<FString> Lines;
		Code.ParseIntoArrayLines(Lines);
		for (const FString& Line : Lines)
		{
			FString Text = Line.TrimStart();
			if (!Text.StartsWith(TEXT("//")))
			{
				continue;
			}
			TArray<FString> Tokens;
			Text.Mid(2).ParseIntoArrayWS(Tokens);
			if (Tokens.Num() < 3)
			{
				continue;
			}

			FInputSpec Spec;
			Spec.Name = Tokens[1];
			if (Tokens[0] == TEXT("@Input"))
			{
				Spec.Kind = EInputKind::Engine;
				Spec.Source = Tokens[2];
			}
			else if (Tokens[0] == TEXT("@Param") && Tokens.Num() >= 5)
			{
				Spec.Kind = EInputKind::Scalar;
				Spec.Default = ToFloat(Tokens[2]);
				Spec.Min = ToFloat(Tokens[3]);
				Spec.Max = ToFloat(Tokens[4]);
			}
			else if (Tokens[0] == TEXT("@Color") && Tokens.Num() >= 5)
			{
				Spec.Kind = EInputKind::Vector;
				Spec.Color = FLinearColor(ToFloat(Tokens[2]), ToFloat(Tokens[3]), ToFloat(Tokens[4]), 1.0f);
			}
			else
			{
				continue;
			}
			Inputs.Add(Spec);
		}
		return Inputs;
	}

	EBlendableLocation LocationFor(const FString& Stem)
	{
		if (Stem.StartsWith(TEXT("32")) || Stem.StartsWith(TEXT("CamFX_Uber")))
		{
			return BL_ReplacingTonemapper;
		}
		return FCString::Atoi(*Stem.Left(2)) >= 33 ? BL_SceneColorAfterTonemapping : BL_SceneColorBeforeBloom;
	}

	int32 PriorityFor(const FString& Stem)
	{
		static const TMap<FString, int32> Priorities =
		{
			{ TEXT("24"), 0 }, { TEXT("25"), 1 }, { TEXT("11"), 2 }, { TEXT("12"), 3 }, { TEXT("15"), 4 },
			{ TEXT("13"), 5 }, { TEXT("14"), 6 }, { TEXT("16"), 7 }, { TEXT("23"), 8 }, { TEXT("21"), 9 },
			{ TEXT("22"), 10 }, { TEXT("31"), 11 }, { TEXT("33"), 0 }, { TEXT("34"), 1 }, { TEXT("42"), 2 },
			{ TEXT("41"), 3 }, { TEXT("43"), 4 }, { TEXT("51"), 5 }
		};
		const int32* Priority = Priorities.Find(Stem.Left(2));
		return Priority ? *Priority : 0;
	}

	template <typename T>
	T* LoadOrCreate(const FString& Path, const FString& Name, TFunctionRef<T*()> Create)
	{
		const FString ObjectPath = FString::Printf(TEXT("%s/%s.%s"), *Path, *Name, *Name);
		if (T* Existing = LoadObject<T>(nullptr, *ObjectPath, nullptr, LOAD_NoWarn | LOAD_Quiet))
		{
			return Existing;
		}
		return Create();
	}

	UMaterial* BuildMaterial(const FString& Stem, const FString& Code)
	{
		const FString Name = TEXT("M_CamFX_") + Stem;
		UMaterial* Material = LoadOrCreate<UMaterial>(MaterialPath, Name, [&]()
		{
			IAssetTools& AssetTools = FModuleManager::LoadModuleChecked<FAssetToolsModule>(TEXT("AssetTools")).Get();
			return Cast<UMaterial>(AssetTools.CreateAsset(Name, MaterialPath, UMaterial::StaticClass(), NewObject<UMaterialFactoryNew>()));
		});
		if (!Material)
		{
			return nullptr;
		}

		Material->Modify();
		UMaterialEditingLibrary::DeleteAllMaterialExpressions(Material);
		Material->MaterialDomain = MD_PostProcess;
		Material->BlendableLocation = LocationFor(Stem);
		Material->BlendablePriority = PriorityFor(Stem);

		const TArray<FInputSpec> Inputs = ParseInputs(Code);

		UMaterialExpressionCustom* Custom = Cast<UMaterialExpressionCustom>(
			UMaterialEditingLibrary::CreateMaterialExpression(Material, UMaterialExpressionCustom::StaticClass(), 0, 0));
		Custom->Code = Code;
		Custom->OutputType = CMOT_Float3;
		Custom->Description = Stem;
		Custom->Inputs.Reset();
		for (const FInputSpec& Spec : Inputs)
		{
			FCustomInput Input;
			Input.InputName = FName(*Spec.Name);
			Custom->Inputs.Add(Input);
		}

		TMap<FString, UMaterialExpression*> EngineNodes;
		auto EngineNode = [&](const FString& Source) -> UMaterialExpression*
		{
			const FString Kind = Source == TEXT("Chain") ? TEXT("SceneTexture") : Source;
			if (UMaterialExpression** Found = EngineNodes.Find(Kind))
			{
				return *Found;
			}
			const int32 Y = EngineNodes.Num() * 150;
			UMaterialExpression* Node = nullptr;
			if (Kind == TEXT("TexCoord"))
			{
				Node = UMaterialEditingLibrary::CreateMaterialExpression(Material, UMaterialExpressionTextureCoordinate::StaticClass(), -900, Y);
			}
			else if (Kind == TEXT("SceneTexture"))
			{
				UMaterialExpressionSceneTexture* Scene = Cast<UMaterialExpressionSceneTexture>(
					UMaterialEditingLibrary::CreateMaterialExpression(Material, UMaterialExpressionSceneTexture::StaticClass(), -900, Y));
				Scene->SceneTextureId = PPI_PostProcessInput0;
				Node = Scene;
			}
			else if (Kind == TEXT("ViewSize"))
			{
				Node = UMaterialEditingLibrary::CreateMaterialExpression(Material, UMaterialExpressionViewSize::StaticClass(), -900, Y);
			}
			else if (Kind == TEXT("Time"))
			{
				Node = UMaterialEditingLibrary::CreateMaterialExpression(Material, UMaterialExpressionTime::StaticClass(), -900, Y);
			}
			EngineNodes.Add(Kind, Node);
			return Node;
		};

		int32 SortPriority = 0;
		for (const FInputSpec& Spec : Inputs)
		{
			if (Spec.Kind == EInputKind::Engine)
			{
				UMaterialExpression* Node = EngineNode(Spec.Source);
				if (!Node)
				{
					UE_LOG(LogCamFXBuilder, Warning, TEXT("%s: unknown input source %s"), *Stem, *Spec.Source);
					continue;
				}
				const bool bScene = Node->IsA<UMaterialExpressionSceneTexture>();
				UMaterialEditingLibrary::ConnectMaterialExpressions(Node, bScene ? TEXT("Color") : TEXT(""), Custom, Spec.Name);
				continue;
			}

			UMaterialExpression* Node = nullptr;
			if (Spec.Kind == EInputKind::Scalar)
			{
				UMaterialExpressionScalarParameter* Param = Cast<UMaterialExpressionScalarParameter>(
					UMaterialEditingLibrary::CreateMaterialExpression(Material, UMaterialExpressionScalarParameter::StaticClass(), -450, SortPriority * 80));
				Param->ParameterName = FName(*Spec.Name);
				Param->DefaultValue = Spec.Default;
				Param->SliderMin = Spec.Min;
				Param->SliderMax = Spec.Max;
				Param->Group = FName(*Stem);
				Param->SortPriority = SortPriority;
				Node = Param;
			}
			else
			{
				UMaterialExpressionVectorParameter* Param = Cast<UMaterialExpressionVectorParameter>(
					UMaterialEditingLibrary::CreateMaterialExpression(Material, UMaterialExpressionVectorParameter::StaticClass(), -450, SortPriority * 80));
				Param->ParameterName = FName(*Spec.Name);
				Param->DefaultValue = Spec.Color;
				Param->Group = FName(*Stem);
				Param->SortPriority = SortPriority;
				Node = Param;
			}
			++SortPriority;
			UMaterialEditingLibrary::ConnectMaterialExpressions(Node, TEXT(""), Custom, Spec.Name);
		}

		UMaterialEditingLibrary::ConnectMaterialProperty(Custom, TEXT(""), MP_EmissiveColor);
		UMaterialEditingLibrary::LayoutMaterialExpressions(Material);
		UMaterialEditingLibrary::RecompileMaterial(Material);
		Material->MarkPackageDirty();
		return Material;
	}

	UMaterialInterface* FindMaterial(const FString& Effect)
	{
		const FString Name = TEXT("M_CamFX_") + Effect;
		return LoadObject<UMaterialInterface>(nullptr, *FString::Printf(TEXT("%s/%s.%s"), MaterialPath, *Name, *Name), nullptr, LOAD_NoWarn | LOAD_Quiet);
	}

	bool ReadRange(const TSharedPtr<FJsonValue>& Value, float& OutMin, float& OutMax)
	{
		double Number = 0.0;
		if (Value->TryGetNumber(Number))
		{
			OutMin = OutMax = static_cast<float>(Number);
			return false;
		}
		const TArray<TSharedPtr<FJsonValue>>* Array = nullptr;
		if (Value->TryGetArray(Array) && Array->Num() == 2)
		{
			OutMin = static_cast<float>((*Array)[0]->AsNumber());
			OutMax = static_cast<float>((*Array)[1]->AsNumber());
			return true;
		}
		return false;
	}

	FLinearColor ReadColor(const TSharedPtr<FJsonValue>& Value)
	{
		const TArray<TSharedPtr<FJsonValue>>& Array = Value->AsArray();
		FLinearColor Color(1.0f, 1.0f, 1.0f, 1.0f);
		for (int32 Index = 0; Index < FMath::Min(Array.Num(), 4); ++Index)
		{
			Color.Component(Index) = static_cast<float>(Array[Index]->AsNumber());
		}
		return Color;
	}

	void ApplyOverride(FCamFXSlot& Slot, const FString& Name, const TSharedPtr<FJsonValue>& Value)
	{
		const FName ParamName(*Name);
		if (FCamFXScalarParam* Scalar = Slot.Scalars.FindByPredicate([&](const FCamFXScalarParam& P) { return P.Name == ParamName; }))
		{
			float Min = 0.0f;
			float Max = 0.0f;
			const bool bRange = ReadRange(Value, Min, Max);
			Scalar->Mode = bRange ? ECamFXParamMode::Range : ECamFXParamMode::Fixed;
			Scalar->Min = Min;
			Scalar->Max = Max;
			Scalar->Value = bRange ? 0.5f * (Min + Max) : Min;
			return;
		}
		if (FCamFXVectorParam* Vector = Slot.Vectors.FindByPredicate([&](const FCamFXVectorParam& P) { return P.Name == ParamName; }))
		{
			const TArray<TSharedPtr<FJsonValue>>& Array = Value->AsArray();
			const bool bRange = Array.Num() == 2 && Array[0]->Type == EJson::Array;
			Vector->Mode = bRange ? ECamFXParamMode::Range : ECamFXParamMode::Fixed;
			Vector->Min = ReadColor(bRange ? Array[0] : Value);
			Vector->Max = ReadColor(bRange ? Array[1] : Value);
			Vector->Value = FMath::Lerp(Vector->Min, Vector->Max, 0.5f);
			return;
		}
		UE_LOG(LogCamFXBuilder, Warning, TEXT("Preset parameter %s not found on %s"), *Name, *Slot.GetKey().ToString());
	}

	UCamFXPreset* BuildPreset(const FString& Name, const TSharedPtr<FJsonObject>& Root)
	{
		const FString AssetName = TEXT("P_CamFX_") + Name;
		UCamFXPreset* Preset = LoadOrCreate<UCamFXPreset>(PresetPath, AssetName, [&]()
		{
			UPackage* Package = CreatePackage(*FString::Printf(TEXT("%s/%s"), PresetPath, *AssetName));
			UCamFXPreset* Created = NewObject<UCamFXPreset>(Package, FName(*AssetName), RF_Public | RF_Standalone);
			FAssetRegistryModule::AssetCreated(Created);
			return Created;
		});

		Preset->Modify();
		Preset->Slots.Reset();
		for (const TSharedPtr<FJsonValue>& SlotValue : Root->GetArrayField(TEXT("slots")))
		{
			const TSharedPtr<FJsonObject> Object = SlotValue->AsObject();
			const FString Effect = Object->GetStringField(TEXT("effect"));

			FCamFXSlot Slot;
			Slot.Material = FindMaterial(Effect);
			if (!Slot.Material)
			{
				UE_LOG(LogCamFXBuilder, Warning, TEXT("Preset %s: material for %s missing"), *Name, *Effect);
				continue;
			}
			FString Key;
			Slot.Key = Object->TryGetStringField(TEXT("key"), Key) ? FName(*Key) : FName(*Effect);
			double Probability = 1.0;
			if (Object->TryGetNumberField(TEXT("probability"), Probability))
			{
				Slot.Probability = static_cast<float>(Probability);
			}
			CamFX::SyncParameters(Slot);

			const TSharedPtr<FJsonObject>* Params = nullptr;
			if (Object->TryGetObjectField(TEXT("params"), Params))
			{
				for (const TPair<FString, TSharedPtr<FJsonValue>>& Pair : (*Params)->Values)
				{
					ApplyOverride(Slot, Pair.Key, Pair.Value);
				}
			}
			Preset->Slots.Add(MoveTemp(Slot));
		}
		Preset->MarkPackageDirty();
		return Preset;
	}
}

void CamFXBuilder::BuildMaterials()
{
	const FString Dir = PluginDir() / TEXT("HLSL");
	TArray<FString> Files;
	IFileManager::Get().FindFiles(Files, *(Dir / TEXT("*.hlsl")), true, false);
	Files.Sort();

	TArray<UPackage*> Packages;
	for (const FString& File : Files)
	{
		const FString Stem = FPaths::GetBaseFilename(File);
		if (Stem == TEXT("CamFX_Template"))
		{
			continue;
		}
		FString Code;
		if (!FFileHelper::LoadFileToString(Code, *(Dir / File)))
		{
			UE_LOG(LogCamFXBuilder, Error, TEXT("Cannot read %s"), *File);
			continue;
		}
		if (UMaterial* Material = BuildMaterial(Stem, Code))
		{
			Packages.Add(Material->GetPackage());
			UE_LOG(LogCamFXBuilder, Display, TEXT("Built %s"), *Material->GetPathName());
		}
	}
	UEditorLoadingAndSavingUtils::SavePackages(Packages, false);
}

void CamFXBuilder::BuildPresets()
{
	const FString Dir = PluginDir() / TEXT("Presets");
	TArray<FString> Files;
	IFileManager::Get().FindFiles(Files, *(Dir / TEXT("*.json")), true, false);
	Files.Sort();

	TArray<UPackage*> Packages;
	for (const FString& File : Files)
	{
		FString Text;
		TSharedPtr<FJsonObject> Root;
		if (!FFileHelper::LoadFileToString(Text, *(Dir / File)) || !FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(Text), Root) || !Root.IsValid())
		{
			UE_LOG(LogCamFXBuilder, Error, TEXT("Cannot parse %s"), *File);
			continue;
		}
		if (UCamFXPreset* Preset = BuildPreset(FPaths::GetBaseFilename(File), Root))
		{
			Packages.Add(Preset->GetPackage());
			UE_LOG(LogCamFXBuilder, Display, TEXT("Built %s"), *Preset->GetPathName());
		}
	}
	UEditorLoadingAndSavingUtils::SavePackages(Packages, false);
}

void CamFXBuilder::BuildAll()
{
	BuildMaterials();
	BuildPresets();
}
