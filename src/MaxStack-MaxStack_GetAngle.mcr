/*
================================================================================
Script Name: MaxStack_GetAngle
Category: MaxStack
Description: Measures the angle defined by a 2-segment spline (3 points).
             If a valid 2-segment open spline is already selected, the
             angle is read directly from it. If a spline is selected but
             has the wrong shape (wrong segment count, closed, or more
             than one spline), an error explains what's wrong instead of
             guessing. If nothing or a non-spline object is selected, the
             current selection is remembered and cleared, then 3ds Max's
             own Line tool starts so the angle can be drawn directly in
             the viewport, with the usual click-drag rubber-band preview;
             right-click or Enter finishes it as normal, and the result
             is checked afterward (it needs to end up with exactly 2
             segments). The original selection is restored afterward
             either way. A rollout then shows the angle, live-updated
             while it's open (so dragging a knot in the viewport updates
             the reading immediately), and flags the degenerate case
             where the 3 points are aligned (collinear) -- any 3 points
             trivially define a plane, but collinear points make the
             angle meaningless (0 or 180 degrees), so that's what's
             actually worth checking. The rollout also offers Select
             Spline and Delete Spline, and a Make Plane button: if two
             of the 3 points already share a coordinate on one axis
             (e.g. the same X), it snaps the third point to match that
             axis too, cleaning up near-misses from manual clicking.
================================================================================
*/

macroScript MaxStack_GetAngle
    category:"MaxStack"
    tooltip:"Get Angle : Get the angle defined by a 2-segment spline or a drawn line"
    buttonText:"Get Angle"
    iconName:"MaxStack/GetAngle"
