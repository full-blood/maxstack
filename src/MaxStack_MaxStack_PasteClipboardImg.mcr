/*
================================================================================
Script Name: MaxStack_PasteClipboardImg
Category: MaxStack
Description: Pastes the clipboard image as a texture. The image is saved as a
             PNG in the scene's 4_Textures folder (or the temp folder if that
             fails). "Paste to object(s)" assigns a new Corona material using it
             and scales the selected plane to the image proportions; "Paste to
             Material Editor" adds the bitmap to the current Slate Material
             Editor view.
================================================================================
*/

macroScript MaxStack_PasteClipboardImg
    category:"MaxStack"
    tooltip:"Paste Clipboard Img : Paste Clipboard Image as Texture"
    buttonText:"Paste Clipboard Img"
    iconName:"MaxStack/PasteClipboardImg"
(
	global MaxStack_PasteClipboardImgRollout

	try(DestroyDialog MaxStack_PasteClipboardImgRollout)catch()

	rollout MaxStack_PasteClipboardImgRollout "Paste Clipboard Image" width:220 height:110
	(
		local imgPath = undefined  -- PNG saved from the clipboard
		local imgRatio = 1.0       -- image width / height
		local bmt = undefined      -- Bitmap texture using the PNG

		button btn_toObjects "Paste to object(s) with new material" pos:[10,10] width:200 height:40
		button btn_toSme "Paste to Material Editor's current view" pos:[10,60] width:200 height:40

		-- --- 1. HELPERS ---
		-- Save the clipboard image as a PNG and build a Bitmap texture from it
		fn grabClipboardImage =
		(
			dotNet.loadAssembly "System.Windows.Forms"
			dotNet.loadAssembly "System.Drawing"
			local clipImage = (dotNetClass "System.Windows.Forms.Clipboard").GetImage()
			if clipImage == undefined then false
			else
			(
				local fileName = "clipboard_image" + ((random 1 999999) as string) + ".png"
				local pngFormat = (dotNetClass "System.Drawing.Imaging.ImageFormat").Png

				-- Next to the scene in 4_Textures when possible, else in the temp folder
				local texDir = maxFilePath + "4_Textures"
				local saveDir = if maxFilePath != "" and doesDirectoryExist texDir then texDir else (getDir #temp)
				imgPath = saveDir + "\\" + fileName
				try (clipImage.Save imgPath pngFormat)
				catch
				(
					imgPath = (getDir #temp) + "\\" + fileName
					clipImage.Save imgPath pngFormat
				)

				imgRatio = (clipImage.Width as float) / clipImage.Height
				clipImage.Dispose()
				bmt = bitmapTexture filename:imgPath name:(getFilenameFile imgPath)
				format "MaxStack_PasteClipboardImg: image saved to %\n" imgPath
				true
			)
		)

		-- Scale a plane so its proportions match the image; false if it is flat
		fn fitToImage obj =
		(
			local bb = nodeGetBoundingBox obj obj.transform
			local dims = bb[2] - bb[1]
			local scaleVec = obj.scale
			local width, height, scaleAxis, refScale

			-- The thinnest axis is the plane's normal
			if dims.z <= dims.x and dims.z <= dims.y then
				(width = dims.x; height = dims.y; scaleAxis = 1; refScale = scaleVec.y)
			else if dims.y <= dims.x and dims.y <= dims.z then
				(width = dims.x; height = dims.z; scaleAxis = 1; refScale = scaleVec.z)
			else
				(width = dims.y; height = dims.z; scaleAxis = 2; refScale = scaleVec.z)

			if width <= 0 or height <= 0 then false
			else
			(
				local newScale = (height * refScale * imgRatio) / width
				if scaleAxis == 1 then scaleVec.x = newScale else scaleVec.y = newScale
				obj.scale = scaleVec
				true
			)
		)

		-- --- 2. EVENTS ---
		on MaxStack_PasteClipboardImgRollout open do
		(
			if not grabClipboardImage() do
			(
				btn_toObjects.enabled = false
				btn_toSme.enabled = false
				messageBox "No image found in the clipboard." title:"MaxStack Error"
			)
		)

		-- New Corona material on the selection; a single plane is fitted to the image
		on btn_toObjects pressed do
		(
			local objs = selection as array
			if objs.count == 0 then
				messageBox "Please select the object(s) to paste the image on." title:"MaxStack Error"
			else if CoronaLegacyMtl == undefined then
				messageBox "Corona Renderer is required to create the material." title:"MaxStack Error"
			else
			(
				local fitted = true
				undo "Paste Clipboard Image" on
				(
					local mat = CoronaLegacyMtl name:("mat_" + getFilenameFile imgPath) diffuse:(color 0 0 0)
					mat.texmapDiffuse = bmt
					for o in objs do o.material = mat
					if objs.count == 1 do fitted = fitToImage objs[1]
				)
				if not fitted do
					messageBox "Material applied, but the plane dimensions are invalid: it was not scaled." title:"MaxStack Error"
			)
		)

		on btn_toSme pressed do
		(
			sme.Open()
			local theView = sme.GetView sme.activeView
			local viewSize = theView.position
			theView.CreateNode bmt (point2 (viewSize.x / 2) (viewSize.y / 2))
		)
	)

	CreateDialog MaxStack_PasteClipboardImgRollout
)
