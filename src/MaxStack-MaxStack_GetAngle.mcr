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
             current selection is remembered and cleared, then an
             interactive 3-click tool starts so the angle can be drawn
             directly in the viewport; it stops automatically as soon as
             the third point is placed, and the original selection is
             restored afterward. A rollout then shows the resulting
             angle, and flags the degenerate case where the 3 points are
             aligned (collinear): any 3 points trivially define a plane,
             but collinear points make the angle meaningless (0 or 180
             degrees), so that's what's actually worth checking.
================================================================================
*/

macroScript MaxStack_GetAngle
    category:"MaxStack"
    tooltip:"Get the angle defined by a 2-segment spline or 3 picked points"
    buttonText:"Get Angle"
(
    global GetAngle_Rollout
    global GetAngle_DrawnLine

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
    rollout GetAngle_Rollout "Get Angle" width:220 height:100
    (
        label lbl_angle "Angle: --" align:#center height:24
        label lbl_plane "" align:#center height:56

        fn showResult p1 p2 p3 =
        (
            local data = computeAngleData p1 p2 p3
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
    )

    -- ------------------------------------------------------
    -- Interactive 3-click drawing tool, used when there's nothing
    -- usable to measure from in the current selection
    -- ------------------------------------------------------
    tool GetAngleTool
    (
        on mousePoint click do
        (
            if click == 1 then
            (
                -- First point: start a new line, and add a second
                -- "rubber" knot right away so segment 1 can preview
                GetAngle_DrawnLine = Line pos:[0,0,0] wirecolor:(color 255 160 0)
                addNewSpline GetAngle_DrawnLine
                addKnot GetAngle_DrawnLine 1 #corner #line worldPoint
                addKnot GetAngle_DrawnLine 1 #corner #line worldPoint
                updateShape GetAngle_DrawnLine
            )
            else if click == 2 then
            (
                -- Second point: lock segment 1, add a third "rubber"
                -- knot so segment 2 (the angle itself) can preview
                setKnotPoint GetAngle_DrawnLine 1 (numKnots GetAngle_DrawnLine 1) worldPoint
                addKnot GetAngle_DrawnLine 1 #corner #line worldPoint
                updateShape GetAngle_DrawnLine
            )
            else if click == 3 then
            (
                -- Third point: lock segment 2 and stop, the angle is defined
                setKnotPoint GetAngle_DrawnLine 1 (numKnots GetAngle_DrawnLine 1) worldPoint
                updateShape GetAngle_DrawnLine
                #stop
            )
        )

        on mouseMove click do
        (
            -- Preview: drag the last placed knot to follow the mouse
            if click > 0 and GetAngle_DrawnLine != undefined do
            (
                setKnotPoint GetAngle_DrawnLine 1 (numKnots GetAngle_DrawnLine 1) worldPoint
                updateShape GetAngle_DrawnLine
            )
        )
    )

    -- ------------------------------------------------------
    -- Main logic
    -- ------------------------------------------------------
    local sel = selection as array
    local points = undefined

    if sel.count == 1 and isValidAngleSpline sel[1] then
    (
        -- Case 1: a valid 2-segment spline is already selected
        points = getSplineAnglePoints sel[1]
    )
    else if sel.count == 1 and superclassof sel[1] == shape then
    (
        -- Case 2: a spline is selected, but not a valid 2-segment one
        local nSplines = try ((numSplines sel[1]) as string) catch ("?")
        local nKnots   = try ((numKnots sel[1] 1) as string) catch ("?")
        local closedTxt = try (if (isClosed sel[1] 1) then "closed" else "open") catch ("unknown")

        messageBox (
            "The selected spline doesn't work for Get Angle.\n" +
            "It needs to be a single OPEN spline with exactly 2 segments (3 points).\n\n" +
            "Found: " + nSplines + " spline(s), " + closedTxt + ", " + nKnots + " point(s)."
            ) title:"MaxStack Error"
    )
    else
    (
        -- Case 3: nothing, a non-spline object, or several objects are
        -- selected -- remember it, clear it, and draw the angle instead
        local savedSelection = sel
        GetAngle_DrawnLine = undefined

        clearSelection()
        startTool GetAngleTool

        if GetAngle_DrawnLine != undefined and isValidNode GetAngle_DrawnLine then
        (
            if isValidAngleSpline GetAngle_DrawnLine then
                points = getSplineAnglePoints GetAngle_DrawnLine
            else
                -- Cancelled (Esc/right-click) before the 3rd point: clean up
                delete GetAngle_DrawnLine
        )

        if savedSelection.count > 0 then select savedSelection else clearSelection()
    )

    if points != undefined then
    (
        try(destroyDialog GetAngle_Rollout)catch()
        createDialog GetAngle_Rollout
        GetAngle_Rollout.showResult points[1] points[2] points[3]
    )
)
