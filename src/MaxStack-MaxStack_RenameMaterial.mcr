/*
================================================================================
Script Name: MaxStack_RenameMaterial
Category: MaxStack
Description: Renames the material of the first selected object through a rename
             dialog.
================================================================================
*/

macroScript MaxStack_RenameMaterial
    category:"MaxStack"
    tooltip:"Rename material : Rename selected object's material"
    buttonText:"Rename material"
    iconName:"MaxStack/RenameMaterial"
(
	-- 1. Guards: one object with a material
	local obj = if selection.count > 0 then selection[1] else undefined
	if obj == undefined then
		messageBox "Please select an object." title:"MaxStack Error"
	else if obj.material == undefined then
		messageBox ("\"" + obj.name + "\" has no material.") title:"MaxStack Error"
	else
	(
		local mat = obj.material

		-- 2. Ask for the new name
		local dlg = dotNetObject "MaxCustomControls.RenameInstanceDialog" mat.name
		dlg.text = "Rename material of selected object"
		dlg.ShowModal()
		local okPressed = dotNet.compareEnums dlg.DialogResult ((dotNetClass "System.Windows.Forms.DialogResult").OK)
		local newName = dlg.InstanceName as string

		-- 3. Rename only on OK, with a new non-empty name
		if okPressed and newName != "" and newName != mat.name do
		(
			undo "Rename Material" on mat.name = newName
			format "MaxStack_RenameMaterial: material renamed to \"%\"\n" newName
		)
	)
)
