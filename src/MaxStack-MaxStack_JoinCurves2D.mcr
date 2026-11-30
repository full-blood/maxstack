/*
================================================================================
Script Name: MaxStack_JoinCurves2D
Category: MaxStack
Description: Joins two open curves as seen from the Top view. Their closest
             ends are extended or trimmed to their XY intersection, then
             welded into one curve. Straight ends are extended directly;
             curved ends are extended with a straight tangent segment. The
             result is flattened to the Z height of the joined end of the
             first curve. Select two curves, or one shape containing two
             open splines; otherwise, pick the missing curves in the
             viewport. The result replaces the original curves and keeps
             the first object's settings. Use Ctrl+Z to undo the join.
================================================================================
*/

macroScript MaxStack_JoinCurves2D
    category:"MaxStack"
    tooltip:"Extend or trim two curves to their Top view intersection and join them"
    buttonText:"Join Curves 2D"
(
    -- ------------------------------------------------------
    -- 1. Curve pieces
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
    -- 2. Reading the scene
    -- ------------------------------------------------------
    fn isUsableShape obj =
    (
        isValidNode obj and superClassOf obj == Shape and canConvertTo obj SplineShape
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
                format "MaxStack Join Curves 2D: %\n" (getCurrentException())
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
    -- 3. Finding the intersection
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

    -- Returns #(location1, location2, position), or undefined. The chosen
    -- intersection needs the least total extension and trimming.
    fn findJoint pcs1 pcs2 =
    (
        local end1 = pcs1[pcs1.count][5]
        local end2 = pcs2[pcs2.count][5]
        local gap = end2 - end1
        local best = undefined

        if (length gap) < 0.001 then
        (
            best = #(#(0, 0.0), #(0, 0.0), (end1 + end2) / 2.0)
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
                                    best = #(l1, l2, hit[3])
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
                    best = #(#(0, gapLen / 2.0), #(0, gapLen / 2.0), (end1 + end2) / 2.0)
                )
            )
        )
        best
    )

    -- ------------------------------------------------------
    -- 4. Building the result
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

    fn writePieces obj pcs offset =
    (
        for s = (numSplines obj) to 1 by -1 do deleteSpline obj s
        addNewSpline obj

        in coordsys world
        (
            for k = 1 to pcs.count + 1 do
            (
                local prevPc = if k > 1 then pcs[k - 1] else undefined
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
                    addKnot obj 1 knotType segType (pos + offset) (inPos + offset) (outPos + offset)
                )
                else
                    addKnot obj 1 #corner segType (pos + offset)
            )
        )
        updateShape obj
    )

    -- ------------------------------------------------------
    -- 5. Main logic
    -- ------------------------------------------------------
    fn joinTopViewCurves nodes =
    (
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
                        proceed = queryBox "The modifiers on these curves will be collapsed.\nContinue?" title:"MaxStack Join Curves 2D"

                    if proceed do
                    (
                        local firstObj = nodes[1]
                        local firstName = firstObj.name
                        local offset = [origin.x, origin.y, targetZ]

                        undo "Join Curves 2D" on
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
                    )
                )
            )
        )
    )

    -- Use the selected curves, then ask for any that are missing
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

    if ready do joinTopViewCurves nodes
)
