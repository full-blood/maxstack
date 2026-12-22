/*
================================================================================
Script Name: MaxStack_FitPlaneToBitmap
Category: MaxStack
Description: Gives each selected plane the proportions of the bitmap in its
             material, whatever the plane's orientation. The image height is
             kept, the width is adapted.
             - The bitmap is taken from the diffuse / base color slot
               (Physical, Corona, Standard), else from the first bitmap
               found in the material. Bitmap and CoronaBitmap are supported.
             - The image width direction is read from the plane's UVs, so a
               rotated plane or rotated UVs work too. Tiling and the bitmap
               crop are taken into account.
             - A Plane primitive without modifiers gets its Width/Length
               changed; any other object is scaled on its own axis.
             - No Reset XForm, no collapse: the object stays editable.
================================================================================
*/

macroScript MaxStack_FitPlaneToBitmap
    category:"MaxStack"
    tooltip:"Fit Plane to Bitmap : Give the selected planes the proportions of their material's bitmap"
    buttonText:"Fit Plane to Bitmap"
    iconName:"MaxStack/FitPlaneToBitmap"
(
	-- --- 1. FIND THE BITMAP ---
	fn hasFile t =
	(
		(isKindOf t TextureMap) and (isProperty t #filename) and \
		(isKindOf t.filename String) and (t.filename != "")
	)

	-- First texmap with a file, in t or below it
	fn findFileTex t =
	(
		if t == undefined then return undefined
		if hasFile t then return t
		for i = 1 to (getNumSubTexmaps t) do
		(
			local r = findFileTex (getSubTexmap t i)
			if r != undefined do return r
		)
		undefined
	)

	-- Diffuse / base color slot first, then any texmap, then sub-materials
	fn findMatTex m =
	(
		if m == undefined then return undefined
		for p in #(#base_color_map, #baseTexmap, #texmapDiffuse, #diffuseMap) do
		(
			if isProperty m p do
			(
				local r = findFileTex (getProperty m p)
				if r != undefined do return r
			)
		)
		if (isKindOf m Material) do
		(
			for i = 1 to (getNumSubTexmaps m) do
			(
				local r = findFileTex (getSubTexmap m i)
				if r != undefined do return r
			)
			for i = 1 to (getNumSubMtls m) do
			(
				local r = findMatTex (getSubMtl m i)
				if r != undefined do return r
			)
		)
		undefined
	)

	fn resolvePath f =
	(
		if doesFileExist f then f
		else
		(
			local p = mapPaths.getFullFilePath (filenameFromPath f)
			if p != undefined and p != "" and doesFileExist p then p else undefined
		)
	)

	-- Image size [w, h]: .NET reads only the header (fast, no file lock),
	-- 3ds Max is the fallback for formats .NET does not read (EXR, TGA...)
	fn getImageSize f =
	(
		local fs = undefined
		local img = undefined
		local r = undefined
		try
		(
			fs = dotNetObject "System.IO.FileStream" f \
				(dotNetClass "System.IO.FileMode").Open \
				(dotNetClass "System.IO.FileAccess").Read \
				(dotNetClass "System.IO.FileShare").ReadWrite
			img = (dotNetClass "System.Drawing.Image").FromStream fs false false
			r = [img.Width, img.Height]
		) catch ()
		try (img.Dispose()) catch ()
		try (fs.Close()) catch ()
		if r == undefined do
		(
			try
			(
				local b = openBitmap f
				if b != undefined do (r = [b.width, b.height]; close b)
			) catch ()
		)
		r
	)

	-- --- 2. PLANE GEOMETRY ---
	-- World-space length of one U and one V unit, read from the first valid
	-- face of the map channel: #(uVector, vVector), or undefined
	fn getUVFrame obj ch =
	(
		local m = snapshotAsMesh obj
		local res = undefined
		if (meshop.getMapSupport m ch) do
		(
			for f = 1 to m.numfaces while res == undefined do
			(
				local vf = getFace m f
				local tf = meshop.getMapFace m ch f
				local p0 = getVert m vf.x
				local e1 = (getVert m vf.y) - p0
				local e2 = (getVert m vf.z) - p0
				local t0 = meshop.getMapVert m ch tf.x
				local d1 = (meshop.getMapVert m ch tf.y) - t0
				local d2 = (meshop.getMapVert m ch tf.z) - t0
				local det = d1.x * d2.y - d2.x * d1.y
				if (abs det) > 1e-8 do
				(
					local tU = (e1 * d2.y - e2 * d1.y) / det
					local tV = (e2 * d1.x - e1 * d2.x) / det
					if (length tU) > 1e-6 and (length tV) > 1e-6 do res = #(tU, tV)
				)
			)
		)
		free m
		res
	)

	-- Node axis (1 = X, 2 = Y, 3 = Z) closest to a world direction
	fn nearestAxis obj dir =
	(
		local d = normalize dir
		local best = 1
		local bestDot = -1.0
		local tm = obj.transform
		for i = 1 to 3 do
		(
			local dt = abs (dot d (normalize tm[i]))
			if dt > bestDot do (bestDot = dt; best = i)
		)
		best
	)

	-- --- 3. FIT ONE OBJECT --- returns "" when done, else the reason
	fn fitObject obj =
	(
		if superClassOf obj != GeometryClass then return "not a geometry"

		local tex = findMatTex obj.material
		if tex == undefined then return "no bitmap in the material"

		local f = resolvePath tex.filename
		if f == undefined then return ("file not found: " + tex.filename)

		local sz = getImageSize f
		if sz == undefined or sz.y == 0 then return ("cannot read the image: " + f)
		local imgW = sz.x as float
		local imgH = sz.y as float

		-- Cropped bitmap: only the cropped area is displayed
		if (classOf tex) == BitmapTexture do
		(
			try (if tex.apply and tex.cropPlace == 0 do (imgW *= tex.clipw; imgH *= tex.cliph)) catch ()
		)

		-- Map channel and tiling
		local ch = 1
		local uTile = 1.0
		local vTile = 1.0
		try (ch = tex.coords.mapChannel) catch ()
		try (uTile = tex.coords.U_Tiling; vTile = tex.coords.V_Tiling) catch ()
		if uTile == 0 or vTile == 0 then return "tiling is 0"

		local uv = getUVFrame obj ch
		if uv == undefined then return ("no usable UVs on map channel " + ch as string)

		-- Size of one image tile on the surface, in world units
		local tileW = (length uv[1]) / uTile
		local tileH = (length uv[2]) / vTile
		local k = (imgW / imgH) / (tileW / tileH)  -- width factor to apply

		if abs (k - 1.0) < 1e-4 then return ""

		local axis = nearestAxis obj uv[1]
		local base = obj.baseObject

		-- Plane primitive with generated UVs: change its size, keep it clean
		if (classOf base) == Plane and obj.modifiers.count == 0 and not base.realWorldMapSize and axis != 3 then
		(
			if axis == 1 then base.width *= k else base.length *= k
		)
		else
		(
			local s = [1, 1, 1]
			s[axis] = k
			in coordsys local scale obj s
		)
		""
	)

	-- --- 4. RUN ---
	local objs = for o in selection collect o
	if objs.count == 0 then
	(
		messageBox "Please select one or more planes." title:"MaxStack"
	)
	else
	(
		local errors = #()
		undo "Fit Plane to Bitmap" on
		(
			for o in objs do
			(
				local r = try (fitObject o) catch ("error: " + getCurrentException())
				if r != "" do append errors (o.name + " : " + r)
			)
		)
		format "MaxStack Fit Plane to Bitmap: % object(s) fitted\n" (objs.count - errors.count)
		if errors.count > 0 do
		(
			local msg = "Not fitted:\n"
			for e in errors do msg += "\n" + e
			messageBox msg title:"MaxStack"
		)
	)
)
