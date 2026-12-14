// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#include "CamFXSubsystem.h"
#include "Engine/World.h"
#include "HAL/IConsoleManager.h"
#include "Modules/ModuleManager.h"

class FCamFXModule : public IModuleInterface
{
public:
	virtual void StartupModule() override
	{
		ApplySeedCommand = IConsoleManager::Get().RegisterConsoleCommand(
			TEXT("CamFX.ApplySeed"),
			TEXT("CamFX.ApplySeed <Seed> [Channel]"),
			FConsoleCommandWithWorldAndArgsDelegate::CreateStatic(&FCamFXModule::ApplySeed));

		ClearSeedCommand = IConsoleManager::Get().RegisterConsoleCommand(
			TEXT("CamFX.ClearSeed"),
			TEXT("CamFX.ClearSeed [Channel]"),
			FConsoleCommandWithWorldAndArgsDelegate::CreateStatic(&FCamFXModule::ClearSeed));
	}

	virtual void ShutdownModule() override
	{
		IConsoleManager::Get().UnregisterConsoleObject(ApplySeedCommand);
		IConsoleManager::Get().UnregisterConsoleObject(ClearSeedCommand);
	}

private:
	static void ApplySeed(const TArray<FString>& Args, UWorld* World)
	{
		if (Args.Num() > 0 && World)
		{
			const FName Channel = Args.Num() > 1 ? FName(*Args[1]) : NAME_None;
			UCamFXSubsystem::ApplySeedInWorld(World, FCString::Atoi(*Args[0]), Channel);
		}
	}

	static void ClearSeed(const TArray<FString>& Args, UWorld* World)
	{
		UCamFXSubsystem* Subsystem = World ? World->GetSubsystem<UCamFXSubsystem>() : nullptr;
		if (Subsystem)
		{
			Subsystem->ClearSeed(Args.Num() > 0 ? FName(*Args[0]) : NAME_None);
		}
	}

	IConsoleObject* ApplySeedCommand = nullptr;
	IConsoleObject* ClearSeedCommand = nullptr;
};

IMPLEMENT_MODULE(FCamFXModule, CamFX)
