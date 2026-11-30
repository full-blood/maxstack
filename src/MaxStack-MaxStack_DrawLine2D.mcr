/*
================================================================================
Script Name: MaxStack_DrawLine2D
Category: MaxStack
Description: Draws a precise 2D line, segment by segment. Click the first
             point in a viewport, then enter a length and choose an angle
             (90, 60, 45, 30 or a custom value) and a direction arrow.
             Diagonal arrows apply the angle, measured from the horizontal
             axis; straight arrows ignore it. A yellow arrow previews the
             next segment in the viewport. Each new segment starts at the
             end of the previous one. Front, Back, Left, Right, Top and
             Bottom views draw in the view plane; all other views draw
             parallel to the world XY plane.
================================================================================
*/

macroScript MaxStack_DrawLine2D
    category:"MaxStack"
    tooltip:"Draw a 2D line using exact lengths, angles and direction arrows"
    buttonText:"Draw Line 2D"
(
    global MaxStackDraw2D_Rollout
    global MaxStackDraw2D_Tool
    global MaxStackDraw2D_Redraw

    -- 1. Clean up any previous instance before redefining its callback
    try(destroyDialog MaxStackDraw2D_Rollout)catch()
    try(unregisterRedrawViewsCallback MaxStackDraw2D_Redraw)catch()

    -- 2. Viewport preview. Window coordinates keep the arrowhead the same
    -- size on screen at every zoom level.
    fn MaxStackDraw2D_Redraw =
    (
        try
        (
            local ro = MaxStackDraw2D_Rollout
            if ro != undefined and ro.startPoint != undefined do
            (
                local fromPos = ro.getCurrentPoint()
                local toPos = ro.getNextPoint()

                gw.setTransform (matrix3 1)
                local a = gw.wTransPoint fromPos
                local b = gw.wTransPoint toPos
                a.z = 0
                b.z = 0

                local previewColor = color 255 220 0
                gw.setColor #line previewColor
                gw.wMarker a #circle color:previewColor
                gw.wPolyline #(a, b) false

                local delta = b - a
                if (length delta) > 1.0 do
                (
                    local d = normalize delta
                    local side = [-d.y, d.x, 0]
                    local headSize = amin 14.0 ((length delta) * 0.5)
                    local headBase = b - d * headSize
                    local head1 = headBase + side * (headSize * 0.5)
                    local head2 = headBase - side * (headSize * 0.5)
                    gw.wPolyline #(b, head1, head2) true
                )

                gw.wText (b + [10, 10, 0]) (units.formatValue ro.spn_length.value) color:previewColor
                gw.enlargeUpdateRect #whole
                gw.updateScreen()
            )
        )
        catch()
    )

    -- 3. First-point picker
    tool MaxStackDraw2D_Tool
    (
        on mousePoint click do
        (
            if click == 1 do
            (
                MaxStackDraw2D_Rollout.setStartPoint worldPoint
                #stop
            )
        )
    )

    -- 4. Interface and drawing logic
    rollout MaxStackDraw2D_Rollout "Draw Line 2D" width:220 height:372
    (
        local startPoint = undefined
        local lineObj = undefined
        local axisH = [1, 0, 0]
        local axisV = [0, 1, 0]
        local isPicking = false
        -- 1 = up-left,   2 = up,   3 = up-right, 4 = left,
        -- 5 = right, 6 = down-left, 7 = down, 8 = down-right
        local directionId = 3

        button btn_pick "Pick Start Point" pos:[10, 10] width:200 height:26 tooltip:"Start a new line; the current line is kept"

        label lbl_length "Length:" pos:[10, 49] width:60
        spinner spn_length "" pos:[75, 47] width:135 type:#worldunits range:[0.001, 1000000, 100]

        label lbl_angle "Angle:" pos:[10, 79] width:60
        spinner spn_angle "" pos:[75, 77] width:135 type:#float range:[0, 90, 90] scale:1
        checkbutton chk_90 "90" pos:[10, 102] width:47 height:24
        checkbutton chk_60 "60" pos:[61, 102] width:47 height:24
        checkbutton chk_45 "45" pos:[112, 102] width:47 height:24
        checkbutton chk_30 "30" pos:[163, 102] width:47 height:24

        -- Arrow characters are assigned on open, keeping this file ASCII
        checkbutton chk_ul "UL" pos:[53, 136] width:36 height:30 tooltip:"Up-left, using the angle"
        checkbutton chk_u "U" pos:[92, 136] width:36 height:30 tooltip:"Straight up"
        checkbutton chk_ur "UR" pos:[131, 136] width:36 height:30 tooltip:"Up-right, using the angle"
        checkbutton chk_l "L" pos:[53, 169] width:36 height:30 tooltip:"Straight left"
        checkbutton chk_r "R" pos:[131, 169] width:36 height:30 tooltip:"Straight right"
        checkbutton chk_dl "DL" pos:[53, 202] width:36 height:30 tooltip:"Down-left, using the angle"
        checkbutton chk_d "D" pos:[92, 202] width:36 height:30 tooltip:"Straight down"
        checkbutton chk_dr "DR" pos:[131, 202] width:36 height:30 tooltip:"Down-right, using the angle"

        label lbl_status "" pos:[10, 240] width:200 height:18

        button btn_add "Add Segment" pos:[10, 262] width:200 height:30
        button btn_remove "Remove Last" pos:[10, 298] width:98 height:26
        button btn_close "Close Shape" pos:[112, 298] width:98 height:26
        button btn_finish "Finish" pos:[10, 332] width:200 height:28 tooltip:"Select the line and close this window"

        -- Modifiers or a conversion can make the line unsafe to edit
        fn isEditableLine =
        (
            local ok = false
            try
            (
                if isValidNode lineObj and lineObj.modifiers.count == 0 and \
                   (classOf lineObj == Line or classOf lineObj == SplineShape) do
                (
                    ok = (numSplines lineObj) == 1 and not (isClosed lineObj 1) and (numKnots lineObj 1) >= 2
                )
            )
            catch()
            ok
        )

        -- Read the actual spline, so the end point stays correct after
        -- Ctrl+Z or after the line is moved
        fn getCurrentPoint =
        (
            if isEditableLine() then
                in coordsys world (getKnotPoint lineObj 1 (numKnots lineObj 1))
            else
                startPoint
        )

        -- Counterclockwise from the horizontal axis of the drawing plane
        fn getDirectionAngle =
        (
            local a = spn_angle.value
            case directionId of
            (
                1: (180.0 - a)
                2: 90.0
                3: a
                4: 180.0
                5: 0.0
                6: (180.0 + a)
                7: 270.0
                8: (if a == 0 then 0.0 else 360.0 - a)
            )
        )

        fn getNextPoint =
        (
            local a = getDirectionAngle()
            (getCurrentPoint()) + (axisH * (cos a) + axisV * (sin a)) * spn_length.value
        )

        fn refreshUI =
        (
            local arrows = #(chk_ul, chk_u, chk_ur, chk_l, chk_r, chk_dl, chk_d, chk_dr)
            for i = 1 to arrows.count do arrows[i].checked = (i == directionId)

            -- Straight arrows ignore the angle, so no preset is highlighted
            local usesAngle = (findItem #(1, 3, 6, 8) directionId) > 0
            local presetButtons = #(chk_90, chk_60, chk_45, chk_30)
            local presetValues = #(90.0, 60.0, 45.0, 30.0)
            for i = 1 to presetButtons.count do
                presetButtons[i].checked = usesAngle and (abs (spn_angle.value - presetValues[i])) < 0.001

            local editable = isEditableLine()
            btn_add.enabled = startPoint != undefined
            btn_remove.enabled = editable
            btn_close.enabled = editable and (numKnots lineObj 1) >= 3

            if isPicking then
                lbl_status.text = "Click the first point in a viewport"
            else if startPoint == undefined then
                lbl_status.text = "Pick a start point to begin"
            else
                lbl_status.text = "Direction: " + (formattedPrint (getDirectionAngle()) format:".2f") + " deg"

            -- A complete redraw clears the previous preview
            completeRedraw()
        )

        fn setDirection id =
        (
            directionId = id
            refreshUI()
        )

        -- Choosing an angle while a straight arrow is active switches to a
        -- diagonal arrow, so the chosen angle always takes effect
        fn useAngle =
        (
            case directionId of
            (
                2: directionId = 3
                4: directionId = 1
                5: directionId = 3
                7: directionId = 8
            )
            refreshUI()
        )

        fn setAngle val =
        (
            spn_angle.value = val
            useAngle()
        )

        fn setStartPoint pt =
        (
            -- Standard views use their own right and up axes, so the arrows
            -- match the screen. Other views use world X and Y.
            axisH = [1, 0, 0]
            axisV = [0, 1, 0]
            local flatViews = #(#view_top, #view_bottom, #view_front, #view_back, #view_left, #view_right)
            if (findItem flatViews (viewport.getType())) > 0 do
            (
                local viewTM = inverse (viewport.getTM())
                axisH = normalize viewTM.row1
                axisV = normalize viewTM.row2
            )

            lineObj = undefined
            startPoint = copy pt
        )

        fn pickStart =
        (
            if not isPicking do
            (
                -- Use snaps for the pick, then restore the user's setting
                local oldSnap = snapMode.active
                isPicking = true
                btn_pick.enabled = false
                refreshUI()
                try
                (
                    snapMode.active = true
                    startTool MaxStackDraw2D_Tool
                )
                catch
                (
                    format "MaxStack Draw Line 2D: %\n" (getCurrentException())
                )
                snapMode.active = oldSnap
                isPicking = false

                -- The window may have been closed during the pick
                try
                (
                    btn_pick.enabled = true
                    refreshUI()
                )
                catch()
            )
        )

        fn addSegment =
        (
            if startPoint == undefined then
            (
                messageBox "Please pick a start point first." title:"MaxStack Error"
            )
            else if isValidNode lineObj and not (isEditableLine()) then
            (
                messageBox "The current line can no longer be edited by this tool.\nPick a new start point to continue." title:"MaxStack Error"
            )
            else
            (
                local fromPos = getCurrentPoint()
                local toPos = getNextPoint()

                undo "Draw Line 2D: Add Segment" on
                (
                    if isValidNode lineObj then
                    (
                        in coordsys world (addKnot lineObj 1 #corner #line toPos)
                        updateShape lineObj
                    )
                    else
                    (
                        lineObj = Line name:(uniqueName "Line2D_")
                        lineObj.wirecolor = color 255 160 0
                        addNewSpline lineObj
                        in coordsys world
                        (
                            addKnot lineObj 1 #corner #line fromPos
                            addKnot lineObj 1 #corner #line toPos
                        )
                        updateShape lineObj
                        lineObj.pivot = fromPos
                    )
                )
                refreshUI()
            )
        )

        fn removeLast =
        (
            if isEditableLine() do
            (
                undo "Draw Line 2D: Remove Segment" on
                (
                    if (numKnots lineObj 1) == 2 then
                    (
                        -- Keep the first point, even if the line was moved
                        startPoint = in coordsys world (getKnotPoint lineObj 1 1)
                        delete lineObj
                        lineObj = undefined
                    )
                    else
                    (
                        deleteKnot lineObj 1 (numKnots lineObj 1)
                        updateShape lineObj
                    )
                )
            )
            refreshUI()
        )

        fn closeShape =
        (
            if isEditableLine() do
            (
                local n = numKnots lineObj 1
                local firstPos = in coordsys world (getKnotPoint lineObj 1 1)
                local lastPos = in coordsys world (getKnotPoint lineObj 1 n)
                local lastOnFirst = (distance firstPos lastPos) < 0.001

                if n < 3 or (lastOnFirst and n < 4) then
                (
                    messageBox "At least 3 different points are needed to close the shape." title:"MaxStack Info"
                )
                else
                (
                    undo "Draw Line 2D: Close Shape" on
                    (
                        -- Avoid two knots at the same position
                        if lastOnFirst do deleteKnot lineObj 1 n
                        close lineObj 1
                        updateShape lineObj
                    )
                    select lineObj
                    lineObj = undefined
                    startPoint = undefined
                )
            )
            refreshUI()
        )

        on btn_pick pressed do pickStart()

        on spn_length changed val do refreshUI()
        on spn_angle changed val do useAngle()

        on chk_90 changed state do setAngle 90.0
        on chk_60 changed state do setAngle 60.0
        on chk_45 changed state do setAngle 45.0
        on chk_30 changed state do setAngle 30.0

        on chk_ul changed state do setDirection 1
        on chk_u changed state do setDirection 2
        on chk_ur changed state do setDirection 3
        on chk_l changed state do setDirection 4
        on chk_r changed state do setDirection 5
        on chk_dl changed state do setDirection 6
        on chk_d changed state do setDirection 7
        on chk_dr changed state do setDirection 8

        on btn_add pressed do addSegment()
        on btn_remove pressed do removeLast()
        on btn_close pressed do closeShape()

        on btn_finish pressed do
        (
            if isValidNode lineObj do select lineObj
            destroyDialog MaxStackDraw2D_Rollout
        )

        on MaxStackDraw2D_Rollout open do
        (
            local arrows = #(chk_ul, chk_u, chk_ur, chk_l, chk_r, chk_dl, chk_d, chk_dr)
            local codes = #(8598, 8593, 8599, 8592, 8594, 8601, 8595, 8600)
            for i = 1 to arrows.count do arrows[i].text = bit.intAsChar codes[i]

            registerRedrawViewsCallback MaxStackDraw2D_Redraw
            refreshUI()
        )

        on MaxStackDraw2D_Rollout close do
        (
            unregisterRedrawViewsCallback MaxStackDraw2D_Redraw
            startPoint = undefined
            if isPicking do stopTool MaxStackDraw2D_Tool
            completeRedraw()
        )
    )

    -- 5. Open the window and immediately ask for the first point
    createDialog MaxStackDraw2D_Rollout
    MaxStackDraw2D_Rollout.pickStart()
)
