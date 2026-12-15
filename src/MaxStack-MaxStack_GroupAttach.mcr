/*
================================================================================
Script Name: MaxStack_GroupAttach
Category: MaxStack
Description: Attaches the selected objects to the main group of the selection
             (its outermost group). Select the group and the objects to add,
             then run the tool. If the selection touches several groups, a
             list asks which one to use. An object that belongs to another
             (open) group is detached from it first. Each object is checked
             after the attach, and any object that could not be added is
             reported.
================================================================================
*/

macroScript MaxStack_GroupAttach
    category:"MaxStack"
    tooltip:"Attach to Group : Attach the selected objects to the selected group"
    buttonText:"Attach to Group"
    iconName:"MaxStack/GroupAttach"
(
	-- --- 1. HELPERS ---
	-- Outermost group containing the node (the node itself if it is a top group head)
	fn getMainGroup n =
	(
		local result = if isGroupHead n then n else undefined
		local p = n.parent
		while p != undefined do
		(
			if isGroupHead p do result = p
			p = p.parent
		)
		result
	)

	-- True if the node sits anywhere below the group head
	fn isInsideGroup n groupHead =
	(
		local p = n.parent
		while p != undefined and p != groupHead do p = p.parent
		p == groupHead
	)

	-- Modal list to pick one group among several.
	-- Rollout locals are reset when it opens, so the list and the answer
	-- go through a global: #(groups, chosen group)
	global MaxStack_GroupAttach_Pick

	rollout MaxStack_GroupAttachChoice "Attach to Group" width:260 height:200
	(
		label lbl_info "The selection contains several groups.\nAttach the objects to:" align:#left height:30
		listBox lbx_groups "" height:8
		button btn_ok "OK" width:80 across:2
		button btn_cancel "Cancel" width:80

		on MaxStack_GroupAttachChoice open do
		(
			local groups = MaxStack_GroupAttach_Pick[1]
			lbx_groups.items = for g in groups collect (g.name + "  (" + (g.children.count as string) + " objects)")
			lbx_groups.selection = 1
		)
		on lbx_groups doubleClicked idx do
		(
			MaxStack_GroupAttach_Pick[2] = MaxStack_GroupAttach_Pick[1][idx]
			DestroyDialog MaxStack_GroupAttachChoice
		)
		on btn_ok pressed do
		(
			if lbx_groups.selection > 0 do MaxStack_GroupAttach_Pick[2] = MaxStack_GroupAttach_Pick[1][lbx_groups.selection]
			DestroyDialog MaxStack_GroupAttachChoice
		)
		on btn_cancel pressed do DestroyDialog MaxStack_GroupAttachChoice
	)

	fn pickGroup groups =
	(
		MaxStack_GroupAttach_Pick = #(groups, undefined)
		CreateDialog MaxStack_GroupAttachChoice modal:true
		local chosen = MaxStack_GroupAttach_Pick[2]
		MaxStack_GroupAttach_Pick = undefined
		chosen
	)

	-- --- 2. FIND THE TARGET GROUP ---
	local sel = selection as array
	fn isTopLevel n sel = n.parent == undefined or findItem sel n.parent == 0

	-- 2a. Groups selected as a whole (their head is selected) come first, so an
	--     object picked inside another open group does not count as a target
	local candidates = #()
	for n in sel where isGroupHead n and isTopLevel n sel do appendIfUnique candidates (getMainGroup n)

	-- 2b. Otherwise, the main group of any selected object
	if candidates.count == 0 do for n in sel do
	(
		local g = getMainGroup n
		if g != undefined do appendIfUnique candidates g
	)

	local target = case candidates.count of
	(
		0: undefined
		1: candidates[1]
		default: pickGroup candidates
	)

	if candidates.count == 0 then
		messageBox "No group in the selection.\nSelect the group and the objects to attach to it." title:"MaxStack Error"
	else if target != undefined do
	(
		-- --- 3. OBJECTS TO ATTACH ---
		-- Top-level objects of the selection, minus the target group and its content
		local toAttach = for n in sel where n != target \
			and isTopLevel n sel \
			and not isInsideGroup n target collect n

		if toAttach.count == 0 then
			messageBox ("Nothing to attach: every selected object is already in \"" + target.name + "\".") title:"MaxStack Error"
		else
		(
			-- --- 4. DETACH FROM ANY OTHER GROUP, ATTACH ONE BY ONE, THEN CHECK ---
			local failed = #()
			undo "Attach to Group" on
			(
				for n in toAttach do
				(
					local err = undefined

					-- An object inside another (open) group must leave it first
					if isGroupMember n do
					(
						try (detachNodesFromGroup #(n)) catch (err = "detach failed: " + getCurrentException())
						if err == undefined and isValidNode n and isGroupMember n do
							err = "could not be detached from its group \"" + n.parent.name + "\""
					)

					if err == undefined do
						try (attachNodesToGroup #(n) target) catch (err = getCurrentException())

					if err == undefined and not (isValidNode n and isGroupMember n and isInsideGroup n target) do
						err = "not in the group after the attach"
					if err != undefined do append failed (n.name + ": " + err)
				)
			)

			if failed.count > 0 then
			(
				local msg = "Could not attach " + (failed.count as string) + " of " + (toAttach.count as string) \
					+ " object(s) to \"" + target.name + "\":\n"
				for f in failed do msg += "\n- " + f
				messageBox msg title:"MaxStack Error"
			)
			else
				format "MaxStack_GroupAttach: % object(s) attached to \"%\"\n" toAttach.count target.name
		)
	)
)