(
    global GetAngle_Rollout
    global GetAngle_NewNodes

    -- ------------------------------------------------------
    -- Helpers
    -- ------------------------------------------------------

    -- A "valid" angle spline is a single OPEN spline with exactly
    -- 3 points (2 segments) -- the shape this tool knows how to measure
    fn isValidAngleSpline obj =
    (
        local ok = false
        try
        (
            if (superclassof obj == shape) and ((numSplines obj) == 1) and
               (not (isClosed obj 1)) and ((numKnots obj 1) == 3) then
            (
                ok = true
            )
        )
        catch()
        ok
    )

    fn getSplineAnglePoints obj =
    (
        #(
            in coordsys world (getKnotPoint obj 1 1),
            in coordsys world (getKnotPoint obj 1 2),
            in coordsys world (getKnotPoint obj 1 3)
        )
    )

    -- Explains why a given shape isn't usable for Get Angle, for
    -- both a pre-selected bad spline and a just-drawn one
    fn splineProblemMessage obj =
    (
        local nSplines  = try ((numSplines obj) as string) catch ("?")
        local nKnots    = try ((numKnots obj 1) as string) catch ("?")
        local closedTxt = try (if (isClosed obj 1) then "closed" else "open") catch ("unknown")

        "It needs to be a single OPEN spline with exactly 2 segments (3 points).\n\n" +
        "Found: " + nSplines + " spline(s), " + closedTxt + ", " + nKnots + " point(s)."
    )

    -- Returns #(angleInDegrees, isAligned). angle comes back undefined
    -- when two of the points are coincident (no vector to measure from)
    fn computeAngleData p1 p2 p3 =
    (
        local vec1 = p1 - p2
        local vec2 = p3 - p2

        if (length vec1) < 0.001 or (length vec2) < 0.001 then
        (
            #(undefined, true)
        )
        else
        (
            local v1 = normalize vec1
            local v2 = normalize vec2
            local dotV = clamp (dot v1 v2) -1.0 1.0
            local ang = acos dotV
            local isAligned = (length (cross v1 v2)) < 0.001
            #(ang, isAligned)
        )
    )

    -- ------------------------------------------------------
    -- Result rollout
    -- ------------------------------------------------------
    rollout GetAngle_Rollout "Get Angle" width:220 height:210
    (
        label lbl_angle "Angle: --" align:#center height:24
        label lbl_plane "" align:#center height:56
        button btn_select "Select Spline" width:200 height:24
        button btn_makeplane "Make Plane" width:200 height:24 tooltip:"If two of the 3 points already share a coordinate on one axis, snaps the third point to match it too"
        button btn_delete "Delete Spline" width:200 height:24

        timer clock_update interval:150 active:false

        local measuredObj = undefined

        fn refreshAngle =
        (
            if isValidNode measuredObj and isValidAngleSpline measuredObj then
            (
                local pts = getSplineAnglePoints measuredObj
                local data = computeAngleData pts[1] pts[2] pts[3]
                local ang = data[1]
                local isAligned = data[2]

                if ang == undefined then
                (
                    lbl_angle.text = "Angle: n/a"
                    lbl_plane.text = "Two of the 3 points are coincident:\nthe angle can't be measured."
                )
                else
                (
                    lbl_angle.text = "Angle: " + (formattedPrint ang format:"3.2f") + " deg"
                    if isAligned then
                        lbl_plane.text = "Points are aligned (collinear):\nthe angle is degenerate (0 or 180 deg)."
                    else
                        lbl_plane.text = "3 points form a valid plane\nand a measurable angle."
                )
            )
            else
            (
                lbl_angle.text = "Angle: --"
                lbl_plane.text = "The spline is no longer valid\n(deleted, or no longer 2 segments)."
                clock_update.active = false
            )
        )

        fn showResult obj =
        (
            measuredObj = obj
            clock_update.active = true
            refreshAngle()
        )

        on clock_update tick do refreshAngle()

        on btn_select pressed do
        (
            if isValidNode measuredObj then
                select measuredObj
            else
                messageBox "The spline is no longer valid." title:"MaxStack Info"
        )

        on btn_makeplane pressed do
        (
            if not (isValidNode measuredObj) or not (isValidAngleSpline measuredObj) then
            (
                messageBox "The spline is no longer valid." title:"MaxStack Info"
            )
            else
            (
                local pts = getSplineAnglePoints measuredObj
                local p1 = pts[1]
                local p2 = pts[2]
                local p3 = pts[3]

                -- Tolerance scales with the size of the angle itself, so it
                -- works regardless of scene units/scale
                local maxSpan = amax (distance p1 p2) (amax (distance p2 p3) (distance p1 p3))
                local tol = amax (maxSpan * 0.02) 0.001
                local changed = false

                -- axis 1 = X, 2 = Y, 3 = Z
                for axis = 1 to 3 do
                (
                    local v1 = case axis of (1: p1.x; 2: p1.y; 3: p1.z)
                    local v2 = case axis of (1: p2.x; 2: p2.y; 3: p2.z)
                    local v3 = case axis of (1: p3.x; 2: p3.y; 3: p3.z)

                    local d12 = abs (v1 - v2)
                    local d13 = abs (v1 - v3)
                    local d23 = abs (v2 - v3)
                    local minD = amin d12 (amin d13 d23)
                    local maxD = amax d12 (amax d13 d23)

                    -- Exactly one pair is close on this axis (not all 3
                    -- already matching, and not all 3 far apart)
                    if minD < tol and maxD >= tol then
                    (
                        changed = true
                        if d12 <= d13 and d12 <= d23 then
                        (
                            -- p1/p2 aligned -> snap p3
                            local target = (v1 + v2) / 2.0
                            case axis of (1: p3.x = target; 2: p3.y = target; 3: p3.z = target)
                        )
                        else if d13 <= d12 and d13 <= d23 then
                        (
                            -- p1/p3 aligned -> snap p2
                            local target = (v1 + v3) / 2.0
                            case axis of (1: p2.x = target; 2: p2.y = target; 3: p2.z = target)
                        )
                        else
                        (
                            -- p2/p3 aligned -> snap p1
                            local target = (v2 + v3) / 2.0
                            case axis of (1: p1.x = target; 2: p1.y = target; 3: p1.z = target)
                        )
                    )
                )

                if changed then
                (
                    undo "Make Planar (Get Angle)" on
                    (
                        in coordsys world (setKnotPoint measuredObj 1 1 p1)
                        in coordsys world (setKnotPoint measuredObj 1 2 p2)
                        in coordsys world (setKnotPoint measuredObj 1 3 p3)
                        updateShape measuredObj
                    )
                    refreshAngle()
                )
                else
                (
                    messageBox "No two of the 3 points share a coordinate closely enough to snap." title:"MaxStack Info"
                )
            )
        )

        on btn_delete pressed do
        (
            if isValidNode measuredObj then
            (
                undo "Delete Get Angle spline" on delete measuredObj
                measuredObj = undefined
            )
            clock_update.active = false
            try(destroyDialog GetAngle_Rollout)catch()
        )

        on GetAngle_Rollout close do clock_update.active = false
    )

    -- Collects nodes created by startObjectCreation below (same
    -- pattern as MaxStack_Aligner's newNodeCallback:getTape)
    fn getAngleNewNode n = ( append GetAngle_NewNodes n )

    -- ------------------------------------------------------
    -- Draws the angle using 3ds Max's own Line creation tool, so the
    -- user gets the normal click-drag rubber-band preview. The native
    -- Line tool is open-ended (right-click/Enter to finish), so this
    -- doesn't force a stop at 3 points -- the caller checks the result
    -- shape afterward. Returns the new Line, or undefined if nothing
    -- was created (e.g. cancelled before a single point was placed).
    -- ------------------------------------------------------
    fn drawAngleLine =
    (
        GetAngle_NewNodes = #()

        snapMode.active = true
        startObjectCreation Line returnNewNodes:true name:"AngleLine" newNodeCallback:getAngleNewNode

        local newLine = if GetAngle_NewNodes.count > 0 then GetAngle_NewNodes[1] else undefined
        if newLine != undefined and isValidNode newLine do newLine.wirecolor = color 255 160 0
        newLine
    )

    -- ------------------------------------------------------
    -- Main logic
    -- ------------------------------------------------------
    local sel = selection as array
    local measuredObj = undefined

    if sel.count == 1 and isValidAngleSpline sel[1] then
    (
        -- Case 1: a valid 2-segment spline is already selected
        measuredObj = sel[1]
    )
    else if sel.count == 1 and superclassof sel[1] == shape then
    (
        -- Case 2: a spline is selected, but not a valid 2-segment one
        messageBox (
            "The selected spline doesn't work for Get Angle.\n" + (splineProblemMessage sel[1])
            ) title:"MaxStack Error"
    )
    else
    (
        -- Case 3: nothing, a non-spline object, or several objects are
        -- selected -- remember it, clear it, and draw the angle instead
        local savedSelection = sel

        clearSelection()
        local drawnLine = drawAngleLine()

        if drawnLine != undefined and isValidNode drawnLine then
        (
            if isValidAngleSpline drawnLine then
            (
                measuredObj = drawnLine
            )
            else
            (
                -- Drawn, but not exactly 2 segments -- keep it in the
                -- scene (it may just need a point removed/added) and
                -- explain what's needed instead of guessing or deleting it
                messageBox (
                    "The line you just drew isn't a 2-segment angle.\n" + (splineProblemMessage drawnLine) +
                    "\n\nIt's been kept in the scene so you can fix it, or delete it and try again."
                    ) title:"MaxStack Error"
            )
        )

        if savedSelection.count > 0 then select savedSelection else clearSelection()
    )

    if measuredObj != undefined then
    (
        try(destroyDialog GetAngle_Rollout)catch()
        createDialog GetAngle_Rollout
        GetAngle_Rollout.showResult measuredObj
    )
)
