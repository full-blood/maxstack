/*
================================================================================
Script Name: MaxStack_GridTool
Category: MaxStack
Description: Creates construction grids aligned on a two-point tape (the tape
             sets the grid's position and orientation), lists every grid in the
             scene and activates the chosen one as the current grid, optionally
             switching every orthographic view to its grid view. Can also align
             the Z rotation of the selected objects with the active grid.
================================================================================
*/

macroScript MaxStack_GridTool
    category:"MaxStack"
    tooltip:"Grid Tool : Create, list and activate tape-aligned construction grids"
    buttonText:"Grid Tool"
    iconName:"MaxStack/GridTool"
(
	global MaxStack_GridToolRollout

	try(DestroyDialog MaxStack_GridToolRollout)catch()

	rollout MaxStack_GridToolRollout "Grid Tool" width:240 height:240
	(
		-- Dialog state (kept while the dialog is open)
		local gridList = #()          -- grid nodes, same order as the list box
		local savedSelection = #()    -- selection restored after "Set selected"
		local savedViewTypes = #()    -- view types before switching to grid views
		local viewsSaved = false      -- true while savedViewTypes must be restored
		local activeGrid = undefined  -- grid set with "Set selected"
		local createdNodes = #()      -- nodes drawn by the user during "Create"
		local pendingTapes = #()      -- tapes to delete once their grid is gone
		local isDeletingTapes = false
		local renameCallback = undefined

		listBox lbx_grids "Grids in scene:" pos:[20,10] width:200 height:8
		checkbox chk_allViews "Update all views" pos:[20,140]
		button btn_create "Create" pos:[20,170] width:95 height:20
		button btn_set "Set selected" pos:[125,170] width:95 height:20
		button btn_reset "Reset grid" pos:[20,198] width:95 height:20
		button btn_rotate "Rotate objects" pos:[125,198] width:95 height:20

		-- --- 1. HELPERS ---
		fn getSelectedGrid =
		(
			local idx = lbx_grids.selection
			if idx > 0 and idx <= gridList.count and isValidNode gridList[idx] then gridList[idx] else undefined
		)

		-- Rebuild the grid list; keeps the current list selection unless told otherwise
		fn refreshList selectNode:unsupplied =
		(
			if selectNode == unsupplied do selectNode = getSelectedGrid()
			gridList = for o in objects where classOf o == grid collect o
			lbx_grids.items = for g in gridList collect g.name
			lbx_grids.selection = if isValidNode selectNode then (findItem gridList selectNode) else 0
		)

		fn collectNode n = append createdNodes n

		fn isGridTape t = isValidNode t and classOf t == tape

		-- --- 2. SCENE CALLBACKS ---
		fn onSelectionChanged =
		(
			if selection.count == 1 and classOf selection[1] == grid do
			(
				local idx = findItem gridList selection[1]
				if idx > 0 do lbx_grids.selection = idx
			)
		)

		-- A deleted grid takes its parent tape with it (deleted after the grid is gone)
		fn onPreDelete =
		(
			if not isDeletingTapes do
			(
				local node = callbacks.notificationParam()
				if isValidNode node and classOf node == grid and isGridTape node.parent do
					appendIfUnique pendingTapes node.parent
			)
		)

		fn onPostDelete =
		(
			if not isDeletingTapes do
			(
				local tapes = for t in pendingTapes where isValidNode t collect t
				pendingTapes = #()
				if tapes.count > 0 do
				(
					isDeletingTapes = true
					try (delete tapes) catch (format "MaxStack_GridTool: could not delete tape(s): %\n" (getCurrentException()))
					isDeletingTapes = false
				)
				refreshList()
			)
		)

		fn onSceneChanged =
		(
			activeGrid = undefined
			viewsSaved = false
			savedViewTypes = #()
			savedSelection = #()
			refreshList selectNode:undefined
		)

		-- Keep the tape names in sync with their grid
		fn onNameChanged ev nd =
		(
			local needRefresh = false
			for h in nd do
			(
				local obj = GetAnimByHandle h
				if isValidNode obj and classOf obj == grid do
				(
					needRefresh = true
					if isGridTape obj.parent do
					(
						obj.parent.name = obj.name + "_Tape"
						if isValidNode obj.parent.target do obj.parent.target.name = obj.name + "_Tape.Target"
					)
				)
			)
			if needRefresh do refreshList()
		)

		-- --- 3. CREATE ---
		on btn_create pressed do
		(
			-- 1. Let the user draw a tape (snaps on, right-click to finish)
			clearSelection()
			snapMode.active = true
			createdNodes = #()
			startObjectCreation tape returnNewNodes:true newNodeCallback:collectNode
			max select none

			local userTapes = for n in createdNodes where isGridTape n and isValidNode n.target collect n
			if userTapes.count == 0 then
			(
				-- Creation cancelled: remove any leftover node
				for n in createdNodes where isValidNode n do delete n
			)
			else undo "Create Grid" on
			(
				local pA = userTapes[1].pos
				local pB = userTapes[1].target.pos
				pB.z = pA.z  -- flatten the tape on Z

				-- 2. Build the grid's own tape, parent the grid, then aim the
				--    target so the grid inherits the tape's orientation
				local t = Tape pos:pA target:(targetObject pos:[pA.x + 50, pA.y, pA.z])
				local g = grid pos:pA width:100 length:100
				g.parent = t
				t.target.pos = pB
				t.name = g.name + "_Tape"
				t.target.name = g.name + "_Tape.Target"

				-- Put the new nodes on the current layer (not layer "0")
				local curLayer = LayerManager.current
				for n in #(t, t.target, g) do curLayer.addNode n

				-- 3. Remove the tape(s) drawn by the user
				for n in createdNodes where isValidNode n do delete n

				select g
				refreshList selectNode:g
			)
			createdNodes = #()
		)

		-- --- 4. SET SELECTED GRID ---
		on btn_set pressed do
		(
			local g = getSelectedGrid()
			if g == undefined then messageBox "Please select a grid in the list." title:"MaxStack Error"
			else
			(
				-- 1. Remember the current selection, then activate the grid
				savedSelection = for o in selection collect o
				clearSelection()
				select g
				if selection.count != 1 do
				(
					-- Grid inside a closed group
					max group open recursively
					select g
				)
				max activate grid object

				-- 2. Switch views to grid views
				local prevView = viewport.activeViewport
				if chk_allViews.checked then
				(
					if not viewsSaved do
					(
						savedViewTypes = for i = 1 to viewport.numViews collect (viewport.getType index:i)
						viewsSaved = true
					)
					for i = 1 to viewport.numViews do
					(
						local actionId = case (viewport.getType index:i) of
						(
							#view_top:    "40315"  -- Views: Grid Top
							#view_front:  "40316"  -- Views: Grid Front
							#view_back:   "40317"  -- Views: Grid Back
							#view_bottom: "40318"  -- Views: Grid Bottom
							#view_left:   "40319"  -- Views: Grid Left
							#view_right:  "40320"  -- Views: Grid Right
							default: undefined
						)
						if actionId != undefined do
						(
							viewport.activeViewportEx i
							actionMan.executeAction 0 actionId
						)
					)
				)
				else
				(
					for i = 1 to viewport.numViews where (viewport.getType index:i) == #view_top do
					(
						viewport.activeViewportEx i
						actionMan.executeAction 0 "40315"  -- Views: Grid Top
					)
				)
				viewport.activeViewport = prevView

				-- 3. Work in grid coordinates and restore the previous selection
				activeGrid = g
				toolMode.coordsys #grid
				clearSelection()
				for o in savedSelection where isValidNode o do selectMore o
			)
		)

		-- --- 5. RESET TO HOME GRID ---
		on btn_reset pressed do
		(
			max activate home grid
			local prevView = viewport.activeViewport
			if viewsSaved then
			(
				-- Restore the views switched by "Update all views"
				for i = 1 to (amin viewport.numViews savedViewTypes.count) where (viewport.getType index:i) == #view_grid do
				(
					viewport.activeViewportEx i
					viewport.setType savedViewTypes[i]
				)
				viewsSaved = false
				savedViewTypes = #()
			)
			else
			(
				for i = 1 to viewport.numViews where (viewport.getType index:i) == #view_grid do
				(
					viewport.activeViewportEx i
					viewport.setType #view_top
				)
			)
			viewport.activeViewport = prevView
			toolMode.coordsys #view
			activeGrid = undefined
		)

		-- --- 6. ROTATE OBJECTS TO THE ACTIVE GRID ---
		on btn_rotate pressed do
		(
			if not isValidNode activeGrid then messageBox "No active grid. Use \"Set selected\" first." title:"MaxStack Error"
			else
			(
				-- Only top-level objects of the selection: children follow their parent
				local sel = for o in selection where classOf o != grid collect o
				local roots = for o in sel where findItem sel o.parent == 0 collect o
				if roots.count == 0 then messageBox "Please select the objects to rotate." title:"MaxStack Error"
				else undo "Rotate to Grid" on
				(
					local gridAngle = activeGrid.transform.rotation as eulerAngles
					for o in roots do
					(
						local a = o.transform.rotation as eulerAngles
						o.rotation.controller.value = (eulerAngles a.x a.y gridAngle.z)
					)
				)
			)
		)

		-- --- 7. LIST ---
		on lbx_grids selected idx do
		(
			local g = getSelectedGrid()
			if g != undefined do
			(
				clearSelection()
				select g
			)
		)

		-- --- 8. OPEN / CLOSE ---
		on MaxStack_GridToolRollout open do
		(
			refreshList()
			callbacks.removeScripts id:#MaxStack_GridTool
			callbacks.addScript #selectionSetChanged "MaxStack_GridToolRollout.onSelectionChanged()" id:#MaxStack_GridTool
			callbacks.addScript #nodePreDelete "MaxStack_GridToolRollout.onPreDelete()" id:#MaxStack_GridTool
			callbacks.addScript #nodePostDelete "MaxStack_GridToolRollout.onPostDelete()" id:#MaxStack_GridTool
			callbacks.addScript #filePostOpen "MaxStack_GridToolRollout.onSceneChanged()" id:#MaxStack_GridTool
			callbacks.addScript #systemPostNew "MaxStack_GridToolRollout.onSceneChanged()" id:#MaxStack_GridTool
			callbacks.addScript #systemPostReset "MaxStack_GridToolRollout.onSceneChanged()" id:#MaxStack_GridTool
			renameCallback = NodeEventCallback mouseUp:true delay:1000 nameChanged:onNameChanged
		)

		on MaxStack_GridToolRollout close do
		(
			callbacks.removeScripts id:#MaxStack_GridTool
			renameCallback = undefined
			gc light:true
		)
	)

	CreateDialog MaxStack_GridToolRollout
)
