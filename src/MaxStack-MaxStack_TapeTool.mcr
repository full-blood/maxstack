/*
================================================================================
Script Name: MaxStack_TapeTool
Category: MaxStack
Description: Measures with a Tape. With no tape selected, draws a new tape
             (snaps on; 2D mode keeps the target at the same Z). With a tape or
             its target selected, opens a panel showing the live length, with
             buttons to select the tape or its target, align the target on X, Y
             or Z, and delete the tape.
================================================================================
*/

macroScript MaxStack_TapeTool
    category:"MaxStack"
    tooltip:"Tape Tool : Advanced Tape Tool for measurement"
    buttonText:"Tape Tool"
    iconName:"MaxStack/TapeTool"
(
	global TapeOption_Rollout

	-- --- 1. CREATION TOOL ---
	tool TapeCreatorTool
	(
		local t, tgt
		local align2D = true  -- 2D option enabled by default

		on mousePoint click do
		(
			if click == 1 then
			(
				-- Create on first click
				t = Tape pos:worldPoint
				tgt = TargetObject pos:worldPoint
				t.target = tgt

				t.name = uniqueName "Tape"
				tgt.name = t.name + ".Target"

				-- Immediately apply 2D alignment (Z)
				if align2D then
				(
					tgt.pos.z = t.pos.z
				)
			)

			if click == 2 then
			(
				select t
				#stop
			)
		)

		on mouseMove click do
		(
			if t != undefined and tgt != undefined do
			(
				tgt.pos = worldPoint
				-- Maintain 2D alignment while moving
				if align2D then
				(
					tgt.pos.z = t.pos.z
				)
			)
		)
	)

	-- --- 2. INTERFACE ---
	rollout TapeOption_Rollout "Tape Tools" width:200 height:225
	(
		local currentTape = undefined

		group "Info"
		(
			label lbl_len "Length: ..." align:#center
		)

		group "Options"
		(
			checkbox chk_2d "2D Mode (locks Z)" checked:true align:#left
		)

		group "Selection"
		(
			button btn_sel_tape "Sel. Tape" width:80 across:2
			button btn_sel_targ "Sel. Target" width:80
		)

		group "Align Target on Axis"
		(
			button btn_x "X" width:50 across:3 toolTip:"Aligns on X and selects the Target"
			button btn_y "Y" width:50 toolTip:"Aligns on Y and selects the Target"
			button btn_z "Z" width:50 toolTip:"Aligns on Z and selects the Target"
		)

		button btn_delete "Delete Tape" width:180 height:20 toolTip:"Deletes the tape and closes the window"

		timer clock_update interval:50 active:true

		fn updateDistance =
		(
			if isValidNode currentTape and isValidNode currentTape.target then
			(
				dist = distance currentTape.pos currentTape.target.pos
				lbl_len.text = "Length: " + (units.formatValue dist)
			)
			else
			(
				lbl_len.text = "Invalid Tape"
				try(DestroyDialog TapeOption_Rollout)catch()
			)
		)

		fn setTape obj =
		(
			currentTape = obj
			updateDistance()

			-- Automatically select the Target on open
			if isValidNode currentTape.target do select currentTape.target
		)

		-- --- ACTIONS ---
		on clock_update tick do updateDistance()

		on btn_sel_tape pressed do
			if isValidNode currentTape do select currentTape

		on btn_sel_targ pressed do
			if isValidNode currentTape and isValidNode currentTape.target do select currentTape.target

		-- Delete button action
		on btn_delete pressed do
		(
			if isValidNode currentTape do
			(
				undo "Delete Tape" on delete currentTape
			)
			try(DestroyDialog TapeOption_Rollout)catch()
		)

		on btn_x pressed do
		(
			if isValidNode currentTape and isValidNode currentTape.target do
			(
				undo "Align Tape X" on
				(
					currentTape.target.pos.y = currentTape.pos.y
					currentTape.target.pos.z = currentTape.pos.z
				)
				select currentTape.target
			)
		)

		on btn_y pressed do
		(
			if isValidNode currentTape and isValidNode currentTape.target do
			(
				undo "Align Tape Y" on
				(
					currentTape.target.pos.x = currentTape.pos.x
					currentTape.target.pos.z = currentTape.pos.z
				)
				select currentTape.target
			)
		)

		on btn_z pressed do
		(
			if isValidNode currentTape and isValidNode currentTape.target do
			(
				undo "Align Tape Z" on
				(
					currentTape.target.pos.x = currentTape.pos.x
					currentTape.target.pos.y = currentTape.pos.y
				)
				select currentTape.target
			)
		)
	)

	-- --- 3. EXECUTION ---
	on execute do
	(
		local foundTape = undefined

		-- Check whether a Tape or Target is selected
		if selection.count > 0 then
		(
			local sel = selection[1]
			if (classof sel == Tape) then
				foundTape = sel
			else if (classof sel == TargetObject) then
				for o in objects where classof o == Tape do
					if o.target == sel do foundTape = o
		)

		-- If a valid Tape is found, open the interface
		if (isValidNode foundTape) and (isValidNode foundTape.target) then
		(
			try(DestroyDialog TapeOption_Rollout)catch()
			createDialog TapeOption_Rollout
			TapeOption_Rollout.setTape foundTape
		)
		else
		(
			-- Otherwise, create a new Tape
			snapMode.active = true

			startTool TapeCreatorTool

			-- After creation, open the interface if a Tape is selected
			if selection.count == 1 and classof selection[1] == Tape do
			(
				local newTape = selection[1]
				try(DestroyDialog TapeOption_Rollout)catch()
				createDialog TapeOption_Rollout
				TapeOption_Rollout.setTape newTape
			)
		)
	)
)
