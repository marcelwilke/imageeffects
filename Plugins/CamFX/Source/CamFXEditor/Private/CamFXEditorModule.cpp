// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

#include "CamFXBuilder.h"
#include "HAL/IConsoleManager.h"
#include "Modules/ModuleManager.h"
#include "ToolMenus.h"

#define LOCTEXT_NAMESPACE "CamFXEditor"

class FCamFXEditorModule : public IModuleInterface
{
public:
	virtual void StartupModule() override
	{
		BuildCommand = IConsoleManager::Get().RegisterConsoleCommand(
			TEXT("CamFX.Build"),
			TEXT("Builds CamFX materials from HLSL and presets from JSON."),
			FConsoleCommandDelegate::CreateStatic(&CamFXBuilder::BuildAll));

		UToolMenus::RegisterStartupCallback(FSimpleMulticastDelegate::FDelegate::CreateRaw(this, &FCamFXEditorModule::RegisterMenus));
	}

	virtual void ShutdownModule() override
	{
		IConsoleManager::Get().UnregisterConsoleObject(BuildCommand);
		UToolMenus::UnRegisterStartupCallback(this);
		UToolMenus::UnregisterOwner(this);
	}

private:
	void RegisterMenus()
	{
		FToolMenuOwnerScoped Owner(this);
		UToolMenu* Menu = UToolMenus::Get()->ExtendMenu(TEXT("LevelEditor.MainMenu.Tools"));
		FToolMenuSection& Section = Menu->FindOrAddSection(TEXT("CamFX"), LOCTEXT("Section", "CamFX"));
		Section.AddMenuEntry(
			TEXT("CamFXBuildAll"),
			LOCTEXT("BuildAll", "Build CamFX Materials and Presets"),
			LOCTEXT("BuildAllTooltip", "Creates /CamFX/Materials from Plugins/CamFX/HLSL and /CamFX/Presets from Plugins/CamFX/Presets."),
			FSlateIcon(),
			FUIAction(FExecuteAction::CreateStatic(&CamFXBuilder::BuildAll)));
	}

	IConsoleObject* BuildCommand = nullptr;
};

#undef LOCTEXT_NAMESPACE

IMPLEMENT_MODULE(FCamFXEditorModule, CamFXEditor)
