/*
================================================================================
Script Name: Aligner
Category: MaxStack
Description: Two ways to align the selected objects.
             Tape: creates a temporary Tape from the current selection,
             parents the selected top-level objects to the Tape head, then
             lets you snap the target onto the head on X, Y or Z. The 2D
             option keeps the target at the same Z level while creating it.
             The H and T buttons quickly select the Tape head or target.
             Closing the tool deletes the Tape and restores the parents.
             3 points: "Source" picks 3 points on the objects (orange
             helpers S1-S3), "Target" picks the 3 points where they must go
             (blue helpers T1-T3). The helpers can be moved before "Align".
             Point 1 goes onto target 1, the 1-2 direction follows target
             1-2, and point 3 sets the plane. "Scale" also scales the objects
             by the ratio of the 1-2 distances. Snaps are on while picking;
             right-click or Esc cancels.
================================================================================
*/

macroScript MaxStack_Aligner
toolTip:"Aligner : Align the selection on a temporary tape (X, Y, Z) or by 3 points"
category:"MaxStack"
buttonText:"Aligner"
iconName:"MaxStack/Aligner"
(
try(destroydialog AlignerRollout)catch()
global tapeAlignArray = #()
fn getTape n = (
	append tapeAlignArray n
)

fn getCurrentTape = (
	if tapeAlignArray.count > 0 and isValidNode tapeAlignArray[1] then tapeAlignArray[1] else undefined
)

rollout AlignerRollout "Aligner tool" width:145 height:212 (
	-- Tape mode: objects parented to the tape and their original parents
	local tapeChildren = #()
	local tapeParents = #()

	-- 3-point mode
	local alignObjs = #()   -- objects to align, captured on "Source"
	local srcPts = #()      -- source helpers
	local tgtPts = #()      -- target helpers
	local helperSize = 10.0

	groupBox 'grpTape' "Tape" pos:[5,2] width:135 height:76
	button 'btn1' "Tape" pos:[12,20] width:45 height:20 align:#left toolTip:"Create a temporary Tape from the current selection"
	checkbox 'chkb1' "2D" pos:[62,20] width:33 height:20 align:#left checked:true toolTip:"Keep the target on the same Z level while creating the Tape"
	button 'btnSelHead' "H" pos:[97,20] width:18 height:20 align:#left toolTip:"Select Tape head"
	button 'btnSelTarget' "T" pos:[117,20] width:18 height:20 align:#left toolTip:"Select Tape target"
	button 'btn2' "X" pos:[12,48] width:25 height:20 align:#left toolTip:"Move the target X to the Tape head X"
	button 'btn3' "Y" pos:[42,48] width:25 height:20 align:#left toolTip:"Move the target Y to the Tape head Y"
	button 'btn4' "Z" pos:[72,48] width:25 height:20 align:#left toolTip:"Move the target Z to the Tape head Z"

	groupBox 'grp3pt' "3 points" pos:[5,84] width:135 height:122
	button 'btnSrc' "Source" pos:[12,102] width:58 height:20 align:#left toolTip:"Pick 3 points on the selected objects"
	button 'btnTgt' "Target" pos:[75,102] width:58 height:20 align:#left toolTip:"Pick the 3 points where the source points must go"
	checkbox 'chkScale' "Scale" pos:[12,128] width:58 height:20 align:#left checked:false toolTip:"Also scale the objects by the ratio of the 1-2 distances"
	button 'btnClear' "Clear" pos:[75,128] width:58 height:20 align:#left toolTip:"Delete the source and target points"
	button 'btnApply' "Align" pos:[12,154] width:121 height:22 align:#left toolTip:"Align the objects: source points onto target points"
	label 'lblStatus' "" pos:[12,182] width:121 height:18 align:#left

	-- --- TAPE MODE ---
	-- Put the objects back under their original parents, delete the tape
	fn releaseTape = (
		for i = 1 to tapeChildren.count do (
			local o = tapeChildren[i]
			local p = tapeParents[i]
			if isValidNode o do (
				if p != undefined and not isValidNode p do p = undefined
				try (o.parent = p) catch ()
			)
		)
		tapeChildren = #()
		tapeParents = #()
		try(delete tapeAlignArray[1])catch()
		tapeAlignArray = #()
	)

	-- --- 3-POINT MODE ---
	fn validPts pts = for p in pts where isValidNode p collect p

	fn isHelper o = (findItem srcPts o) > 0 or (findItem tgtPts o) > 0

	fn updateStatus = (
		srcPts = validPts srcPts
		tgtPts = validPts tgtPts
		alignObjs = validPts alignObjs
		lblStatus.text = "Obj " + alignObjs.count as string + " | S " + srcPts.count as string + "/3 | T " + tgtPts.count as string + "/3"
	)

	fn deletePts pts = (
		for p in pts where isValidNode p do delete p
		#()
	)

	-- Pick 3 points, a helper is created at each one; #() if cancelled
	fn pickThree prefix col = (
		snapMode.active = true
		local pts = #()
		local cancelled = false
		while not cancelled and pts.count < 3 do (
			local i = pts.count + 1
			local msg = "Pick " + prefix + " point " + i as string + " (right-click to cancel)"
			local p = undefined
			if i == 1 then p = pickPoint snap:#3D prompt:msg
			else p = pickPoint snap:#3D rubberBand:pts[i - 1].pos prompt:msg
			if classOf p != Point3 then cancelled = true
			else (
				local h = Point pos:p name:(uniqueName ("MaxStack_Align_" + prefix)) wirecolor:col \
					size:helperSize box:true cross:true centermarker:false axistripod:false
				try (h.drawontop = true) catch ()
				append pts h
			)
		)
		if cancelled then deletePts pts else pts
	)

	-- Frame: origin on point 1, X towards point 2, Z normal to the 3 points
	fn frameOf pts = (
		local p1 = pts[1].pos
		local x = pts[2].pos - p1
		if length x < 1e-5 then return undefined
		x = normalize x
		local z = cross x (pts[3].pos - p1)
		if length z < 1e-5 then return undefined
		z = normalize z
		local y = cross z x
		matrix3 x y z p1
	)

	-- Selected objects without helpers, only the top level ones
	fn topLevel nodes = (
		for o in nodes where (o.parent == undefined or (findItem nodes o.parent) == 0) collect o
	)

	on btnSrc pressed do (
		local sel = for o in selection where not isHelper o collect o
		if sel.count > 0 then alignObjs = sel
		alignObjs = validPts alignObjs
		if alignObjs.count == 0 then (
			messageBox "Select the objects to align first." title:"MaxStack"
		) else (
			-- Helper size: about 4% of the selection size
			local bbMin = alignObjs[1].min
			local bbMax = alignObjs[1].max
			for o in alignObjs do (
				bbMin = [amin bbMin.x o.min.x, amin bbMin.y o.min.y, amin bbMin.z o.min.z]
				bbMax = [amax bbMax.x o.max.x, amax bbMax.y o.max.y, amax bbMax.z o.max.z]
			)
			helperSize = amax 1.0 ((length (bbMax - bbMin)) * 0.04)

			srcPts = deletePts srcPts
			updateStatus()
			srcPts = pickThree "S" (color 255 160 0)
			updateStatus()
		)
	)

	on btnTgt pressed do (
		tgtPts = deletePts tgtPts
		updateStatus()
		tgtPts = pickThree "T" (color 0 170 255)
		updateStatus()
	)

	on btnClear pressed do (
		srcPts = deletePts srcPts
		tgtPts = deletePts tgtPts
		updateStatus()
	)

	on btnApply pressed do (
		updateStatus()
		if alignObjs.count == 0 or srcPts.count < 3 or tgtPts.count < 3 then (
			messageBox "Pick the 3 source points and the 3 target points first." title:"MaxStack"
		) else (
			local S = frameOf srcPts
			local T = frameOf tgtPts
			if S == undefined or T == undefined then (
				messageBox "The 3 points must not be on one line." title:"MaxStack"
			) else (
				local k = 1.0
				if chkScale.checked do (
					k = (distance tgtPts[1].pos tgtPts[2].pos) / (distance srcPts[1].pos srcPts[2].pos)
				)
				local M = (inverse S) * (scaleMatrix [k, k, k]) * T
				undo "Aligner 3 points" on (
					for o in (topLevel alignObjs) do o.transform = o.transform * M
					srcPts = deletePts srcPts
					tgtPts = deletePts tgtPts
				)
				select alignObjs
				updateStatus()
			)
		)
	)

	-- create a tape
	on btn1 pressed do (
		try(
		releaseTape()

		local sel = getCurrentSelection()
		local gr_parent = for i in sel where (i.parent == undefined) or ((findItem sel i.parent) == 0) collect i

		snapMode.active = true
		startObjectCreation tape returnNewNodes:true name:"ok" newNodeCallback:getTape
		if chkb1.checked  == true then (
			tapeAlignArray[1].target.pos.z = tapeAlignArray[1].pos.z
		)
		for o in gr_parent do (
			append tapeChildren o
			append tapeParents o.parent
			o.parent = tapeAlignArray[1]
		)
	)catch()
	)
	on btnSelHead pressed do (
		local currentTape = getCurrentTape()
		if currentTape != undefined do select currentTape
	)
	on btnSelTarget pressed do (
		local currentTape = getCurrentTape()
		if currentTape != undefined and isValidNode currentTape.target do select currentTape.target
	)
	on btn2 pressed do with undo label:"Align X" on ( ---------- align x
		local currentTape = getCurrentTape()
		if currentTape != undefined and isValidNode currentTape.target do currentTape.target.pos.x = currentTape.pos.x
	)
	on btn3 pressed do with undo label:"Align Y" on ( ---------- align Y
		local currentTape = getCurrentTape()
		if currentTape != undefined and isValidNode currentTape.target do currentTape.target.pos.y = currentTape.pos.y
	)
	on btn4 pressed do with undo label:"Align Z" on ( ---------- align Z
		local currentTape = getCurrentTape()
		if currentTape != undefined and isValidNode currentTape.target do currentTape.target.pos.z = currentTape.pos.z
	)

	on AlignerRollout open do updateStatus()

	on AlignerRollout close do (
		releaseTape()
		deletePts srcPts
		deletePts tgtPts
	)
)

CreateDialog AlignerRollout
)
