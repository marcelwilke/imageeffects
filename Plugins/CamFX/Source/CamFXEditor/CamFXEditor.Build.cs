// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

using UnrealBuildTool;

public class CamFXEditor : ModuleRules
{
	public CamFXEditor(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

		PrivateDependencyModuleNames.AddRange(new string[]
		{
			"Core",
			"CoreUObject",
			"Engine",
			"CamFX",
			"UnrealEd",
			"MaterialEditor",
			"AssetTools",
			"AssetRegistry",
			"Projects",
			"Json",
			"ToolMenus",
			"Slate",
			"SlateCore"
		});
	}
}
