/*
================================================================================
Script Name: MaxStack_ObjectList
Category: MaxStack
Description: Lists the selected objects sorted by layer, with group heads
             marked [group]. Rows picked in the list can be selected in the
             scene (a group member opens its group, a group head closes it)
             or moved to another layer picked from every layer of the scene.
             A second list shows every hidden or every frozen object.
================================================================================
*/

macroScript MaxStack_ObjectList
    category:"MaxStack"
    tooltip:"Object List : List the selected objects by layer, then select them or move them to another layer"
    buttonText:"Object List"
    iconName:"MaxStack/ObjectList"
(
	global MaxStack_ObjectListRollout
	try (DestroyDialog MaxStack_ObjectListRollout) catch ()

	rollout MaxStack_ObjectListRollout "Object List" width:830 height:635
	(
		local rowNodes = #()     -- node of each row of list_o, undefined for a layer row

		label lbl_obj "Selected objects by layer" pos:[10,8] width:400 height:16
		multiListBox list_o "" pos:[10,26] width:400 height:40
		button btn_update "Update list" pos:[10,570] width:90 height:22 tooltip:"Rebuild the list from the current selection"
		button btn_select "Select objects" pos:[110,570] width:90 height:22 tooltip:"Select the objects picked in the list"
		button btn_change "Change layer" pos:[210,570] width:90 height:22 tooltip:"Move the objects picked in the list to the layer below"
		dropDownList ddl_layers "" pos:[10,600] width:400

		label lbl_state "Hidden / frozen objects" pos:[420,8] width:400 height:16
		listBox list_q "" pos:[420,26] width:400 height:40
		button btn_hidden "Get all hidden" pos:[420,570] width:90 height:22 tooltip:"List every hidden object of the scene"
		button btn_frozen "Get all frozen" pos:[520,570] width:90 height:22 tooltip:"List every frozen object of the scene"

		-- --- 1. HELPERS ---
		-- Sorted names of every layer of the scene
		fn allLayerNames =
		(
			local names = for i = 0 to LayerManager.count - 1 collect (LayerManager.getLayer i).name
			sort names
		)

		-- Rebuild the object list from the selection, and the layer list
		fn updateList =
		(
			-- 1. Layers used by the selection, sorted
			local sel = selection as array
			local usedLayers = #()
			for o in sel do appendIfUnique usedLayers o.layer.name
			sort usedLayers

			-- 2. One row per layer, then one row per object of that layer
			local items = #()
			rowNodes = #()
			for layerName in usedLayers do
			(
				append items ("+ " + layerName)
				append rowNodes undefined
				for o in sel where o.layer.name == layerName do
				(
					append items ((if isGroupHead o then "   - [group] " else "   - ") + o.name)
					append rowNodes o
				)
			)
			list_o.items = items
			list_o.selection = #{}

			-- 3. Every layer, the current one preselected
			local layerNames = allLayerNames()
			local keep = ddl_layers.selected
			ddl_layers.items = layerNames
			local idx = if keep != undefined then findItem layerNames keep else 0
			if idx == 0 do idx = findItem layerNames LayerManager.current.name
			ddl_layers.selection = idx
		)

		-- Nodes of the object rows picked in the list (layer rows are ignored),
		-- and the number of rows whose object was deleted since the list was built
		fn pickedNodes =
		(
			local nodes = #()
			local missing = 0
			for i in list_o.selection where rowNodes[i] != undefined do
			(
				if isValidNode rowNodes[i] then append nodes rowNodes[i] else missing += 1
			)
			#(nodes, missing)
		)

		fn reportMissing missing =
		(
			if missing > 0 do
				messageBox ((missing as string) + " object(s) skipped: deleted since the list was built. Press Update list.") title:"MaxStack"
		)

		-- --- 2. EVENTS ---
		on MaxStack_ObjectListRollout open do updateList()

		on btn_update pressed do updateList()

		on btn_select pressed do
		(
			local picked = pickedNodes()
			local nodes = picked[1]
			if nodes.count == 0 and picked[2] == 0 then
				messageBox "Pick one or more objects in the list (layer rows are ignored)." title:"MaxStack Error"
			else
			(
				-- 1. A group member is reachable only in an open group; a group head closes its group
				for n in nodes do
				(
					if isGroupMember n and isValidNode n.parent do setGroupOpen n.parent true
					if isGroupHead n do setGroupOpen n false
				)
				-- 2. Select them
				clearSelection()
				select nodes
				reportMissing picked[2]
			)
		)

		on btn_change pressed do
		(
			local picked = pickedNodes()
			local nodes = picked[1]
			local layer = if ddl_layers.selected != undefined then LayerManager.getLayerFromName ddl_layers.selected else undefined
			if nodes.count == 0 and picked[2] == 0 then
				messageBox "Pick one or more objects in the list (layer rows are ignored)." title:"MaxStack Error"
			else if layer == undefined then
				messageBox "Pick a layer in the layer list." title:"MaxStack Error"
			else
			(
				-- 1. Move the objects
				undo "Change Layer" on
				(
					for n in nodes do layer.addNode n
				)

				-- 2. Check every object reached the layer, report the others
				local failed = for n in nodes where n.layer.name != layer.name collect n.name
				if failed.count > 0 do
				(
					local msg = "Not moved to " + layer.name + ":"
					for f in failed do msg += "\n- " + f
					messageBox msg title:"MaxStack Error"
				)
				format "MaxStack Object List: % object(s) moved to layer %\n" (nodes.count - failed.count) layer.name
				reportMissing picked[2]

				-- 3. Refresh the list from the selection
				updateList()
			)
		)

		on btn_hidden pressed do
		(
			local names = for o in objects where o.isHidden collect o.name
			list_q.items = sort names
			lbl_state.text = "Hidden objects: " + (names.count as string)
		)

		on btn_frozen pressed do
		(
			local names = for o in objects where o.isFrozen collect o.name
			list_q.items = sort names
			lbl_state.text = "Frozen objects: " + (names.count as string)
		)
	)

	CreateDialog MaxStack_ObjectListRollout
)
