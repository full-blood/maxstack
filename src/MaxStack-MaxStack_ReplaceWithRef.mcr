/*
================================================================================
Script Name: MaxStack_ReplaceWithRef
Category: MaxStack
Description: Copies a set of objects onto several targets as instances, keeping
             their position relative to a reference. Store the objects to
             copy, then the reference object they are placed around, then the
             new targets. For each target, the objects are instanced and
             placed so that they sit around the target exactly as they sit
             around the reference: position and rotation follow the pivots
             of the reference and the target (scale is ignored). With
             world-aligned pivots this is a plain move. Instances keep the
             layers and the group hierarchy of their source objects.
================================================================================
*/

macroScript MaxStack_ReplaceWithRef
    category:"MaxStack"
    tooltip:"Replace with ref. : Instance objects onto targets, keeping their offset from a reference"
    buttonText:"Replace with ref."
    iconName:"MaxStack/ReplaceWithRef"
(
	global MaxStack_ReplaceWithRefRollout
	try (DestroyDialog MaxStack_ReplaceWithRefRollout) catch ()

	rollout MaxStack_ReplaceWithRefRollout "Replace with reference" width:300 height:160
	(
		local objNodes = #()     -- every node to copy (whole selection)
		local objTops = #()      -- top-level nodes among them
		local refNode = undefined
		local targetTops = #()

		button btn_obj "Get objects" width:100 height:22 pos:[15,15] tooltip:"Store the selected objects to copy"
		label lbl_obj "-" width:165 height:22 pos:[130,19]
		button btn_ref "Get reference" width:100 height:22 pos:[15,45] tooltip:"Store the object the copied objects are placed around"
		label lbl_ref "-" width:165 height:22 pos:[130,49]
		button btn_newref "Get new targets" width:100 height:22 pos:[15,75] tooltip:"Store the targets that receive a copy"
		label lbl_newref "-" width:165 height:22 pos:[130,79]
		button btn_paste "Paste instances" width:100 height:30 pos:[15,110] tooltip:"Instance the objects on every target"
		label lbl_paste "" width:165 height:22 pos:[130,118]

		-- --- HELPERS ---
		-- Top-level nodes of a list: their parent is not in the list
		fn topNodes nodes =
		(
			for n in nodes where n.parent == undefined or (findItem nodes n.parent) == 0 collect n
		)

		fn countText n =
		(
			case n of
			(
				0: "nothing selected"
				1: "1 object/group"
				default: (n as string) + " objects/groups"
			)
		)

		fn validNodes nodes = for n in nodes where isValidNode n collect n

		-- Pivot transform without scale: rotation and position only
		fn pivotMatrix n =
		(
			local m = n.transform.rotation as matrix3
			m.row4 = n.transform.pos
			m
		)

		-- --- STORE ---
		on btn_obj pressed do
		(
			objNodes = selection as array
			objTops = topNodes objNodes
			lbl_obj.text = countText objTops.count
		)

		on btn_ref pressed do
		(
			local tops = topNodes (selection as array)
			if tops.count == 1 then
			(
				refNode = tops[1]
				lbl_ref.text = refNode.name
			)
			else
			(
				refNode = undefined
				lbl_ref.text = "Select one object/group"
			)
		)

		on btn_newref pressed do
		(
			targetTops = topNodes (selection as array)
			lbl_newref.text = countText targetTops.count
		)

		-- --- PASTE ---
		on btn_paste pressed do
		(
			-- 1. Check the stored nodes still exist
			objNodes = validNodes objNodes
			objTops = topNodes objNodes
			targetTops = validNodes targetTops
			if objNodes.count == 0 then
				messageBox "Store the objects to copy first (Get objects)." title:"MaxStack Error"
			else if not isValidNode refNode then
				messageBox "Store one reference object first (Get reference)." title:"MaxStack Error"
			else if targetTops.count == 0 then
				messageBox "Store at least one target first (Get new targets)." title:"MaxStack Error"
			else
			(
				local allNew = #()
				local skipped = 0

				undo "Replace with reference" on
				(
					for t in targetTops do
					(
						-- 2. A target that is the reference itself would stack a copy on the originals
						if t == refNode then (skipped += 1; continue)

						-- 3. Instance the whole set at once to keep its hierarchy
						local srcNodes = #()
						local newNodes = #()
						maxOps.cloneNodes objNodes cloneType:#instance actualNodeList:&srcNodes newNodes:&newNodes

						-- 4. Same layers as the source objects
						for i = 1 to newNodes.count do srcNodes[i].layer.addNode newNodes[i]

						-- 5. Place the top-level instances relative to the target as the
						--    originals are relative to the reference (children follow)
						local delta = (inverse (pivotMatrix refNode)) * (pivotMatrix t)
						for n in topNodes newNodes do n.transform = n.transform * delta

						join allNew newNodes
					)
				)

				-- 6. Select the result and report
				if allNew.count > 0 do select allNew
				local done = targetTops.count - skipped
				lbl_paste.text = (done as string) + " target(s) done"
				format "MaxStack Replace with ref.: % object(s) instanced on % target(s)\n" objTops.count done
				if skipped > 0 do
					messageBox ((skipped as string) + " target(s) skipped: the target is the reference itself.") title:"MaxStack"
			)
		)
	)

	CreateDialog MaxStack_ReplaceWithRefRollout
)
