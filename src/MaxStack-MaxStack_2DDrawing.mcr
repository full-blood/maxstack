/*
================================================================================
Script Name: MaxStack_2DDrawing
Category: MaxStack
Description: Draws and edits precise 2D lines from one window. To draw, click
             the first point, then enter a length and choose an angle (90,
             60, 45, 30 or a custom value) and a direction arrow. A yellow
             arrow previews the next segment in the viewport. From Vertex
             resumes drawing at the selected vertex: an end vertex continues
             its line, any other vertex starts a new line. Icon buttons edit
             existing curves. Join extends or trims the closest ends
             of two open curves to their Top view intersection and welds
             them; it also joins two segments selected on the same curve,
             removing the segments between them or closing the curve,
             depending on where they meet. Flatten moves every point of a curve to the Z height of
             its first point. Offset Segment moves the selected straight
             segment parallel to itself and keeps it connected: straight
             neighbors are extended or trimmed, while aligned or curved
             neighbors are connected with a perpendicular segment. With Copy
             checked, the original is kept and the offset segment becomes a
             separate object.
================================================================================
*/

macroScript MaxStack_2DDrawing
    category:"MaxStack"
    tooltip:"Draw 2D lines, join curves, flatten curves and offset segments"
    buttonText:"2D Drawing"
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

    -- 4. Curve tools, used by the icon buttons

    -- ------------------------------------------------------
    -- Curve pieces
    -- A piece is #(isLine, p0, p1, p2, p3): a cubic Bezier segment in XY,
    -- relative to a local origin to limit floating-point errors.
    -- ------------------------------------------------------
    fn cross2D v w = (v.x * w.y - v.y * w.x)

    fn makeLinePiece p0 p3 =
    (
        #(true, p0, p0 + (p3 - p0) / 3.0, p0 + (p3 - p0) * (2.0 / 3.0), p3)
    )

    fn makePiece p0 p1 p2 p3 forceLine =
    (
        local straight = forceLine
        local chord = p3 - p0
        local chordLen = length chord

        -- A "curve" segment between corner knots can still be straight
        if not straight and chordLen > 0.001 do
        (
            local u = chord / chordLen
            local flatTol = chordLen * 0.00001
            local d1 = dot (p1 - p0) u
            local d2 = dot (p2 - p0) u
            straight = (abs (cross2D u (p1 - p0))) < flatTol and \
                       (abs (cross2D u (p2 - p0))) < flatTol and \
                       d1 >= -flatTol and d2 >= d1 - flatTol and d2 <= chordLen + flatTol
        )

        if straight then makeLinePiece p0 p3 else #(false, p0, p1, p2, p3)
    )

    fn evalPiece pc t =
    (
        local m = 1.0 - t
        pc[2] * (m * m * m) + pc[3] * (3.0 * m * m * t) + pc[4] * (3.0 * m * t * t) + pc[5] * (t * t * t)
    )

    fn derivePiece pc t =
    (
        local m = 1.0 - t
        ((pc[3] - pc[2]) * (m * m) + (pc[4] - pc[3]) * (2.0 * m * t) + (pc[5] - pc[4]) * (t * t)) * 3.0
    )

    -- Part of a piece from its start to parameter t (de Casteljau)
    fn trimPiece pc t =
    (
        local q0 = pc[2] + (pc[3] - pc[2]) * t
        local q1 = pc[3] + (pc[4] - pc[3]) * t
        local q2 = pc[4] + (pc[5] - pc[4]) * t
        local r0 = q0 + (q1 - q0) * t
        local r1 = q1 + (q2 - q1) * t
        #(pc[1], pc[2], q0, r0, r0 + (r1 - r0) * t)
    )

    fn reversePieces pcs =
    (
        for i = pcs.count to 1 by -1 collect
            #(pcs[i][1], pcs[i][5], pcs[i][4], pcs[i][3], pcs[i][2])
    )

    -- Direction in which the end of the curve is extended
    fn getEndDirection pcs =
    (
        local pc = pcs[pcs.count]
        local d = pc[5] - pc[4]
        if (length d) < 0.001 do d = pc[5] - pc[3]
        if (length d) < 0.001 do d = pc[5] - pc[2]
        normalize d
    )

    -- ------------------------------------------------------
    -- Reading the scene
    -- ------------------------------------------------------
    fn isUsableShape obj =
    (
        isValidNode obj and superClassOf obj == Shape and canConvertTo obj SplineShape
    )

    fn isEditableSpline obj =
    (
        isValidNode obj and obj.modifiers.count == 0 and \
        (classOf obj == Line or classOf obj == SplineShape)
    )

    -- Each result is #(isClosed, knots, inVecs, outVecs, segmentTypes).
    -- A temporary copy is read, so parametric shapes work and the original
    -- objects stay untouched.
    fn readSplines obj =
    (
        local found = #()
        local tmp = undefined
        with undo off
        (
            try
            (
                tmp = copy obj
                convertToSplineShape tmp
                in coordsys world
                (
                    for s = 1 to (numSplines tmp) do
                    (
                        local n = numKnots tmp s
                        local closedSpline = isClosed tmp s
                        append found #(
                            closedSpline,
                            (for k = 1 to n collect (getKnotPoint tmp s k)),
                            (for k = 1 to n collect (getInVec tmp s k)),
                            (for k = 1 to n collect (getOutVec tmp s k)),
                            (for k = 1 to (n - 1) collect (getSegmentType tmp s k))
                        )
                    )
                )
            )
            catch
            (
                found = #()
                format "MaxStack 2D Drawing: %\n" (getCurrentException())
            )
            if isValidNode tmp do delete tmp
        )
        found
    )

    fn splineToPieces data origin =
    (
        local pts = data[2]
        local pcs = #()
        for k = 1 to pts.count - 1 do
        (
            local p0 = pts[k] - origin
            local p1 = data[4][k] - origin
            local p2 = data[3][k + 1] - origin
            local p3 = pts[k + 1] - origin
            p0.z = 0; p1.z = 0; p2.z = 0; p3.z = 0

            -- Skip segments with no length in the Top view
            local isLineSeg = data[5][k] == #line
            local size = distance p0 p3
            if not isLineSeg do size = amax #(size, distance p0 p1, distance p0 p2)
            if size > 0.001 do append pcs (makePiece p0 p1 p2 p3 isLineSeg)
        )
        pcs
    )

    -- ------------------------------------------------------
    -- Finding the intersection
    -- A location is #(pieceIndex, t). Index 0 is the extension beyond the
    -- end of the curve, where t is the distance from that end.
    -- ------------------------------------------------------

    -- Returns #(position, derivative)
    fn evalLocation pcs loc =
    (
        if loc[1] == 0 then
        (
            local d = getEndDirection pcs
            #(pcs[pcs.count][5] + d * loc[2], d)
        )
        else
            #(evalPiece pcs[loc[1]] loc[2], derivePiece pcs[loc[1]] loc[2])
    )

    -- Straight search items, ordered from the extension back to the start:
    -- #(pieceIndex, t0, t1, position, vector, distance from end, length)
    fn buildSearchItems pcs =
    (
        local items = #()
        append items #(0, 0.0, 1.0, pcs[pcs.count][5], getEndDirection pcs, 0.0, 1.0)

        local fromEnd = 0.0
        for i = pcs.count to 1 by -1 do
        (
            local steps = if pcs[i][1] then 1 else 24
            for j = steps to 1 by -1 do
            (
                local t0 = (j - 1) / (steps as float)
                local t1 = j / (steps as float)
                local q0 = evalPiece pcs[i] t0
                local v = (evalPiece pcs[i] t1) - q0
                local len = length v
                if len > 0.000001 do
                (
                    append items #(i, t0, t1, q0, v, fromEnd, len)
                    fromEnd += len
                )
            )
        )
        items
    )

    fn clampLocation loc =
    (
        if loc[1] == 0 then
            #(0, amax loc[2] 0.0)
        else
            #(loc[1], amin (amax loc[2] 0.0) 1.0)
    )

    -- Refines an approximate intersection on the exact curves.
    -- Returns #(location1, location2, position, remaining error)
    fn refineIntersection pcs1 pcs2 startLoc1 startLoc2 =
    (
        local l1 = clampLocation startLoc1
        local l2 = clampLocation startLoc2
        local keepGoing = true
        for iter = 1 to 12 while keepGoing do
        (
            local e1 = evalLocation pcs1 l1
            local e2 = evalLocation pcs2 l2
            local w = e2[1] - e1[1]
            local den = cross2D e1[2] e2[2]
            if (abs den) <= 0.00001 * (length e1[2]) * (length e2[2]) then
                keepGoing = false
            else
            (
                l1 = clampLocation #(l1[1], l1[2] + (cross2D w e2[2]) / den)
                l2 = clampLocation #(l2[1], l2[2] + (cross2D w e1[2]) / den)
            )
        )
        local pos1 = (evalLocation pcs1 l1)[1]
        local pos2 = (evalLocation pcs2 l2)[1]
        #(l1, l2, (pos1 + pos2) / 2.0, distance pos1 pos2)
    )

    -- Returns #(location1, location2, position, cost), or undefined. The cost
    -- is the total extension and trimming; the lowest cost is chosen.
    fn findJoint pcs1 pcs2 =
    (
        local end1 = pcs1[pcs1.count][5]
        local end2 = pcs2[pcs2.count][5]
        local gap = end2 - end1
        local best = undefined

        if (length gap) < 0.001 then
        (
            best = #(#(0, 0.0), #(0, 0.0), (end1 + end2) / 2.0, 0.0)
        )
        else
        (
            local items1 = buildSearchItems pcs1
            local items2 = buildSearchItems pcs2
            local bestCost = 1e30

            for i1 in items1 while i1[6] < bestCost do
            (
                -- Items get farther from the end, so the search can stop
                -- as soon as they cannot beat the best result
                for i2 in items2 while (i1[6] + i2[6]) < bestCost do
                (
                    local den = cross2D i1[5] i2[5]
                    if (abs den) > 0.00001 * (length i1[5]) * (length i2[5]) do
                    (
                        local w = i2[4] - i1[4]
                        local u = (cross2D w i2[5]) / den
                        local v = (cross2D w i1[5]) / den

                        -- Curves are only approximated here, so allow some
                        -- margin; the exact check below removes false hits
                        local isRay1 = i1[1] == 0
                        local isRay2 = i2[1] == 0
                        local hasCurve = (not isRay1 and not pcs1[i1[1]][1]) or \
                                         (not isRay2 and not pcs2[i2[1]][1])
                        local margin = if hasCurve then 0.1 else 0.0001
                        local rayMargin = if hasCurve then 0.1 * (amax i1[7] i2[7]) else 0.001
                        local ok1 = if isRay1 then (u >= -rayMargin) else (u >= -margin and u <= 1.0 + margin)
                        local ok2 = if isRay2 then (v >= -rayMargin) else (v >= -margin and v <= 1.0 + margin)

                        if ok1 and ok2 do
                        (
                            local start1 = if isRay1 then #(0, u) else #(i1[1], i1[2] + u * (i1[3] - i1[2]))
                            local start2 = if isRay2 then #(0, v) else #(i2[1], i2[2] + v * (i2[3] - i2[2]))
                            local hit = refineIntersection pcs1 pcs2 start1 start2
                            local l1 = hit[1]
                            local l2 = hit[2]

                            -- Never trim a curve back to its first point
                            local removesCurve = (l1[1] == 1 and l1[2] < 0.0001) or \
                                                 (l2[1] == 1 and l2[2] < 0.0001)
                            local hitTol = amax 0.001 ((length hit[3]) * 0.000001)

                            if not removesCurve and hit[4] <= hitTol do
                            (
                                local cost1 = if isRay1 then l1[2] else (i1[6] + (1.0 - (amin (amax u 0.0) 1.0)) * i1[7])
                                local cost2 = if isRay2 then l2[2] else (i2[6] + (1.0 - (amin (amax v 0.0) 1.0)) * i2[7])
                                if (cost1 + cost2) < bestCost do
                                (
                                    bestCost = cost1 + cost2
                                    best = #(l1, l2, hit[3], bestCost)
                                )
                            )
                        )
                    )
                )
            )

            -- Aligned ends facing each other have no single intersection:
            -- join them halfway
            if best == undefined do
            (
                local dir1 = getEndDirection pcs1
                local dir2 = getEndDirection pcs2
                local gapLen = length gap
                if (dot dir1 dir2) < 0 and (dot dir1 gap) > 0 and \
                   (abs (cross2D dir1 dir2)) < 0.001 and \
                   (abs (cross2D dir1 gap)) < (amax 0.001 (gapLen * 0.0001)) do
                (
                    best = #(#(0, gapLen / 2.0), #(0, gapLen / 2.0), (end1 + end2) / 2.0, gapLen)
                )
            )
        )
        best
    )

    -- ------------------------------------------------------
    -- Building the result
    -- ------------------------------------------------------

    -- Extends or trims the pieces so that they end exactly at joint
    fn fitToJoint pcs loc joint =
    (
        local res = #()
        local idx = loc[1]
        local t = loc[2]
        local finished = false

        if idx == 0 then
        (
            res = for pc in pcs collect pc
            if t > 0.001 do
            (
                local lastPc = res[res.count]
                if lastPc[1] then
                    res[res.count] = makeLinePiece lastPc[2] joint
                else
                    append res (makeLinePiece lastPc[5] joint)
                finished = true
            )
        )
        else
        (
            res = for i = 1 to idx - 1 collect pcs[i]
            if t >= 0.9999 then
                append res pcs[idx]
            else if t > 0.0001 or idx == 1 do
                append res (trimPiece pcs[idx] t)
        )

        -- Remove any tiny gap left by rounding
        if not finished do
        (
            local pc = res[res.count]
            if pc[1] then
                res[res.count] = makeLinePiece pc[2] joint
            else
                res[res.count] = #(false, pc[2], pc[3], pc[4] + (joint - pc[5]), joint)
        )
        res
    )

    -- Writes the pieces as a new spline, added after the existing ones.
    -- For a closed result, the last piece must end where the first starts.
    fn addPiecesSpline obj pcs offset closeResult =
    (
        addNewSpline obj
        local s = numSplines obj
        local knotCount = if closeResult then pcs.count else pcs.count + 1
        local handles = #()

        in coordsys world
        (
            for k = 1 to knotCount do
            (
                local prevPc = if k > 1 then pcs[k - 1] else (if closeResult then pcs[pcs.count] else undefined)
                local nextPc = if k <= pcs.count then pcs[k] else undefined
                local pos = if nextPc != undefined then nextPc[2] else prevPc[5]
                local prevCurve = prevPc != undefined and not prevPc[1]
                local nextCurve = nextPc != undefined and not nextPc[1]
                local segType = if nextCurve or (nextPc == undefined and prevCurve) then #curve else #line

                if prevCurve or nextCurve then
                (
                    local inPos = if prevCurve then prevPc[4] else pos
                    local outPos = if nextCurve then nextPc[3] else pos

                    -- Keep smooth knots easy to edit
                    local knotType = #bezierCorner
                    local inDir = pos - inPos
                    local outDir = outPos - pos
                    if prevCurve and nextCurve and (length inDir) > 0.001 and (length outDir) > 0.001 do
                    (
                        if (dot (normalize inDir) (normalize outDir)) > 0.999999 do knotType = #bezier
                    )
                    addKnot obj s knotType segType (pos + offset) (inPos + offset) (outPos + offset)
                    append handles #(k, inPos + offset, outPos + offset)
                )
                else
                    addKnot obj s #corner segType (pos + offset)
            )

            -- Closing adds a segment, so set its type and the handles again
            if closeResult do
            (
                close obj s
                for k = 1 to knotCount do setSegmentType obj s k (if pcs[k][1] then #line else #curve)
                for h in handles do
                (
                    setInVec obj s h[1] h[2]
                    setOutVec obj s h[1] h[3]
                )
            )
        )
        updateShape obj
    )

    fn writePieces obj pcs offset =
    (
        for s = (numSplines obj) to 1 by -1 do deleteSpline obj s
        addPiecesSpline obj pcs offset false
    )

    fn joinTopViewCurves nodes =
    (
        local joined = false
        local splines = #()
        for obj in nodes do join splines (readSplines obj)

        local openOnly = true
        for s in splines where s[1] or s[2].count < 2 do openOnly = false

        if splines.count != 2 or not openOnly then
        (
            messageBox ("Exactly 2 open splines are needed.\nFound " + (splines.count as string) + " spline(s), or one of them is closed or empty.") title:"MaxStack Error"
        )
        else
        (
            local origin = copy splines[1][2][1]
            local pcs1 = splineToPieces splines[1] origin
            local pcs2 = splineToPieces splines[2] origin

            if pcs1.count == 0 or pcs2.count == 0 then
            (
                messageBox "One of the curves has no length in the Top view." title:"MaxStack Error"
            )
            else
            (
                -- Find the closest pair of ends in XY
                local starts = #(pcs1[1][2], pcs2[1][2])
                local ends = #(pcs1[pcs1.count][5], pcs2[pcs2.count][5])
                local gaps = #(
                    distance ends[1] starts[2],
                    distance ends[1] ends[2],
                    distance starts[1] starts[2],
                    distance starts[1] ends[2]
                )
                local pairId = findItem gaps (amin gaps)

                -- The first curve sets the final height
                local knots1 = splines[1][2]
                local targetZ = if pairId <= 2 then knots1[knots1.count].z else knots1[1].z

                -- Make both curves finish at the end being joined
                if pairId >= 3 do pcs1 = reversePieces pcs1
                if pairId == 1 or pairId == 3 do pcs2 = reversePieces pcs2

                local joint = findJoint pcs1 pcs2
                if joint == undefined then
                (
                    messageBox "These curves do not meet in the Top view, even when extended.\nTheir ends may be parallel or point away from each other." title:"MaxStack Info"
                )
                else
                (
                    local result = fitToJoint pcs1 joint[1] joint[3]
                    join result (reversePieces (fitToJoint pcs2 joint[2] joint[3]))

                    local proceed = true
                    local hasModifiers = false
                    for obj in nodes where obj.modifiers.count > 0 do hasModifiers = true
                    if hasModifiers do
                        proceed = queryBox "The modifiers on these curves will be collapsed.\nContinue?" title:"MaxStack 2D Drawing"

                    if proceed do
                    (
                        local firstObj = nodes[1]
                        local firstName = firstObj.name
                        local offset = [origin.x, origin.y, targetZ]

                        undo "2D Drawing: Join Curves" on
                        (
                            -- A copy keeps the first object's settings and
                            -- leaves any other instances of it unchanged
                            local newObj = copy firstObj
                            convertToSplineShape newObj
                            writePieces newObj result offset

                            newObj.wirecolor = firstObj.wirecolor
                            newObj.material = firstObj.material
                            firstObj.layer.addNode newObj
                            newObj.parent = firstObj.parent
                            if isGroupMember firstObj do setGroupMember newObj true

                            delete nodes
                            newObj.name = firstName
                            select newObj
                        )
                        redrawViews()
                        joined = true
                    )
                )
            )
        )
        joined
    )

    -- ------------------------------------------------------
    -- Join tool
    -- ------------------------------------------------------

    -- Use the selected curves, then ask for any that are missing.
    -- Returns an empty array if the pick is cancelled.
    fn getCurvesToJoin =
    (
        local nodes = for obj in (selection as array) where isUsableShape obj collect obj
        if nodes.count > 2 or nodes.count != selection.count do nodes = #()

        local ready = nodes.count == 2
        if nodes.count == 1 do ready = (readSplines nodes[1]).count == 2

        local cancelled = false
        while not ready and not cancelled do
        (
            local promptText = if nodes.count == 0 then "Pick the first curve (sets the Z height)" else "Pick the second curve"
            local picked = pickObject message:promptText filter:isUsableShape
            if not (isValidNode picked) then
                cancelled = true
            else if (findItem nodes picked) == 0 do
            (
                append nodes picked
                ready = nodes.count == 2
            )
        )
        if ready then nodes else #()
    )

    -- One piece per segment, including the closing one. Segments with no
    -- length in the Top view are undefined, so the numbering still matches.
    fn readSegmentPieces obj s origin =
    (
        in coordsys world
        (
            local n = numKnots obj s
            local segCount = if (isClosed obj s) then n else n - 1
            for k = 1 to segCount collect
            (
                local k2 = if k == n then 1 else k + 1
                local p0 = (getKnotPoint obj s k) - origin
                local p1 = (getOutVec obj s k) - origin
                local p2 = (getInVec obj s k2) - origin
                local p3 = (getKnotPoint obj s k2) - origin
                p0.z = 0; p1.z = 0; p2.z = 0; p3.z = 0

                local isLineSeg = (getSegmentType obj s k) == #line
                local size = distance p0 p3
                if not isLineSeg do size = amax #(size, distance p0 p1, distance p0 p2)
                if size > 0.001 then (makePiece p0 p1 p2 p3 isLineSeg) else undefined
            )
        )
    )

    fn getPieceRange pcs first last =
    (
        for k = first to last where pcs[k] != undefined collect pcs[k]
    )

    -- Joins two segments of one object. Each item in picks is
    -- #(splineId, segmentId). Other splines in the object are not changed.
    fn joinSegments obj picks =
    (
        local noJointText = "These segments do not meet in the Top view, even when extended.\nThey may be parallel or meet on the wrong side."
        local errorText = undefined
        local result = undefined
        local closeResult = false
        local zKnot = 1

        local s1 = picks[1][1]
        local s2 = picks[2][1]
        local i = picks[1][2]
        local j = picks[2][2]
        if s1 > s2 or (s1 == s2 and i > j) do
        (
            swap s1 s2
            swap i j
        )

        local origin = in coordsys world (getKnotPoint obj s1 1)
        local pcs1 = readSegmentPieces obj s1 origin
        local pcs2 = readSegmentPieces obj s2 origin
        local seg1 = pcs1[i]
        local seg2 = pcs2[j]

        if seg1 == undefined or seg2 == undefined then
        (
            errorText = "One of the segments has no length in the Top view."
        )
        else if s1 == s2 then
        (
            local m = pcs1.count
            local closedSpline = isClosed obj s1

            if j == i + 1 or (closedSpline and i == 1 and j == m) then
            (
                errorText = "These segments are already connected."
            )
            else
            (
                -- Inner: the segments meet between i and j, so the segments
                -- between them are removed. Outer: they meet on the other
                -- side, which closes the curve. Outer would remove the ends
                -- of an open curve, unless the first and last are selected.
                local inner = findJoint #(seg1) (reversePieces #(seg2))
                local outer = undefined
                if closedSpline or (i == 1 and j == m) do
                    outer = findJoint (reversePieces #(seg1)) #(seg2)

                if inner != undefined and (outer == undefined or inner[4] <= outer[4]) then
                (
                    local part1 = fitToJoint #(seg1) inner[1] inner[3]
                    local part2 = reversePieces (fitToJoint (reversePieces #(seg2)) inner[2] inner[3])
                    local before = getPieceRange pcs1 1 (i - 1)
                    local after = getPieceRange pcs1 (j + 1) m
                    result = if closedSpline then (part2 + after + before + part1) else (before + part1 + part2 + after)
                    closeResult = closedSpline
                    zKnot = i + 1
                )
                else if outer != undefined then
                (
                    local part1 = reversePieces (fitToJoint (reversePieces #(seg1)) outer[1] outer[3])
                    local part2 = fitToJoint #(seg2) outer[2] outer[3]
                    result = part1 + (getPieceRange pcs1 (i + 1) (j - 1)) + part2
                    closeResult = true
                    zKnot = i
                )
                else
                    errorText = noJointText
            )
        )
        else if (isClosed obj s1) or (isClosed obj s2) then
        (
            errorText = "Segments on different splines can only be joined if both splines are open."
        )
        else
        (
            -- Different splines: only their first and last segments have a
            -- free end. A single segment can be joined at either end.
            local ends1 = #()
            local ends2 = #()
            if i == 1 do append ends1 #start
            if i == pcs1.count do append ends1 #end
            if j == 1 do append ends2 #start
            if j == pcs2.count do append ends2 #end

            if ends1.count == 0 or ends2.count == 0 then
            (
                errorText = "On different splines, select the first or last segment of each spline."
            )
            else
            (
                local best = undefined
                local bestEnds = undefined
                for e1 in ends1 do
                (
                    for e2 in ends2 do
                    (
                        local dir1 = if e1 == #end then #(seg1) else (reversePieces #(seg1))
                        local dir2 = if e2 == #end then #(seg2) else (reversePieces #(seg2))
                        local joint = findJoint dir1 dir2
                        if joint != undefined and (best == undefined or joint[4] < best[4]) do
                        (
                            best = joint
                            bestEnds = #(e1, e2)
                        )
                    )
                )

                if best == undefined then
                    errorText = noJointText
                else
                (
                    -- Make both splines finish with their selected segment
                    local all1 = getPieceRange pcs1 1 pcs1.count
                    local all2 = getPieceRange pcs2 1 pcs2.count
                    if bestEnds[1] == #start do all1 = reversePieces all1
                    if bestEnds[2] == #start do all2 = reversePieces all2

                    local part1 = fitToJoint #(all1[all1.count]) best[1] best[3]
                    local part2 = reversePieces (fitToJoint #(all2[all2.count]) best[2] best[3])
                    local rest1 = getPieceRange all1 1 (all1.count - 1)
                    local rest2 = reversePieces (getPieceRange all2 1 (all2.count - 1))
                    result = rest1 + part1 + part2 + rest2
                    zKnot = if bestEnds[1] == #end then (numKnots obj s1) else 1
                )
            )
        )

        if errorText != undefined then
        (
            messageBox errorText title:"MaxStack Info"
            "Nothing joined"
        )
        else
        (
            -- Like the two-curve join, use the height of the first joined end
            local zPos = in coordsys world (getKnotPoint obj s1 zKnot)
            undo "2D Drawing: Join Segments" on
            (
                if s2 != s1 do deleteSpline obj s2
                deleteSpline obj s1
                addPiecesSpline obj result [origin.x, origin.y, zPos.z] closeResult
            )
            redrawViews()
            "Segments joined"
        )
    )

    fn runJoin =
    (
        -- Only use selected segments while Segment mode is active: 3ds Max
        -- remembers them after leaving it
        local picks = #()
        if selection.count == 1 and subObjectLevel == 2 and isEditableSpline selection[1] do
        (
            for s = 1 to (numSplines selection[1]) do
                for seg in (getSegSelection selection[1] s) do append picks #(s, seg)
        )

        if picks.count == 2 then
            joinSegments selection[1] picks
        else if picks.count > 0 then
        (
            messageBox ("Select exactly 2 segments to join them.\nSelected now: " + (picks.count as string) + "\n\nTo join 2 different curves, leave Segment mode first.") title:"MaxStack Info"
            "Nothing joined"
        )
        else
        (
            local nodes = getCurvesToJoin()
            if nodes.count == 0 then "Join cancelled"
            else if joinTopViewCurves nodes then "Curves joined"
            else "Nothing joined"
        )
    )

    -- ------------------------------------------------------
    -- Flatten tool
    -- ------------------------------------------------------
    -- Moves all knots and handles to one world Z height; X and Y are kept
    fn flattenShape obj targetZ =
    (
        if not (isEditableSpline obj) do convertToSplineShape obj

        in coordsys world
        (
            for s = 1 to (numSplines obj) do
            (
                -- Read everything first: editing a knot can move its handles
                local knots = for k = 1 to (numKnots obj s) collect
                    #(getKnotType obj s k, getKnotPoint obj s k, getInVec obj s k, getOutVec obj s k)

                -- Smooth knots recalculate their handles, which would change
                -- the Top view shape, so they become Bezier knots
                for k = 1 to knots.count where knots[k][1] == #smooth do setKnotType obj s k #bezier

                for k = 1 to knots.count do
                (
                    local pos = knots[k][2]
                    setKnotPoint obj s k [pos.x, pos.y, targetZ]
                )
                for k = 1 to knots.count where knots[k][1] != #corner do
                (
                    local inPos = knots[k][3]
                    local outPos = knots[k][4]
                    setInVec obj s k [inPos.x, inPos.y, targetZ]
                    setOutVec obj s k [outPos.x, outPos.y, targetZ]
                )
            )
        )
        updateShape obj
    )

    fn runFlatten =
    (
        local nodes = for obj in (selection as array) where isUsableShape obj collect obj
        if nodes.count == 0 do
        (
            local picked = pickObject message:"Pick the curve to flatten" filter:isUsableShape
            if isValidNode picked do nodes = #(picked)
        )

        local work = #()
        local flatCount = 0
        local failedCount = 0
        for obj in nodes do
        (
            local splines = readSplines obj
            local usable = splines.count > 0 and splines[1][2].count > 0
            if usable then
            (
                local targetZ = splines[1][2][1].z
                local alreadyFlat = true
                for data in splines do
                (
                    local first = data[2][1]
                    local hasSize = false
                    for ptList in #(data[2], data[3], data[4]) do
                    (
                        for p in ptList do
                        (
                            if (abs (p.z - targetZ)) > 0.001 do alreadyFlat = false
                            if (length [p.x - first.x, p.y - first.y]) > 0.001 do hasSize = true
                        )
                    )
                    -- A vertical spline would collapse into a single point
                    if not hasSize do usable = false
                )
                if alreadyFlat then flatCount += 1
                else if usable then append work #(obj, targetZ)
                else failedCount += 1
            )
            else failedCount += 1
        )

        local proceed = true
        local hasModifiers = false
        for item in work where item[1].modifiers.count > 0 do hasModifiers = true
        if hasModifiers do
            proceed = queryBox "The modifiers on these curves will be collapsed.\nContinue?" title:"MaxStack 2D Drawing"

        if proceed and work.count > 0 do
        (
            undo "2D Drawing: Flatten" on
            (
                for item in work do flattenShape item[1] item[2]
            )
            redrawViews()
        )

        if failedCount > 0 do
            messageBox ((failedCount as string) + " curve(s) could not be flattened.\nThey are vertical or cannot be read as splines.") title:"MaxStack Info"

        if nodes.count == 0 or not proceed then "Flatten cancelled"
        else if work.count > 0 then ("Flattened: " + (work.count as string))
        else if flatCount > 0 then "Already flat"
        else "Nothing flattened"
    )

    -- ------------------------------------------------------
    -- Offset Segment tool
    -- ------------------------------------------------------
    fn isStraightSegment segType p0 p1 p2 p3 =
    (
        local straight = segType == #line
        local chordLen = distance p0 p3
        if not straight and chordLen > 0.001 do
        (
            local u = (p3 - p0) / chordLen
            local flatTol = amax #(0.001, chordLen * 0.00001, (length p0) * 0.0000005)
            local d1 = dot (p1 - p0) u
            local d2 = dot (p2 - p0) u
            straight = (length (cross u (p1 - p0))) < flatTol and \
                       (length (cross u (p2 - p0))) < flatTol and \
                       d1 >= -flatTol and d2 >= d1 - flatTol and d2 <= chordLen + flatTol
        )
        straight
    )

    -- Normal of the drawing plane, or undefined if the spline is not flat or
    -- its plane is unknown. A straight spline uses the active view's plane
    -- in standard views, and the Top plane in all other views.
    fn getDrawingNormal pts p0 d =
    (
        local normal = undefined
        local farthest = [0, 0, 0]
        local extent = 0.0
        for p in pts do
        (
            local v = p - p0
            local perp = v - d * (dot v d)
            extent = amax extent (length v)
            if (length perp) > (length farthest) do farthest = perp
        )

        local planeTol = amax #(0.001, extent * 0.0001, (length p0) * 0.000001)
        if (length farthest) > planeTol then
        (
            normal = normalize (cross d farthest)
            local isPlanar = true
            for p in pts where (abs (dot (p - p0) normal)) > planeTol do isPlanar = false
            if not isPlanar do normal = undefined
        )
        else
        (
            local viewNormal = [0, 0, 1]
            local flatViews = #(#view_top, #view_bottom, #view_front, #view_back, #view_left, #view_right)
            if (findItem flatViews (viewport.getType())) > 0 do
                viewNormal = normalize (inverse (viewport.getTM())).row3
            if (abs (dot viewNormal d)) < 0.99 do
                normal = normalize (viewNormal - d * (dot viewNormal d))
        )

        -- The same sign always offsets to the same side, whatever the
        -- knots used to find the plane
        if normal != undefined do
        (
            local main = normal.z
            if (abs normal.y) > (abs main) + 0.001 do main = normal.y
            if (abs normal.x) > (abs main) + 0.001 do main = normal.x
            if main < 0 do normal = -normal
        )
        normal
    )

    -- Returns an error message, or
    -- #(newStart, newEnd, addStart, addEnd, previousMoved, nextMoved).
    -- addStart/addEnd mean that a perpendicular segment is needed there.
    -- A copy ignores the neighbors, so it keeps the segment's exact length.
    fn computeSegmentOffset obj s i dist makeCopy =
    (
        local result = undefined
        in coordsys world
        (
            local n = numKnots obj s
            local closedSpline = isClosed obj s
            local segCount = if closedSpline then n else n - 1
            local pts = for k = 1 to n collect (getKnotPoint obj s k)
            local i2 = if i == n then 1 else i + 1
            local p0 = pts[i]
            local p1 = pts[i2]

            if (distance p0 p1) <= 0.001 or \
               not (isStraightSegment (getSegmentType obj s i) p0 (getOutVec obj s i) (getInVec obj s i2) p1) then
            (
                result = "Only straight segments can be offset."
            )
            else
            (
                local d = normalize (p1 - p0)
                local normal = getDrawingNormal pts p0 d
                if normal == undefined then
                (
                    result = "The drawing plane could not be found.\nIf the curve is not flat, use Flatten first. If it is a straight vertical line, activate a side view."
                )
                else
                (
                    local side = normalize (cross normal d)
                    local newEnds = #(p0 + side * dist, p1 + side * dist)
                    local addKnots = #(false, false)
                    local moved = #(false, false)

                    -- Segment before (1), then segment after (2)
                    local hasNeighbor = #(not makeCopy and (closedSpline or i > 1), not makeCopy and (closedSpline or i < segCount))
                    local corners = #(p0, p1)
                    for e = 1 to 2 where hasNeighbor[e] do
                    (
                        -- a and b are the neighbor's knots, in spline order
                        local a = if e == 1 then (if i == 1 then n else i - 1) else i2
                        local b = if e == 1 then i else (if i2 == n then 1 else i2 + 1)
                        local outer = if e == 1 then pts[a] else pts[b]
                        local v = corners[e] - outer
                        local len = length v
                        local slope = if len > 0.001 then (dot (v / len) side) else 0.0

                        if (abs slope) > 0.01 and \
                           (isStraightSegment (getSegmentType obj s a) pts[a] (getOutVec obj s a) (getInVec obj s b) pts[b]) then
                        (
                            -- Follow the neighbor's direction to the offset line
                            local travel = dist / slope
                            if len + travel <= 0.001 do
                                result = "The offset is too large: it would remove a neighboring segment."
                            newEnds[e] = corners[e] + (v / len) * travel
                            moved[e] = true
                        )
                        else
                            addKnots[e] = true
                    )

                    if result == undefined do
                    (
                        if (dot (newEnds[2] - newEnds[1]) d) <= 0.001 then
                            result = "The offset is too large: the segment would disappear or reverse."
                        else
                            result = #(newEnds[1], newEnds[2], addKnots[1], addKnots[2], moved[1], moved[2])
                    )
                )
            )
        )
        result
    )

    fn applySegmentOffset obj s i data =
    (
        in coordsys world
        (
            local n = numKnots obj s
            local segCount = if (isClosed obj s) then n else n - 1
            local i2 = if i == n then 1 else i + 1
            local newStart = data[1]
            local newEnd = data[2]
            local deltaStart = if data[3] then [0, 0, 0] else (newStart - (getKnotPoint obj s i))
            local deltaEnd = if data[4] then [0, 0, 0] else (newEnd - (getKnotPoint obj s i2))

            -- 1. Save nearby handles, so curves next to the edit keep their
            -- shape. Corner knots have no custom handles.
            local nearby = #(i, i2)
            if i > 1 then append nearby (i - 1) else append nearby n
            if i2 < n then append nearby (i2 + 1) else append nearby 1
            nearby = makeUniqueArray nearby
            local saved = for k in nearby where (getKnotType obj s k) != #corner collect
                #(k, getInVec obj s k, getOutVec obj s k)
            for item in saved do setKnotType obj s item[1] #bezierCorner

            -- 2. Move the existing knots, or add the connecting ones
            if not data[3] do setKnotPoint obj s i newStart
            if not data[4] do setKnotPoint obj s i2 newEnd
            local added = 0
            if data[4] do
            (
                addKnot obj s #corner #line newEnd (i + 1)
                added += 1
            )
            if data[3] do
            (
                addKnot obj s #corner #line newStart (i + 1)
                added += 1
            )

            -- 3. Keep every edited segment straight
            for j = i to i + added do setSegmentType obj s j #line
            if data[5] do setSegmentType obj s (if i > 1 then i - 1 else segCount + added) #line
            if data[6] do setSegmentType obj s (if i < segCount then i + 1 + added else 1) #line

            -- 4. Restore the handles; they follow the knots that moved
            for item in saved do
            (
                local k = item[1]
                local delta = [0, 0, 0]
                if k == i do delta = deltaStart
                if k == i2 do delta = deltaEnd
                local newK = if k > i then k + added else k
                setInVec obj s newK (item[2] + delta)
                setOutVec obj s newK (item[3] + delta)
            )

            -- 5. Keep the offset segment selected, ready for another offset
            updateShape obj
            setSegSelection obj s #(if data[3] then i + 1 else i)
            updateShape obj
        )
    )

    -- Creates the offset segment as a separate object. Copying the source
    -- keeps its settings; the source and its selection stay unchanged.
    fn createOffsetCopy obj data =
    (
        local newObj = copy obj
        for s = (numSplines newObj) to 1 by -1 do deleteSpline newObj s
        addNewSpline newObj
        in coordsys world
        (
            addKnot newObj 1 #corner #line data[1]
            addKnot newObj 1 #corner #line data[2]
        )
        updateShape newObj
        newObj.pivot = data[1]

        newObj.name = uniqueName (obj.name + "_Offset")
        newObj.wirecolor = obj.wirecolor
        newObj.material = obj.material
        obj.layer.addNode newObj
        newObj.parent = obj.parent
        if isGroupMember obj do setGroupMember newObj true
        newObj
    )

    -- Lets a straight segment be added next to a curve without changing the
    -- curve: smooth and Bezier knots would link the handles on both sides
    fn makeCornerKnot obj s k =
    (
        local knotType = getKnotType obj s k
        if knotType == #smooth or knotType == #bezier do
        (
            in coordsys world
            (
                local inPos = getInVec obj s k
                local outPos = getOutVec obj s k
                setKnotType obj s k #bezierCorner
                setInVec obj s k inPos
                setOutVec obj s k outPos
            )
        )
    )

    fn runSegmentOffset dist makeCopy =
    (
        local errorText = undefined
        local obj = if selection.count == 1 then selection[1] else undefined
        local splineId = 0
        local segId = 0
        local selectedCount = 0

        if (abs dist) < 0.001 then
            errorText = "Enter an offset distance other than 0."
        else if not (isEditableSpline obj) then
            errorText = "Select one Line or Editable Spline without modifiers,\nthen select one of its segments in Segment mode."
        else
        (
            for s = 1 to (numSplines obj) do
            (
                for seg in (getSegSelection obj s) do
                (
                    splineId = s
                    segId = seg
                    selectedCount += 1
                )
            )
            if selectedCount != 1 do
                errorText = "Select exactly one segment in Segment mode.\nSelected now: " + (selectedCount as string)
        )

        if errorText == undefined do
        (
            local data = computeSegmentOffset obj splineId segId dist makeCopy
            if classOf data == String then
                errorText = data
            else
            (
                undo "2D Drawing: Offset Segment" on
                (
                    if makeCopy then
                        createOffsetCopy obj data
                    else
                        applySegmentOffset obj splineId segId data
                )
                redrawViews()
            )
        )

        if errorText != undefined then
        (
            messageBox errorText title:"MaxStack Info"
            "Nothing offset"
        )
        else if makeCopy then
            "Offset copy created"
        else
            "Segment offset"
    )

    -- ------------------------------------------------------
    -- Button icons, drawn here so no image files are needed
    -- ------------------------------------------------------

    -- Returns a strip with the enabled icon, then the disabled icon
    fn makeToolIcon iconId size =
    (
        -- Lines on a 24 x 24 grid: #(start, end, isAccent, width)
        local strokes = case iconId of
        (
            #join: #(
                #([4, 7, 0], [10, 7, 0], false, 2.0),
                #([18, 14, 0], [18, 20, 0], false, 2.0),
                #([10, 7, 0], [18, 7, 0], true, 2.0),
                #([18, 7, 0], [18, 14, 0], true, 2.0),
                #([18, 7, 0], [18, 7, 0], true, 5.0)
            )
            #flatten: #(
                #([4, 8, 0], [9, 4, 0], false, 2.0),
                #([9, 4, 0], [14, 8, 0], false, 2.0),
                #([14, 8, 0], [20, 4, 0], false, 2.0),
                #([12, 10, 0], [12, 16, 0], true, 1.6),
                #([9, 13, 0], [12, 16, 0], true, 1.6),
                #([15, 13, 0], [12, 16, 0], true, 1.6),
                #([4, 20, 0], [20, 20, 0], false, 2.0)
            )
            #offset: #(
                #([4, 20, 0], [20, 20, 0], false, 2.0),
                #([12, 17, 0], [12, 9, 0], false, 1.6),
                #([9, 12, 0], [12, 9, 0], false, 1.6),
                #([15, 12, 0], [12, 9, 0], false, 1.6),
                #([4, 5, 0], [20, 5, 0], true, 2.0)
            )
        )

        -- Follow the current 3ds Max theme
        local fg = (colorMan.getColor #text) * 255.0
        local bg = (colorMan.getColor #background) * 255.0
        bg = bg + (fg - bg) * 0.12
        local accent = [255, 160, 0]

        local pxScale = size / 24.0
        local bm = bitmap (size * 2) size
        for y = 0 to size - 1 do
        (
            local rowOn = #()
            local rowOff = #()
            for x = 0 to size - 1 do
            (
                local p = [(x + 0.5) / pxScale, (y + 0.5) / pxScale, 0]
                local c = bg
                for st in strokes do
                (
                    -- Soft edges, based on the distance to each line
                    local ab = st[2] - st[1]
                    local len2 = dot ab ab
                    local t = if len2 > 0 then (amin (amax ((dot (p - st[1]) ab) / len2) 0.0) 1.0) else 0.0
                    local dist = distance p (st[1] + ab * t)
                    local cover = amin (amax ((st[4] * 0.5 - dist) * pxScale + 0.5) 0.0) 1.0
                    if cover > 0 do c = c + ((if st[3] then accent else fg) - c) * cover
                )
                local dim = bg + (c - bg) * 0.35
                append rowOn (color c.x c.y c.z)
                append rowOff (color dim.x dim.y dim.z)
            )
            setPixels bm [0, y] (rowOn + rowOff)
        )
        bm
    )

    -- Icon strips, built before the rollout: a button only takes its images
    -- when it is declared, the images property cannot be set afterwards
    local iconSize = 36
    try(iconSize = (36 * getUIScaleFactor() + 0.5) as integer)catch()
    local iconJoin = makeToolIcon #join iconSize
    local iconFlatten = makeToolIcon #flatten iconSize
    local iconOffset = makeToolIcon #offset iconSize

    -- 5. Interface and drawing logic
    rollout MaxStackDraw2D_Rollout "2D Drawing" width:220 height:512
    (
        local startPoint = undefined
        local lineObj = undefined
        -- Spline being drawn. A resumed line can contain several splines and
        -- can grow from its first knot.
        local lineSplineId = 1
        local lineSplineCount = 1
        local drawAtStart = false
        -- Knots that existed before resuming; Remove Last keeps them
        local baseKnots = 0
        local axisH = [1, 0, 0]
        local axisV = [0, 1, 0]
        local isPicking = false
        local isEditing = false
        local isWindowOpen = false
        -- Curve tool to run once the start-point pick has stopped
        local pendingTool = undefined
        -- 1 = up-left,   2 = up,   3 = up-right, 4 = left,
        -- 5 = right, 6 = down-left, 7 = down, 8 = down-right
        local directionId = 3

        button btn_pick "Pick Start Point" pos:[10, 10] width:98 height:26 tooltip:"Start a new line; the current line is kept"
        button btn_resume "From Vertex" pos:[112, 10] width:98 height:26 tooltip:"Resume drawing at the selected vertex: an end vertex continues its line, any other vertex starts a new line"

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

        groupBox grp_tools "Curve tools" pos:[10, 366] width:200 height:138
        button btn_join "" images:#(iconJoin, undefined, 2, 1, 1, 2, 2) pos:[22, 386] width:36 height:36 tooltip:"Join: extend or trim two curves, or two segments selected on the same curve, to their Top view intersection"
        button btn_flatten "" images:#(iconFlatten, undefined, 2, 1, 1, 2, 2) pos:[92, 386] width:36 height:36 tooltip:"Flatten: move all points to the Z height of the first point"
        button btn_offset "" images:#(iconOffset, undefined, 2, 1, 1, 2, 2) pos:[162, 386] width:36 height:36 tooltip:"Offset Segment: move the selected segment parallel to itself and keep it connected, or create a separate copy if Copy is checked"
        label lbl_offset "Offset:" pos:[20, 432] width:50
        spinner spn_offset "" pos:[75, 430] width:125 type:#worldunits range:[-1000000, 1000000, 10] tooltip:"Use a negative value to offset to the other side"
        checkbox chk_copy "Copy (keep original)" pos:[20, 455] width:180 checked:false tooltip:"Keep the original line and create the offset segment as a separate object"
        label lbl_tool "" pos:[20, 480] width:180 height:18

        -- Modifiers or a conversion can make the line unsafe to edit
        fn isEditableLine =
        (
            local ok = false
            try
            (
                if isValidNode lineObj and lineObj.modifiers.count == 0 and \
                   (classOf lineObj == Line or classOf lineObj == SplineShape) do
                (
                    ok = (numSplines lineObj) == lineSplineCount and \
                         not (isClosed lineObj lineSplineId) and (numKnots lineObj lineSplineId) >= 2
                )
            )
            catch()
            ok
        )

        -- Knot where the next segment starts
        fn getEndKnot =
        (
            if drawAtStart then 1 else (numKnots lineObj lineSplineId)
        )

        -- Read the actual spline, so the end point stays correct after
        -- Ctrl+Z or after the line is moved
        fn getCurrentPoint =
        (
            if isEditableLine() then
                in coordsys world (getKnotPoint lineObj lineSplineId (getEndKnot()))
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
            btn_add.enabled = startPoint != undefined and not isEditing
            btn_remove.enabled = editable and not isEditing and (numKnots lineObj lineSplineId) > baseKnots
            btn_close.enabled = editable and not isEditing and (numKnots lineObj lineSplineId) >= 3
            btn_pick.enabled = not isPicking and not isEditing
            btn_finish.enabled = not isEditing
            for btn in #(btn_resume, btn_join, btn_flatten, btn_offset) do btn.enabled = not isEditing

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

        -- Forget the current line, so the next segment creates a new one
        fn resetLine =
        (
            lineObj = undefined
            lineSplineId = 1
            lineSplineCount = 1
            drawAtStart = false
            baseKnots = 0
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

            resetLine()
            startPoint = copy pt
        )

        fn resumeFromVertex =
        (
            local errorText = undefined
            local obj = if selection.count == 1 then selection[1] else undefined
            local splineId = 0
            local knotId = 0
            local selectedCount = 0

            if not (isEditableSpline obj) then
                errorText = "Select one Line or Editable Spline without modifiers,\nthen select one of its vertices in Vertex mode."
            else
            (
                for s = 1 to (numSplines obj) do
                (
                    for k in (getKnotSelection obj s) do
                    (
                        splineId = s
                        knotId = k
                        selectedCount += 1
                    )
                )
                if selectedCount != 1 do
                    errorText = "Select exactly one vertex in Vertex mode.\nSelected now: " + (selectedCount as string)
            )

            if errorText != undefined then
            (
                messageBox errorText title:"MaxStack Info"
                "Drawing not resumed"
            )
            else
            (
                local n = numKnots obj splineId
                local isEnd = n >= 2 and not (isClosed obj splineId) and (knotId == 1 or knotId == n)

                -- Also updates the drawing plane from the active view
                setStartPoint (in coordsys world (getKnotPoint obj splineId knotId))

                if isEnd then
                (
                    lineObj = obj
                    lineSplineId = splineId
                    lineSplineCount = numSplines obj
                    drawAtStart = knotId == 1
                    baseKnots = n
                    "Continuing this line"
                )
                else
                    "New line from this vertex"
            )
        )

        fn runCurveTool toolId =
        (
            if isPicking then
            (
                -- Stop the start-point pick first; pickStart then runs the tool
                pendingTool = toolId
                stopTool MaxStackDraw2D_Tool
            )
            else if not isEditing do
            (
                local oldLine = lineObj
                local hadLine = isValidNode oldLine
                local resultText = ""
                isEditing = true
                lbl_tool.text = case toolId of
                (
                    #join: "Pick two curves"
                    #flatten: "Pick a curve"
                    default: ""
                )
                refreshUI()

                try
                (
                    resultText = case toolId of
                    (
                        #join: runJoin()
                        #flatten: runFlatten()
                        #offset: runSegmentOffset spn_offset.value chk_copy.checked
                        #resume: resumeFromVertex()
                    )
                )
                catch
                (
                    resultText = "Error: see the Listener"
                    format "MaxStack 2D Drawing: %\n" (getCurrentException())
                )
                isEditing = false

                -- Join replaces or rebuilds its curves, so stop drawing from
                -- a line that no longer exists or has been rebuilt
                local wasRebuilt = resultText == "Segments joined" and selection[1] == oldLine
                if hadLine and (wasRebuilt or not (isValidNode oldLine)) do
                (
                    resetLine()
                    startPoint = undefined
                )

                -- The window may have been closed during a pick
                if isWindowOpen do
                (
                    lbl_tool.text = resultText
                    refreshUI()
                )
            )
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
                    format "MaxStack 2D Drawing: %\n" (getCurrentException())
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

                local nextTool = pendingTool
                pendingTool = undefined
                if isWindowOpen and nextTool != undefined do runCurveTool nextTool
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

                undo "2D Drawing: Add Segment" on
                (
                    if isValidNode lineObj then
                    (
                        makeCornerKnot lineObj lineSplineId (getEndKnot())
                        if drawAtStart then
                        (
                            in coordsys world (addKnot lineObj lineSplineId #corner #line toPos 1)
                            setSegmentType lineObj lineSplineId 1 #line
                        )
                        else
                        (
                            in coordsys world (addKnot lineObj lineSplineId #corner #line toPos)
                            setSegmentType lineObj lineSplineId ((numKnots lineObj lineSplineId) - 1) #line
                        )
                        updateShape lineObj
                    )
                    else
                    (
                        resetLine()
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
            if isEditableLine() and (numKnots lineObj lineSplineId) > baseKnots do
            (
                undo "2D Drawing: Remove Segment" on
                (
                    if (numKnots lineObj lineSplineId) == 2 then
                    (
                        -- Only for a line created here: a resumed line always
                        -- keeps its original knots. Keep the first point, even
                        -- if the line was moved.
                        startPoint = in coordsys world (getKnotPoint lineObj lineSplineId 1)
                        delete lineObj
                        resetLine()
                    )
                    else
                    (
                        deleteKnot lineObj lineSplineId (getEndKnot())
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
                local n = numKnots lineObj lineSplineId
                local firstPos = in coordsys world (getKnotPoint lineObj lineSplineId 1)
                local lastPos = in coordsys world (getKnotPoint lineObj lineSplineId n)
                local lastOnFirst = (distance firstPos lastPos) < 0.001

                if n < 3 or (lastOnFirst and n < 4) then
                (
                    messageBox "At least 3 different points are needed to close the shape." title:"MaxStack Info"
                )
                else if lastOnFirst and n <= baseKnots then
                (
                    -- Removing an original knot could change a curve
                    messageBox "The two ends of this line already touch.\nWeld them in Vertex mode to close the shape." title:"MaxStack Info"
                )
                else
                (
                    undo "2D Drawing: Close Shape" on
                    (
                        -- Avoid two knots at the same position
                        if lastOnFirst do deleteKnot lineObj lineSplineId (getEndKnot())

                        -- Close with a straight segment
                        local lastKnot = numKnots lineObj lineSplineId
                        makeCornerKnot lineObj lineSplineId 1
                        makeCornerKnot lineObj lineSplineId lastKnot
                        close lineObj lineSplineId
                        setSegmentType lineObj lineSplineId lastKnot #line
                        updateShape lineObj
                    )
                    select lineObj
                    resetLine()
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

        on btn_resume pressed do runCurveTool #resume
        on btn_join pressed do runCurveTool #join
        on btn_flatten pressed do runCurveTool #flatten
        on btn_offset pressed do runCurveTool #offset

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

            isWindowOpen = true
            registerRedrawViewsCallback MaxStackDraw2D_Redraw
            refreshUI()
        )

        on MaxStackDraw2D_Rollout close do
        (
            unregisterRedrawViewsCallback MaxStackDraw2D_Redraw
            isWindowOpen = false
            startPoint = undefined
            if isPicking do stopTool MaxStackDraw2D_Tool
            completeRedraw()
        )
    )

    -- 6. Open the window and immediately ask for the first point
    createDialog MaxStackDraw2D_Rollout
    MaxStackDraw2D_Rollout.pickStart()
)
