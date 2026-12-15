/*
================================================================================
Script Name: MaxStack_Mirror
Category: MaxStack
Description: Mirrors the selection around the center of a picked object. Pick
             the reference object: the standard Mirror dialog then opens with
             the center of that object's bounding box as transform center. The
             mirror axes follow the view the object was picked in: the active
             grid's axes in a grid view, the world axes in any other view (Top,
             Front, Perspective...). The coordinate system and transform center
             are restored afterwards.
================================================================================
*/

macroScript MaxStack_Mirror
    category:"MaxStack"
    tooltip:"Mirror : Mirror the selection around the center of a picked object"
    buttonText:"Mirror"
    iconName:"MaxStack/Mirror"
(
	local saveCoordCenter = getCoordCenter()
	local saveCoordRef = getRefCoordSys()

	-- Center of the object's bounding box, in world space
	fn getBoundingBoxCenter obj =
	(
		local bb = nodeLocalBoundingBox obj
		(bb[1] + bb[2]) / 2
	)

	-- Mirror axes follow the active view: the active grid's axes in a grid view,
	-- the world axes in any other view (an active grid is ignored there)
	fn getMirrorFrame center =
	(
		if viewport.getType() == #view_grid and isValidNode activeGrid then
		(
			local tm = activeGrid.transform
			matrix3 (normalize tm.row1) (normalize tm.row2) (normalize tm.row3) center
		)
		else transMatrix center
	)

	-- Save current selection
	local originalSelection = selection as array

	-- Pick an object
	local pickedObj = pickObject prompt:"Pick reference object (mirror center)"

	if isValidNode pickedObj then
	(
		-- Restore previous selection
		select originalSelection

		-- 1. Temporary point at the picked object's center, aligned with the grid
		local centerPt = Point name:(uniqueName "mirror_pt_to_delete")
		centerPt.transform = getMirrorFrame (getBoundingBoxCenter pickedObj)

		-- 2. Mirror around that point
		toolMode.transformCenter()
		toolMode.coordsys centerPt
		max mirror

		-- 3. Remove the temporary point
		if isValidNode centerPt do delete centerPt
	)
	else
	(
		print "No valid object was picked."
	)

	-- Restore the transform center and reference coordinate system
	case saveCoordCenter of
	(
		#selection: toolMode.selectionCenter()
		#local: toolMode.pivotCenter()
		#system: toolMode.transformCenter()
	)
	if saveCoordRef == #hybrid then toolMode.coordsys #view
	else try (toolMode.coordsys saveCoordRef) catch (toolMode.coordsys #view)
)
