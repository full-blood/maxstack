-- =====================================================
-- MaxStack_Material_PasteClipboardImg.ms
-- Pastes a clipboard image as a texture
-- =====================================================

macroScript MaxStack_PasteClipboardImg 
    category:"MaxStack" 
    tooltip:"Paste Clipboard Image as Texture"
    buttonText:"Paste Clipboard Img"
    iconName:"MaxStack/PasteClipboardImg"
(
    try(DestroyDialog pastClipboardImg)catch()

rollout pastClipboardImg "Paste Clipboard Image" width:220 height:110 (
	
	button 'btn1' "Paste to object(s) with new material" pos:[10,10] width:200 height:40 align:#left
	button 'btn2' "Paste to Material Editor's current view" pos:[10,60] width:200 height:40 align:#left
	
	fn PropBitmap = (
		undo on (
		if selection.count == 1 then (
			global bitmg = "" as string
			try(bitmg = (sceneMaterials[$.material.name].texmapDiffuse.filename) as string)catch()
			try(bitmg = (sceneMaterials[$.material.name].base_color_map.bitmap) as string )catch()
			bitmg = bitmg as string
			wordTofind = "BitMap"
			StrPlace = findString bitmg wordTofind
			if StrPlace != undefined then (bitmg = substring bitmg (wordTofind.count+2) -1)
			print bitmg
				

			-- bitmg = (sceneMaterials[$.material.name].texmapDiffuse.filename) as string
			try(global img = (dotNetClass "System.Drawing.Image").FromFile bitmg)catch(messageBox "no image found")
			format "image width : % / height : %\n" img.Width img.Height
			prop = (img.Width as float) / (img.Height as float)
			bb = nodeGetBoundingBox $ $.transform
			dims = bb[2] - bb[1]
			scaleVec = $.scale
			scaleAxis = 1
			refScale = scaleVec.y
			
			if dims.z <= dims.x and dims.z <= dims.y then
			(
				width = dims.x
				height = dims.y
				scaleAxis = 1
				refScale = scaleVec.y
			)
			else if dims.y <= dims.x and dims.y <= dims.z then
			(
				width = dims.x
				height = dims.z
				scaleAxis = 1
				refScale = scaleVec.z
			)
			else
			(
				width = dims.y
				height = dims.z
				scaleAxis = 2
				refScale = scaleVec.z
			)
			
			if width <= 0 or height <= 0 do
			(
				messageBox "Plane dimensions are invalid."
				return false
			)
			
			newScale = (height * refScale * prop) / width
			if scaleAxis == 1 then
				scaleVec.x = newScale
			else
				scaleVec.y = newScale
			
			$.scale = scaleVec
		)else (messageBox "please select one plane")
		)
	)
	fn getClipboardImg = (
		-- Load .NET assemblies
		dotNet.loadAssembly "System.Windows.Forms"
		dotNet.loadAssembly "System.Drawing"

		-- Get image from clipboard
		global clipImage = (dotNetClass "System.Windows.Forms.Clipboard").GetImage()
		
		if clipImage != undefined then
		(
			-- Convert the .NET image to a Max bitmap
			width = clipImage.Width
			height = clipImage.Height

			-- Create a MaxScript bitmap
			randomName = random 1 999999 
			randomName = randomName as string
			maxBmp = bitmap width height filename:("fromClipboard"+randomName+".png")

			-- Create a graphics object from the bitmap
			g = (dotNetClass "System.Drawing.Graphics").FromImage (dotNetObject "System.Drawing.Bitmap" width height)

			-- Draw the clipboard image into the bitmap
			g.DrawImage clipImage (dotNetObject "System.Drawing.Rectangle" 0 0 width height)

			-- Save to disk
			try
			(			
				imgPath = maxFilePath + "\\4_Textures" + "\\clipboard_image"+randomName+".png"
				clipImage.Save imgPath (dotNetClass "System.Drawing.Imaging.ImageFormat").png
			)
			catch
			(
				imgPath = getDir #temp + "\\clipboard_image"+randomName+".png"
				clipImage.Save imgPath (dotNetClass "System.Drawing.Imaging.ImageFormat").png
			)

			-- Load the saved image into a Max bitmap
			maxBmp = openBitmap imgPath
			global bm = openBitMap imgPath
			print bm
			global bmt = bitmapTexture()
			bmt.bitmap = bm
		)
		else
		(
			print "No image found in clipboard."
		)
	)
	on pastClipboardImg open do (
		getClipboardImg()
	)
	on btn1 pressed do (
		randomName = random 1 9999999999999
		randomName = "mat_"+(randomName as string)
		newMaterial = CoronaLegacyMtl name:randomName diffuse:(color 0 0 0)
		newMaterial.texmapDiffuse = bmt
		undo "new temp material" on (
		for i in selection do (
			i.mat = newMaterial
		))
		PropBitmap()
	)
	on btn2 pressed do (
		sme.Open()
		actIndex = sme.activeview
		theView = sme.getview actIndex

		local viewSize = theView.position
		local centerX = viewSize.x / 2
		local centerY = viewSize.y / 2

		theView.createnode bmt (point2 centerX centerY)
	)
)
CreateDialog pastClipboardImg
)
