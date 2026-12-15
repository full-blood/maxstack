/*
================================================================================
Script Name: MaxStack_ChangeLayer
Category: MaxStack
Description: Shows the layer of the selected objects and moves them to another
             layer picked from a list of every layer in the scene.
================================================================================
*/

macroScript MaxStack_ChangeLayer
    category:"MaxStack"
    tooltip:"Change Layer : Move the selected objects to another layer"
    buttonText:"Change Layer"
    iconName:"MaxStack/ChangeLayer"
(
	global MaxStack_ChangeLayerRollout

	try(DestroyDialog MaxStack_ChangeLayerRollout)catch()

	rollout MaxStack_ChangeLayerRollout "Change Layer" width:270 height:140
	(
		label lbl_title "Current layer:" pos:[20,12] width:75 height:18
		label lbl_current "-" pos:[100,12] width:150 height:18
		dropDownList ddl_layers "Assign layer:" pos:[20,40] width:230 height:20
		button btn_update "Update" pos:[20,96] width:70 height:26
		button btn_apply "Apply" pos:[100,96] width:70 height:26
		button btn_close "Close" pos:[180,96] width:70 height:26

		-- --- 1. HELPERS ---
		-- Layer of the selection: its name, "Multiple layers" or "No selection"
		fn getSelectionLayerName =
		(
			local names = #()
			for o in selection do appendIfUnique names o.layer.name
			case names.count of
			(
				0: "No selection"
				1: names[1]
				default: "Multiple layers"
			)
		)

		fn refreshUI =
		(
			-- 1. Sorted list of every layer in the scene
			local layerNames = for i = 0 to LayerManager.count - 1 collect (LayerManager.getLayer i).name
			sort layerNames
			ddl_layers.items = layerNames

			-- 2. Show the selection's layer and preselect it (else the current layer)
			local selLayer = getSelectionLayerName()
			lbl_current.text = selLayer
			local idx = findItem layerNames selLayer
			if idx == 0 do idx = findItem layerNames LayerManager.current.name
			ddl_layers.selection = idx
		)

		-- --- 2. EVENTS ---
		on MaxStack_ChangeLayerRollout open do refreshUI()

		on btn_update pressed do refreshUI()

		on btn_apply pressed do
		(
			local layer = if ddl_layers.selected != undefined then LayerManager.getLayerFromName ddl_layers.selected else undefined
			if selection.count == 0 then messageBox "Please select the objects to move." title:"MaxStack Error"
			else if layer == undefined then messageBox "Please pick a layer in the list." title:"MaxStack Error"
			else
			(
				undo "Change Layer" on
				(
					for obj in selection do layer.addNode obj
				)
				DestroyDialog MaxStack_ChangeLayerRollout
			)
		)

		on btn_close pressed do DestroyDialog MaxStack_ChangeLayerRollout
	)

	CreateDialog MaxStack_ChangeLayerRollout
)
