--// ONDA ANDAR SOUND + MUSIC PLAYER (REAL)
--// sUNC / Real

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Player = Players.LocalPlayer

local CONFIG = {}

local function GetGuiParent()
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then return hui end
	end
	return game:GetService("CoreGui")
end

--==================================================
-- IMAGE FORMAT DETECTION
--==================================================
local function IsImageData(data)
	if type(data) ~= "string" or #data < 12 then
		return false, "too small: " .. tostring(#data)
	end

	if data:byte(1) == 0x89 and data:sub(2, 4) == "PNG"
		and data:byte(5) == 0x0D and data:byte(6) == 0x0A
		and data:byte(7) == 0x1A and data:byte(8) == 0x0A then
		return true, "png"
	end
	if data:byte(1) == 0xFF and data:byte(2) == 0xD8 then
		return true, "jpg"
	end
	if data:sub(1, 6) == "GIF87a" or data:sub(1, 6) == "GIF89a" then
		return true, "gif"
	end
	if data:sub(1, 4) == "RIFF" and data:sub(9, 12) == "WEBP" then
		return true, "webp"
	end
	if data:sub(1, 2) == "BM" then
		return true, "bmp"
	end
	if data:sub(1, 1) == "<" then
		local head = data:sub(1, 40):gsub("\n", " "):gsub("\r", "")
		return false, "HTML page: " .. head
	end

	return false, "unknown format: " .. data:sub(1, 4):gsub("%c", "?")
end

local function GetExtension(url, kind)
	local cleanURL = url:match("^[^?#]+") or url
	local extension = cleanURL:match("%.([%w]+)$")
	extension = extension and extension:lower()

	local allowed
	if kind == "audio" then
		allowed = { mp3 = true, ogg = true, wav = true, m4a = true, flac = true }
	else
		allowed = { png = true, jpg = true, jpeg = true, webp = true, gif = true, bmp = true }
	end

	if extension and allowed[extension] then
		return extension
	end
	return kind == "audio" and "mp3" or "png"
end

local function DownloadAsset(url, filename, label, isImage)
	assert(type(request) == "function", "request unavailable")
	assert(type(writefile) == "function", "writefile unavailable")
	assert(type(getcustomasset) == "function", "getcustomasset unavailable")

	if type(makefolder) == "function" then
		pcall(makefolder, CONFIG.FolderName)
	end

	-- Чистим только имя файла, папка остаётся
	local cleanName = filename:gsub("[/\\]", "_")
	cleanName = cleanName:gsub("^%a:", ""):gsub("^_+", "")

	local base, ext = cleanName:match("^(.*)%.([^.]+)$")
	local uniqueName = (base or cleanName)
		.. "_"
		.. HttpService:GenerateGUID(false):sub(1, 8)
		.. (ext and "." .. ext or "")

	local uniquePath = CONFIG.FolderName .. "/" .. uniqueName

	-- Фаза 1: скачивание
	local body, downloadErr = nil, "unknown"
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			local response = request({ Url = url, Method = "GET" })
			if not (response and response.Success
				and response.StatusCode >= 200
				and response.StatusCode < 300) then
				error("HTTP " .. tostring(response and response.StatusCode)
					.. " " .. tostring(response and response.StatusMessage or ""))
			end
			local b = response.Body
			if type(b) ~= "string" then b = tostring(b or "") end
			if #b == 0 then error("Empty response body") end
			return b
		end)
		if ok then body = result; break end
		downloadErr = tostring(result)
		warn(label .. " download attempt " .. attempt .. ": " .. downloadErr)
		if attempt < 3 then task.wait(0.5) end
	end
	if not body then error(label .. " download failed: " .. downloadErr) end

	-- Фаза 2: валидация картинки
	if isImage then
		local valid, detected = IsImageData(body)
		if not valid then
			error(label .. " invalid image: " .. tostring(detected))
		end
		if detected == "webp" then
			warn(label .. ": WEBP - may not render in Roblox")
		elseif detected == "gif" then
			warn(label .. ": GIF - only first frame renders")
		end
		local base2 = uniqueName:match("^(.*)%.[^.]+$") or uniqueName
		uniqueName = base2 .. "." .. detected
		uniquePath = CONFIG.FolderName .. "/" .. uniqueName
	end

	-- Фаза 3: запись в workspace/CONFIG.FolderName/
	local writeOk, writeErr = false, "unknown"
	for attempt = 1, 3 do
		local ok, err = pcall(writefile, uniquePath, body)
		if ok then writeOk = true; break end
		writeErr = tostring(err)
		warn(label .. " writefile attempt " .. attempt .. ": " .. writeErr)
		if attempt < 3 then task.wait(0.3) end
	end
	if not writeOk then
		error(label .. " writefile failed: " .. writeErr
			.. " | path: " .. uniquePath .. " | size: " .. #body)
	end

	if type(isfile) == "function" then
		local existsOk, exists = pcall(isfile, uniquePath)
		if existsOk and not exists then
			error(label .. " file missing after write: " .. uniquePath)
		end
	end

	-- Фаза 4: публикация (workspace-relative path)
	local asset, publishErr = nil, "unknown"
	for attempt = 1, 5 do
		local ok, result = pcall(getcustomasset, uniquePath)
		if ok and type(result) == "string" and #result > 0 then
			asset = result; break
		end
		publishErr = tostring(result)
		warn(label .. " getcustomasset attempt " .. attempt .. ": " .. publishErr)
		if attempt < 5 then task.wait(0.5) end
	end
	if not asset then
		error(label .. " getcustomasset failed: " .. publishErr
			.. " | path: " .. uniquePath .. " | size: " .. #body)
	end

	--print(label .. " OK -> " .. asset .. "  [" .. uniquePath .. "]")
	return asset
end

return function(args)
	CONFIG.FolderName = args[1]
	CONFIG.Title = args[2]
	
	local MusicURL = `https://raw.githubusercontent.com/dansi31/{args[3]:split("/")[1]}/refs/heads/main/{args[3]:split("/")[2]}`
	local Name = args[1] .. "-Sound"
	
	if type(makefolder) == "function" then
		pcall(makefolder, CONFIG.FolderName)
	end
	
	do
		local ok1, coreGui = pcall(function()
			return game:GetService("CoreGui")
		end)
		if ok1 and coreGui then
			local old = coreGui:FindFirstChild(Name)
			if old then old:Destroy() end
		end

		local playerGui = Player:FindFirstChild("PlayerGui")
		if playerGui then
			local old = playerGui:FindFirstChild(Name)
			if old then old:Destroy() end
		end

		local oldSound = SoundService:FindFirstChild(Name.."?type=rbx-sound-obj")
		if oldSound then oldSound:Destroy() end
	end

	--==================================================
	-- MUSIC TABLE
	--==================================================
	local function LoadMusicTable()
		assert(type(request) == "function", "request unavailable")
		assert(type(loadstring) == "function", "loadstring unavailable")

		local response = request({ Url = MusicURL, Method = "GET" })

		assert(
			response and response.Success
				and response.StatusCode >= 200 and response.StatusCode < 300,
			"Failed to download Music table (HTTP "
				.. tostring(response and response.StatusCode) .. ")"
		)

		local chunk, compileError = loadstring(response.Body)
		assert(type(chunk) == "function",
			"Invalid container.lua: " .. tostring(compileError))

		local ok, result = pcall(chunk)
		assert(ok and type(result) == "table",
			"container.lua error: " .. tostring(result))
		assert(next(result) ~= nil, "Music table is empty")

		for index, song in ipairs(result) do
			assert(type(song.Name) == "string", "Missing Name at " .. index)
			assert(type(song.IconLink) == "string", "Missing IconLink at " .. index)
			assert(type(song.MusicLink) == "string", "Missing MusicLink at " .. index)
		end

		return result
	end

	local Music = LoadMusicTable()

	local Cache = { Icons = {}, Audio = {} }

	--==================================================
	-- SCREEN GUI
	--==================================================
	local ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = Name
	ScreenGui.ResetOnSpawn = false
	ScreenGui.DisplayOrder = 20
	ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	ScreenGui.Parent = GetGuiParent()

	--==================================================
	-- HELPERS
	--==================================================
	local function Corner(object, radius)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, radius)
		c.Parent = object
		return c
	end

	local function AddStroke(object, color, thickness)
		local s = Instance.new("UIStroke")
		s.Color = color
		s.Thickness = thickness
		s.Parent = object
		return s
	end

	local function MakeLabel(parent, text, position, size, textSize, bold)
		local label = Instance.new("TextLabel")
		label.Position = position
		label.Size = size
		label.BackgroundTransparency = 1
		label.Text = text
		label.TextColor3 = Color3.fromRGB(245, 245, 250)
		label.TextSize = textSize
		label.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
		label.Parent = parent
		return label
	end

	local function MakeButton(parent, text, position, size, color, textSize)
		local button = Instance.new("TextButton")
		button.Position = position
		button.Size = size
		button.BackgroundColor3 = color or Color3.fromRGB(38, 38, 48)
		button.BorderSizePixel = 0
		button.Text = text
		button.TextColor3 = Color3.new(1, 1, 1)
		button.TextSize = textSize or 18
		button.Font = Enum.Font.GothamBold
		button.AutoButtonColor = true
		button.Active = true
		button.ZIndex = 5
		button.Parent = parent
		Corner(button, 8)
		return button
	end

	local function SetStatus(label, text)
		if label and label.Parent then
			label.Text = text
		end
	end

	local function MakeDraggable(frame, header, excludedButtons)
		local dragging, dragStart, startPosition = false, nil, nil

		local function IsInside(guiObject, position)
			local p = guiObject.AbsolutePosition
			local s = guiObject.AbsoluteSize
			return position.X >= p.X and position.X <= p.X + s.X
				and position.Y >= p.Y and position.Y <= p.Y + s.Y
		end

		header.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1
				and input.UserInputType ~= Enum.UserInputType.Touch then return end
			for _, button in ipairs(excludedButtons) do
				if button.Parent and IsInside(button, input.Position) then return end
			end
			dragging = true
			dragStart = input.Position
			startPosition = frame.Position
		end)

		UserInputService.InputChanged:Connect(function(input)
			if not dragging or not frame.Parent then return end
			if input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch then
				local delta = input.Position - dragStart
				frame.Position = UDim2.new(
					startPosition.X.Scale,
					startPosition.X.Offset + delta.X,
					startPosition.Y.Scale,
					startPosition.Y.Offset + delta.Y
				)
			end
		end)

		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
	end

	local function AddMinimize(frame, header, button, expandedSize)
		local minimized = false
		button.Activated:Connect(function()
			minimized = not minimized
			if minimized then
				for _, child in ipairs(frame:GetChildren()) do
					if child:IsA("GuiObject") and child ~= header then
						child.Visible = false
					end
				end
				frame.Size = UDim2.fromOffset(
					expandedSize.X.Offset, header.Size.Y.Offset)
				button.Text = "+"
			else
				frame.Size = expandedSize
				for _, child in ipairs(frame:GetChildren()) do
					if child:IsA("GuiObject") and child ~= header then
						child.Visible = true
					end
				end
				button.Text = "—"
			end
		end)
	end

	--==================================================
	-- SOUND
	--==================================================
	local Sound = Instance.new("Sound")
	Sound.Name = Name.."?type=rbx-sound-obj"
	Sound.Volume = 0.5
	Sound.Looped = false
	Sound.Parent = SoundService

	local Equalizer = Instance.new("EqualizerSoundEffect")
	Equalizer.Name = "Equalizer"
	Equalizer.LowGain = 0
	Equalizer.MidGain = 0
	Equalizer.HighGain = 0
	Equalizer.Parent = Sound

	--==================================================
	-- WINDOW 1: MUSIC LIBRARY
	--==================================================
	local Main = Instance.new("Frame")
	Main.Name = "MusicLibrary"
	Main.Size = UDim2.fromOffset(330, 440)
	Main.Position = UDim2.new(0.5, -355, 0.5, -220)
	Main.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	Main.BorderSizePixel = 0
	Main.ClipsDescendants = true
	Main.Parent = ScreenGui
	Corner(Main, 12)
	AddStroke(Main, Color3.fromRGB(85, 85, 105), 1.5)

	local MainHeader = Instance.new("Frame")
	MainHeader.Size = UDim2.new(1, 0, 0, 48)
	MainHeader.BackgroundColor3 = Color3.fromRGB(30, 30, 37)
	MainHeader.BorderSizePixel = 0
	MainHeader.ZIndex = 2
	MainHeader.Parent = Main

	local MainTitle = MakeLabel(MainHeader, CONFIG.Title,
		UDim2.fromOffset(12, 0), UDim2.new(1, -95, 1, 0), 16, true)
	MainTitle.TextXAlignment = Enum.TextXAlignment.Left
	MainTitle.ZIndex = 3

	local MainMinimize = MakeButton(MainHeader, "—",
		UDim2.new(1, -79, 0, 7), UDim2.fromOffset(32, 34),
		Color3.fromRGB(48, 48, 60), 20)
	local MainClose = MakeButton(MainHeader, "×",
		UDim2.new(1, -41, 0, 7), UDim2.fromOffset(34, 34),
		Color3.fromRGB(185, 55, 65), 25)

	local List = Instance.new("ScrollingFrame")
	List.Name = "MusicList"
	List.Position = UDim2.fromOffset(10, 58)
	List.Size = UDim2.new(1, -20, 1, -108)
	List.BackgroundTransparency = 1
	List.BorderSizePixel = 0
	List.ScrollBarThickness = 3
	List.ScrollBarImageColor3 = Color3.fromRGB(120, 120, 140)
	List.AutomaticCanvasSize = Enum.AutomaticSize.Y
	List.CanvasSize = UDim2.new(0, 0, 0, 0)
	List.Parent = Main

	local ListLayout = Instance.new("UIListLayout")
	ListLayout.Padding = UDim.new(0, 8)
	ListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ListLayout.Parent = List

	local MainStatus = MakeLabel(Main, "Choose a song",
		UDim2.new(0, 12, 1, -43), UDim2.new(1, -24, 0, 28), 12, false)
	MainStatus.TextColor3 = Color3.fromRGB(175, 175, 195)
	MainStatus.TextTruncate = Enum.TextTruncate.AtEnd

	AddMinimize(Main, MainHeader, MainMinimize, UDim2.fromOffset(330, 440))
	MainClose.Activated:Connect(function()
		Main:Destroy()
	end)

	--==================================================
	-- WINDOW 2: PLAYER
	--==================================================
	local PlayerWindow = Instance.new("Frame")
	PlayerWindow.Name = "MusicPlayer"
	PlayerWindow.Size = UDim2.fromOffset(360, 500)
	PlayerWindow.Position = UDim2.new(0.5, 5, 0.5, -250)
	PlayerWindow.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	PlayerWindow.BorderSizePixel = 0
	PlayerWindow.ClipsDescendants = true
	PlayerWindow.Parent = ScreenGui
	Corner(PlayerWindow, 12)
	AddStroke(PlayerWindow, Color3.fromRGB(85, 85, 105), 1.5)

	local PlayerHeader = Instance.new("Frame")
	PlayerHeader.Size = UDim2.new(1, 0, 0, 44)
	PlayerHeader.BackgroundColor3 = Color3.fromRGB(30, 30, 37)
	PlayerHeader.BorderSizePixel = 0
	PlayerHeader.ZIndex = 2
	PlayerHeader.Parent = PlayerWindow

	local PlayerHeaderTitle = MakeLabel(PlayerHeader, "Music Player",
		UDim2.fromOffset(14, 0), UDim2.new(1, -95, 1, 0), 17, true)
	PlayerHeaderTitle.TextXAlignment = Enum.TextXAlignment.Left
	PlayerHeaderTitle.ZIndex = 3

	local PlayerMinimize = MakeButton(PlayerHeader, "—",
		UDim2.new(1, -75, 0, 5), UDim2.fromOffset(30, 32),
		Color3.fromRGB(48, 48, 60), 20)
	local PlayerClose = MakeButton(PlayerHeader, "×",
		UDim2.new(1, -39, 0, 5), UDim2.fromOffset(32, 32),
		Color3.fromRGB(185, 55, 65), 23)

	AddMinimize(PlayerWindow, PlayerHeader, PlayerMinimize,
		UDim2.fromOffset(360, 500))
	PlayerClose.Activated:Connect(function()
		PlayerWindow:Destroy()
	end)

	local PlayerCover = Instance.new("ImageLabel")
	PlayerCover.Position = UDim2.fromOffset(16, 57)
	PlayerCover.Size = UDim2.fromOffset(66, 66)
	PlayerCover.BackgroundColor3 = Color3.fromRGB(42, 42, 52)
	PlayerCover.BorderSizePixel = 0
	PlayerCover.ScaleType = Enum.ScaleType.Crop
	PlayerCover.Parent = PlayerWindow
	Corner(PlayerCover, 9)

	local TrackName = MakeLabel(PlayerWindow, "Nothing playing",
		UDim2.fromOffset(94, 60), UDim2.new(1, -108, 0, 25), 15, true)
	TrackName.TextXAlignment = Enum.TextXAlignment.Left
	TrackName.TextTruncate = Enum.TextTruncate.AtEnd

	local TrackNumber = MakeLabel(PlayerWindow, CONFIG.Title,
		UDim2.fromOffset(94, 86), UDim2.new(1, -108, 0, 20), 11, false)
	TrackNumber.TextXAlignment = Enum.TextXAlignment.Left
	TrackNumber.TextColor3 = Color3.fromRGB(165, 165, 185)

	--==================================================
	-- VISUALIZER
	--==================================================
	local Visualizer = Instance.new("Frame")
	Visualizer.Position = UDim2.fromOffset(16, 130)
	Visualizer.Size = UDim2.new(1, -32, 0, 40)
	Visualizer.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
	Visualizer.BorderSizePixel = 0
	Visualizer.ClipsDescendants = true
	Visualizer.Parent = PlayerWindow
	Corner(Visualizer, 8)

	local Bars = {}
	for i = 1, 20 do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.new((i - 0.5) / 20, 0, 1, -4)
		bar.Size = UDim2.fromOffset(6, 4)
		bar.BackgroundColor3 = Color3.fromRGB(135, 105, 255)
		bar.BorderSizePixel = 0
		bar.Parent = Visualizer
		Corner(bar, 3)
		Bars[i] = bar
	end

	--==================================================
	-- SEEK BAR
	--==================================================
	local function FormatTime(seconds)
		seconds = math.max(0, math.floor(seconds or 0))
		return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
	end

	local SeekPanel = Instance.new("Frame")
	SeekPanel.Position = UDim2.fromOffset(16, 173)
	SeekPanel.Size = UDim2.new(1, -32, 0, 34)
	SeekPanel.BackgroundTransparency = 1
	SeekPanel.Parent = PlayerWindow

	local CurrentTimeLabel = MakeLabel(SeekPanel, "0:00",
		UDim2.fromOffset(0, 0), UDim2.fromOffset(65, 16), 11, false)
	CurrentTimeLabel.TextXAlignment = Enum.TextXAlignment.Left
	CurrentTimeLabel.TextColor3 = Color3.fromRGB(190, 190, 210)

	local TotalTimeLabel = MakeLabel(SeekPanel, "0:00",
		UDim2.new(1, -65, 0, 0), UDim2.fromOffset(65, 16), 11, false)
	TotalTimeLabel.TextXAlignment = Enum.TextXAlignment.Right
	TotalTimeLabel.TextColor3 = Color3.fromRGB(190, 190, 210)

	local SeekTrack = Instance.new("TextButton")
	SeekTrack.Position = UDim2.new(0, 0, 0, 23)
	SeekTrack.Size = UDim2.new(1, 0, 0, 6)
	SeekTrack.BackgroundColor3 = Color3.fromRGB(55, 55, 68)
	SeekTrack.BorderSizePixel = 0
	SeekTrack.Text = ""
	SeekTrack.AutoButtonColor = false
	SeekTrack.Active = true
	SeekTrack.ZIndex = 2
	SeekTrack.Parent = SeekPanel
	Corner(SeekTrack, 4)

	local SeekFill = Instance.new("Frame")
	SeekFill.Size = UDim2.new(0, 0, 1, 0)
	SeekFill.BackgroundColor3 = Color3.fromRGB(135, 105, 255)
	SeekFill.BorderSizePixel = 0
	SeekFill.Active = false
	SeekFill.ZIndex = 3
	SeekFill.Parent = SeekTrack
	Corner(SeekFill, 4)

	local SeekKnob = Instance.new("Frame")
	SeekKnob.Size = UDim2.fromOffset(12, 12)
	SeekKnob.AnchorPoint = Vector2.new(0.5, 0.5)
	SeekKnob.Position = UDim2.new(0, 0, 0.5, 0)
	SeekKnob.BackgroundColor3 = Color3.new(1, 1, 1)
	SeekKnob.BorderSizePixel = 0
	SeekKnob.Active = true
	SeekKnob.ZIndex = 4
	SeekKnob.Parent = SeekTrack
	Corner(SeekKnob, 6)

	local IsSeeking = false
	local SeekPreview = 0

	local function UpdateSeekVisual(alpha)
		alpha = math.clamp(alpha, 0, 1)
		SeekFill.Size = UDim2.new(alpha, 0, 1, 0)
		SeekKnob.Position = UDim2.new(alpha, 0, 0.5, 0)
	end

	local function SeekToX(x)
		local length = Sound.TimeLength
		local trackWidth = SeekTrack.AbsoluteSize.X
		if length <= 0 or trackWidth <= 0 then
			SetStatus(PlayerStatus, "Please wait until the audio is fully loaded!")
			return
		end
		local alpha = math.clamp(
			(x - SeekTrack.AbsolutePosition.X) / trackWidth, 0, 1)
		SeekPreview = alpha * length
		UpdateSeekVisual(alpha)
		CurrentTimeLabel.Text = FormatTime(SeekPreview)
		local ok, err = pcall(function() Sound.TimePosition = SeekPreview end)
		if not ok then warn("Seek failed:", err) end
	end

	local function BeginSeeking(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then return end
		if Sound.TimeLength <= 0 then
			SetStatus(PlayerStatus, "Please wait until the audio is fully loaded!")
			return
		end
		IsSeeking = true
		SeekToX(input.Position.X)
	end

	SeekTrack.InputBegan:Connect(BeginSeeking)
	SeekKnob.InputBegan:Connect(BeginSeeking)

	UserInputService.InputChanged:Connect(function(input)
		if not IsSeeking then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch then
			SeekToX(input.Position.X)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			IsSeeking = false
		end
	end)

	--==================================================
	-- CONTROLS
	--==================================================
	local PrevButton = MakeButton(PlayerWindow, "⏮",
		UDim2.fromOffset(84, 212), UDim2.fromOffset(42, 40))
	local PlayPauseButton = MakeButton(PlayerWindow, "▶",
		UDim2.fromOffset(134, 212), UDim2.fromOffset(42, 40),
		Color3.fromRGB(105, 75, 225))
	local StopButton = MakeButton(PlayerWindow, "■",
		UDim2.fromOffset(184, 212), UDim2.fromOffset(42, 40))
	local NextButton = MakeButton(PlayerWindow, "⏭",
		UDim2.fromOffset(234, 212), UDim2.fromOffset(42, 40))

	local PlayerStatus = MakeLabel(PlayerWindow, "Ready for playback",
		UDim2.new(0, 12, 0, 255), UDim2.new(1, -24, 0, 17), 11, false)
	PlayerStatus.TextColor3 = Color3.fromRGB(175, 175, 195)
	PlayerStatus.TextXAlignment = Enum.TextXAlignment.Center
	PlayerStatus.TextTruncate = Enum.TextTruncate.AtEnd

	--==================================================
	-- SLIDERS
	--==================================================
	local function CreateSlider(parent, y, sliderName,
		minimum, maximum, initialValue, step, callback)
		local Row = Instance.new("Frame")
		Row.Name = sliderName .. "Slider"
		Row.Position = UDim2.new(0, 16, 0, y)
		Row.Size = UDim2.new(1, -32, 0, 42)
		Row.BackgroundTransparency = 1
		Row.Parent = parent

		local SliderLabel = MakeLabel(Row, sliderName,
			UDim2.new(0, 0, 0, 0), UDim2.new(1, -60, 0, 17), 11, true)
		SliderLabel.TextXAlignment = Enum.TextXAlignment.Left
		SliderLabel.TextColor3 = Color3.fromRGB(190, 190, 210)

		local ValueLabel = MakeLabel(Row, "",
			UDim2.new(1, -60, 0, 0), UDim2.new(0, 60, 0, 17), 11, true)
		ValueLabel.TextXAlignment = Enum.TextXAlignment.Right

		local Track = Instance.new("Frame")
		Track.Position = UDim2.new(0, 0, 0, 25)
		Track.Size = UDim2.new(1, 0, 0, 6)
		Track.BackgroundColor3 = Color3.fromRGB(55, 55, 68)
		Track.BorderSizePixel = 0
		Track.Active = true
		Track.Parent = Row
		Corner(Track, 5)

		local Fill = Instance.new("Frame")
		Fill.Size = UDim2.new(0, 0, 1, 0)
		Fill.BackgroundColor3 = Color3.fromRGB(135, 105, 255)
		Fill.BorderSizePixel = 0
		Fill.Active = false
		Fill.Parent = Track
		Corner(Fill, 5)

		local Knob = Instance.new("Frame")
		Knob.Size = UDim2.fromOffset(12, 12)
		Knob.AnchorPoint = Vector2.new(0.5, 0.5)
		Knob.Position = UDim2.new(0, 0, 0.5, 0)
		Knob.BackgroundColor3 = Color3.new(1, 1, 1)
		Knob.BorderSizePixel = 0
		Knob.Active = true
		Knob.Parent = Track
		Corner(Knob, 6)

		local dragging = false

		local function Update(value)
			if step and step > 0 then
				value = math.floor(value / step + 0.5) * step
			end
			value = math.clamp(value, minimum, maximum)
			local alpha = (value - minimum) / (maximum - minimum)
			Fill.Size = UDim2.new(alpha, 0, 1, 0)
			Knob.Position = UDim2.new(alpha, 0, 0.5, 0)
			if sliderName == "VOLUME" then
				ValueLabel.Text = math.floor(value * 100 + 0.5) .. "%"
			else
				local rounded = value >= 0
					and math.floor(value + 0.5)
					or math.ceil(value - 0.5)
				ValueLabel.Text = string.format("%+d dB", rounded)
			end
			callback(value)
		end

		local function SetFromX(x)
			local width = Track.AbsoluteSize.X
			if width <= 0 then return end
			local alpha = math.clamp(
				(x - Track.AbsolutePosition.X) / width, 0, 1)
			Update(minimum + (maximum - minimum) * alpha)
		end

		local function BeginDrag(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				SetFromX(input.Position.X)
			end
		end

		Track.InputBegan:Connect(BeginDrag)
		Knob.InputBegan:Connect(BeginDrag)

		UserInputService.InputChanged:Connect(function(input)
			if dragging and (
				input.UserInputType == Enum.UserInputType.MouseMovement
					or input.UserInputType == Enum.UserInputType.Touch
				) then
				SetFromX(input.Position.X)
			end
		end)

		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)

		Update(initialValue)
		return Row
	end

	CreateSlider(PlayerWindow, 276, "VOLUME", 0, 1, 0.5, 0.01,
		function(value) Sound.Volume = value end)

	local EQTitle = MakeLabel(PlayerWindow, "EQUALIZER",
		UDim2.fromOffset(16, 319), UDim2.new(1, -32, 0, 18), 12, true)
	EQTitle.TextColor3 = Color3.fromRGB(190, 190, 210)

	CreateSlider(PlayerWindow, 338, "BASS", -12, 10, 0, 1,
		function(value) Equalizer.LowGain = value end)
	CreateSlider(PlayerWindow, 380, "MID", -12, 10, 0, 1,
		function(value) Equalizer.MidGain = value end)
	CreateSlider(PlayerWindow, 422, "TREBLE", -12, 10, 0, 1,
		function(value) Equalizer.HighGain = value end)

	--==================================================
	-- TRACK LOGIC
	--==================================================
	local CurrentIndex = 1
	local LoadToken = 0
	local HasTrackAsset = false
	local IsPaused = false

	local function UpdateTrackInfo(index)
		local song = Music[index]
		if not song then return end
		TrackName.Text = song.Name
		TrackNumber.Text = "TRACK " .. index .. " / " .. #Music
		PlayerCover.Image = Cache.Icons[index] or ""
	end

	local function PlayTrack(index)
		if #Music == 0 then
			SetStatus(MainStatus, "There are no songs")
			SetStatus(PlayerStatus, "There are no songs")
			return
		end

		index = ((index - 1) % #Music) + 1
		CurrentIndex = index
		LoadToken += 1
		local thisToken = LoadToken
		local song = Music[index]

		Sound:Stop()
		Sound.TimePosition = 0
		HasTrackAsset = false
		IsPaused = false
		IsSeeking = false

		UpdateTrackInfo(index)
		SetStatus(MainStatus, "Loading: " .. song.Name)
		SetStatus(PlayerStatus, "Loading audio...")
		PlayPauseButton.Text = "Ⅱ"
		UpdateSeekVisual(0)
		CurrentTimeLabel.Text = "0:00"
		TotalTimeLabel.Text = "0:00"

		task.spawn(function()
			local success, assetOrError = pcall(function()
				if Cache.Audio[index] then return Cache.Audio[index] end
				local extension = GetExtension(song.MusicLink, "audio")
				local filename = "audio_" .. index .. "." .. extension
				local asset = DownloadAsset(song.MusicLink, filename,
					"Audio[" .. index .. "]", false)
				Cache.Audio[index] = asset
				return asset
			end)

			if thisToken ~= LoadToken then return end

			if not success then
				SetStatus(MainStatus, "Audio loading error")
				SetStatus(PlayerStatus, "Failed: "
					.. tostring(assetOrError):sub(1, 60))
				PlayPauseButton.Text = "▶"
				warn("Audio failed:", song.Name, assetOrError)
				return
			end

			if not ScreenGui.Parent then return end

			Sound.SoundId = assetOrError
			Sound.TimePosition = 0
			local played, playError = pcall(function() Sound:Play() end)

			if played then
				HasTrackAsset = true
				IsPaused = false
				SetStatus(MainStatus, "▶ " .. song.Name)
				SetStatus(PlayerStatus, "Currently playing")
				PlayPauseButton.Text = "Ⅱ"
			else
				SetStatus(MainStatus, "Playback error")
				SetStatus(PlayerStatus, "Failed to launch")
				PlayPauseButton.Text = "▶"
				warn("Playback failed:", playError)
			end
		end)
	end

	local function NextTrack()
		if #Music > 0 then PlayTrack(CurrentIndex + 1) end
	end

	local function PreviousTrack()
		if #Music > 0 then PlayTrack(CurrentIndex - 1) end
	end

	PrevButton.Activated:Connect(PreviousTrack)
	NextButton.Activated:Connect(NextTrack)

	PlayPauseButton.Activated:Connect(function()
		if Sound.IsPlaying then
			Sound:Pause()
			IsPaused = true
			PlayPauseButton.Text = "▶"
			SetStatus(MainStatus, "Paused")
			SetStatus(PlayerStatus, "Playback has been paused")
		elseif IsPaused and HasTrackAsset then
			Sound:Resume()
			IsPaused = false
			PlayPauseButton.Text = "Ⅱ"
			SetStatus(MainStatus, "▶ " .. Music[CurrentIndex].Name)
			SetStatus(PlayerStatus, "Currently playing")
		elseif HasTrackAsset then
			Sound.TimePosition = 0
			Sound:Play()
			IsPaused = false
			PlayPauseButton.Text = "Ⅱ"
			SetStatus(MainStatus, "▶ " .. Music[CurrentIndex].Name)
			SetStatus(PlayerStatus, "Currently playing")
		else
			PlayTrack(CurrentIndex)
		end
	end)

	StopButton.Activated:Connect(function()
		LoadToken += 1
		Sound:Stop()
		Sound.TimePosition = 0
		IsPaused = false
		IsSeeking = false
		PlayPauseButton.Text = "▶"
		SetStatus(MainStatus, "Playback has been stopped")
		SetStatus(PlayerStatus, "Stopped")
	end)

	Sound.Ended:Connect(function()
		if #Music > 1 then
			NextTrack()
		else
			HasTrackAsset = false
			IsPaused = false
			PlayPauseButton.Text = "▶"
			SetStatus(MainStatus, "The song ended")
			SetStatus(PlayerStatus, "Playback is complete")
		end
	end)

	--==================================================
	-- SONG LIST
	--==================================================
	for index, song in ipairs(Music) do
		local songIndex = index
		local songData = song

		local SongButton = Instance.new("TextButton")
		SongButton.Name = "Song_" .. songIndex
		SongButton.Size = UDim2.new(1, -4, 0, 66)
		SongButton.BackgroundColor3 = Color3.fromRGB(35, 35, 44)
		SongButton.BorderSizePixel = 0
		SongButton.Text = ""
		SongButton.LayoutOrder = songIndex
		SongButton.Parent = List
		Corner(SongButton, 9)

		local Icon = Instance.new("ImageLabel")
		Icon.Position = UDim2.new(0, 8, 0.5, -25)
		Icon.Size = UDim2.fromOffset(50, 50)
		Icon.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
		Icon.BorderSizePixel = 0
		Icon.ScaleType = Enum.ScaleType.Crop
		Icon.Parent = SongButton
		Corner(Icon, 7)

		local SongTitle = MakeLabel(SongButton, songData.Name,
			UDim2.new(0, 68, 0, 0), UDim2.new(1, -78, 1, 0), 14, true)
		SongTitle.TextXAlignment = Enum.TextXAlignment.Left
		SongTitle.TextTruncate = Enum.TextTruncate.AtEnd

		task.spawn(function()
			task.wait((songIndex - 1) * 0.15)

			local success, result = pcall(function()
				if Cache.Icons[songIndex] then return Cache.Icons[songIndex] end
				local extension = GetExtension(songData.IconLink, "image")
				local filename = "icon_" .. songIndex .. "." .. extension
				local asset = DownloadAsset(songData.IconLink, filename,
					"Icon[" .. songIndex .. "]", true)
				Cache.Icons[songIndex] = asset
				return asset
			end)

			if success and type(result) == "string" and #result > 0 then
				if Icon.Parent then
					Icon.Image = result
				end
				if CurrentIndex == songIndex and PlayerCover.Parent then
					PlayerCover.Image = result
				end
			else
				warn("Icon[" .. songIndex .. "] failed:",
					songData.Name, tostring(result))
			end
		end)

		SongButton.Activated:Connect(function()
			PlayTrack(songIndex)
		end)
	end

	--==================================================
	-- VISUALIZER LOOP
	--==================================================
	local VisualizerConnection
	VisualizerConnection = RunService.RenderStepped:Connect(function()
		if not PlayerWindow.Parent then
			VisualizerConnection:Disconnect()
			return
		end
		local loudness = 0
		if Sound.IsPlaying then
			loudness = math.clamp(Sound.PlaybackLoudness / 500, 0, 1)
		end
		local now = os.clock()
		for i, bar in ipairs(Bars) do
			local wave = math.abs(math.sin(now * 5 + i * 0.8))
			local height = 4 + loudness * wave * 30
			if not Sound.IsPlaying then height = 4 end
			bar.Size = UDim2.fromOffset(6, height)
		end
		local duration = Sound.TimeLength
		local position = Sound.TimePosition
		TotalTimeLabel.Text = FormatTime(duration)
		if not IsSeeking then
			CurrentTimeLabel.Text = FormatTime(position)
			if duration > 0 then
				UpdateSeekVisual(position / duration)
			else
				UpdateSeekVisual(0)
			end
		end
	end)

	MakeDraggable(Main, MainHeader, {MainMinimize, MainClose})
	MakeDraggable(PlayerWindow, PlayerHeader, {PlayerMinimize, PlayerClose})

	print("VIBECORE SOUND + MUSIC PLAYER loaded")
	print("  Folder: " .. CONFIG.FolderName)
	print("  Title:  " .. CONFIG.Title)

	loadstring(game:HttpGet("https://github.com/dansi31/Notificate/raw/refs/heads/main/source.lua"))()("DN")
end
