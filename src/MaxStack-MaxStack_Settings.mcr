/*
================================================================================
Script Name: MaxStack_Settings
Category: MaxStack
Description: MaxStack preferences. Every setting is stored in
             userScripts\MaxStack\MaxStack_Settings.ini, one INI section per
             script (getINISetting / setINISetting).
================================================================================
*/

macroScript MaxStack_Settings
    category:"MaxStack"
    tooltip:"Settings : MaxStack preferences"
    buttonText:"Settings"
(
	global MaxStack_SettingsRollout
	try (DestroyDialog MaxStack_SettingsRollout) catch ()

	rollout MaxStack_SettingsRollout "MaxStack Settings" width:320 height:120
	(
		local iniFile = (getDir #userScripts) + "\\MaxStack\\MaxStack_Settings.ini"

		label lbl_info "No preferences yet." align:#left offset:[0,10]
		button btn_folder "Open settings folder" width:140 align:#left offset:[0,20]
		button btn_close "Close" width:80 align:#right offset:[0,-26]

		on btn_folder pressed do (
			local dir = getFilenamePath iniFile
			if not doesFileExist dir do makeDir dir all:true
			shellLaunch "explorer.exe" dir
		)

		on btn_close pressed do DestroyDialog MaxStack_SettingsRollout
	)

	CreateDialog MaxStack_SettingsRollout
)
