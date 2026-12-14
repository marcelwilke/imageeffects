// Copyright (c) 2026 Marcel Wilke. Licensed under the MIT License.

using UnrealBuildTool;

public class CamFX : ModuleRules
{
	public CamFX(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

		PublicDependencyModuleNames.AddRange(new string[]
		{
			"Core",
			"CoreUObject",
			"Engine"
		});
	}
}
