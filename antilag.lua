

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

-- ===== PENGATURAN (ubah sesuai selera) =====
local CONFIG = {
	ForceOnAllDevices = false, -- true = aktif juga di PC (untuk tes)
	ShowUI = true,             -- tampilkan tombol OPT dan panel saklar
	QualityLevel = 1,          -- 1 (paling ringan) sampai 10
	FrameBudgetMs = 2,         -- waktu maksimal per frame untuk memproses (ms)
	DebugPrint = false,        -- cetak jumlah objek yang diproses ke Output

	-- Keadaan awal tiap fitur (bisa diubah lewat UI saat bermain)
	Defaults = {
		quality = true,   -- grafis ke level terendah
		shadows = true,   -- matikan shadow
		lighting = true,  -- matikan fog dan pantulan lingkungan
		terrain = true,   -- air dan dekorasi terrain disederhanakan
		post = true,      -- Bloom, Blur, SunRays, DepthOfField, Atmosphere
		particles = true, -- Particle, Trail, Smoke, Fire, Sparkles
		materials = true, -- part jadi SmoothPlastic, tanpa reflectance
		mesh = true,      -- RenderFidelity = Performance
		hide = true,      -- part tembus (CanCollide=false) jadi transparan
	},

	-- PERMANEN: menghapus SurfaceAppearance tidak bisa dikembalikan lewat UI
	RemoveSurfaceAppearance = false,

	-- Pengecualian
	ExcludeTag = "NoOptimize",
	ExcludeNames = {},         -- contoh: {"Grass", "Flower", "Door"}
}
-- ===========================================

local isMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
if not isMobile and not CONFIG.ForceOnAllDevices then
	return
end

if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- ---------- Daftar fitur ----------
local FEATURES = {
	{ key = "quality",   label = "Grafis rendah",          objects = false },
	{ key = "shadows",   label = "Shadow",                 objects = true },
	{ key = "lighting",  label = "Lighting ringan",        objects = false },
	{ key = "terrain",   label = "Air & terrain",          objects = false },
	{ key = "post",      label = "Efek layar & atmosfer",  objects = true },
	{ key = "particles", label = "Particle & trail",       objects = true },
	{ key = "materials", label = "Material polos",         objects = true },
	{ key = "mesh",      label = "Mesh ringan",            objects = true },
	{ key = "hide",      label = "Part tembus transparan", objects = true },
}

local OBJECT_FEATURE = {}
local flags = {}
for _, f in ipairs(FEATURES) do
	OBJECT_FEATURE[f.key] = f.objects
	flags[f.key] = CONFIG.Defaults[f.key] ~= false
end

local active = true -- saklar utama

local function eff(key)
	return active and flags[key]
end

-- ---------- Nilai asli (untuk restore) ----------
local function safeGet(inst, prop)
	local ok, value = pcall(function()
		return inst[prop]
	end)
	if ok then
		return value
	end
	return nil
end

local function trySet(inst, prop, value)
	pcall(function()
		inst[prop] = value
	end)
end

local terrain = Workspace:FindFirstChildOfClass("Terrain")
local G = {
	quality = safeGet(settings().Rendering, "QualityLevel"),
	shadows = Lighting.GlobalShadows,
	fogEnd = Lighting.FogEnd,
	specular = safeGet(Lighting, "EnvironmentSpecularScale"),
}
if terrain then
	G.decoration = safeGet(terrain, "Decoration")
	G.waveSize = safeGet(terrain, "WaterWaveSize")
	G.waveSpeed = safeGet(terrain, "WaterWaveSpeed")
	G.reflectance = safeGet(terrain, "WaterReflectance")
end

-- Pengaturan global (murah, langsung diterapkan)
local function applyGlobal()
	if G.quality ~= nil then
		trySet(settings().Rendering, "QualityLevel", eff("quality") and CONFIG.QualityLevel or G.quality)
	end

	Lighting.GlobalShadows = if eff("shadows") then false else G.shadows

	if eff("lighting") then
		Lighting.FogEnd = 1e6
		if G.specular ~= nil then
			trySet(Lighting, "EnvironmentSpecularScale", 0)
		end
	else
		Lighting.FogEnd = G.fogEnd
		if G.specular ~= nil then
			trySet(Lighting, "EnvironmentSpecularScale", G.specular)
		end
	end

	if terrain then
		local on = eff("terrain")
		if G.decoration ~= nil then
			trySet(terrain, "Decoration", if on then false else G.decoration)
		end
		if G.waveSize ~= nil then
			trySet(terrain, "WaterWaveSize", if on then 0 else G.waveSize)
		end
		if G.waveSpeed ~= nil then
			trySet(terrain, "WaterWaveSpeed", if on then 0 else G.waveSpeed)
		end
		if G.reflectance ~= nil then
			trySet(terrain, "WaterReflectance", if on then 0 else G.reflectance)
		end
	end
end

local POST_EFFECTS = {
	BloomEffect = true,
	BlurEffect = true,
	SunRaysEffect = true,
	DepthOfFieldEffect = true,
}

local PARTICLES = {
	ParticleEmitter = true,
	Trail = true,
	Smoke = true,
	Fire = true,
	Sparkles = true,
}

local excludeNames = {}
for _, name in ipairs(CONFIG.ExcludeNames) do
	excludeNames[name] = true
end

local function isExcluded(obj)
	local cur = obj
	while cur and cur ~= Workspace and cur ~= Lighting and cur ~= game do
		if excludeNames[cur.Name]
			or cur:GetAttribute("NoOptimize") == true
			or CollectionService:HasTag(cur, CONFIG.ExcludeTag) then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function isInCharacter(obj)
	local model = obj:FindFirstAncestorOfClass("Model")
	while model do
		if model:FindFirstChildOfClass("Humanoid") then
			return true
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return false
end

local function isRelevant(obj)
	local cls = obj.ClassName
	if PARTICLES[cls] or POST_EFFECTS[cls] or cls == "Atmosphere" then
		return true
	end
	if cls == "SurfaceAppearance" then
		return CONFIG.RemoveSurfaceAppearance
	end
	return cls ~= "Terrain" and obj:IsA("BasePart")
end

local orig = setmetatable({}, { __mode = "k" }) 

local function setProp(obj, key, wantOn, newValue)
	local saved = orig[obj]
	if wantOn then
		if saved == nil then
			saved = {}
			orig[obj] = saved
		end
		if saved[key] == nil then
			saved[key] = obj[key]
			obj[key] = newValue
		end
	elseif saved ~= nil and saved[key] ~= nil then
		obj[key] = saved[key]
		saved[key] = nil
	end
end

local function sync(obj)
	local cls = obj.ClassName
	local excluded = active and isExcluded(obj)

	if cls == "Atmosphere" then
		local on = eff("post") and not excluded
		setProp(obj, "Density", on, 0)
		setProp(obj, "Haze", on, 0)
	elseif POST_EFFECTS[cls] then
		setProp(obj, "Enabled", eff("post") and not excluded, false)
	elseif PARTICLES[cls] then
		setProp(obj, "Enabled", eff("particles") and not excluded, false)
	elseif cls == "SurfaceAppearance" then
		if active and not excluded then
			obj:Destroy()
		end
	else
		local ok = not excluded
		setProp(obj, "CastShadow", eff("shadows") and ok, false)

		local mat = eff("materials") and ok
		setProp(obj, "Material", mat, Enum.Material.SmoothPlastic)
		setProp(obj, "Reflectance", mat, 0)

		if cls == "MeshPart" then
			setProp(obj, "RenderFidelity", eff("mesh") and ok, Enum.RenderFidelity.Performance)
		end

		local hide = eff("hide") and ok and not obj.CanCollide and not isInCharacter(obj)
		setProp(obj, "Transparency", hide, 1)
	end
end

local queue, head, tail = {}, 1, 0
local processed = setmetatable({}, { __mode = "k" }) 
local version = 1
local connection = nil
local budget = CONFIG.FrameBudgetMs / 1000
local batchCount = 0

local setStatus = function(_) end 

local function step()
	local deadline = os.clock() + budget
	local n = 0
	while head <= tail do
		local obj = queue[head]
		queue[head] = nil
		head += 1
		if obj and processed[obj] ~= version and isRelevant(obj) then
			processed[obj] = version
			sync(obj)
			batchCount += 1
		end
		n += 1
		if n % 32 == 0 and os.clock() >= deadline then
			return
		end
	end
	
	queue, head, tail = {}, 1, 0
	if CONFIG.DebugPrint and batchCount > 0 then
		print(("[MobileOptimizer v1.2.2] %d objek diproses"):format(batchCount))
	end
	batchCount = 0
	if connection then
		connection:Disconnect()
		connection = nil
	end
	setStatus("Selesai")
end

local function ensureRunning()
	if not connection then
		connection = RunService.Heartbeat:Connect(step)
		setStatus("Memproses...")
	end
end

-- Scan ulang seluruh objek (dipecah per frame oleh step)
local function rescan()
	local list = Workspace:GetDescendants()
	for _, obj in ipairs(Lighting:GetDescendants()) do
		list[#list + 1] = obj
	end
	queue, head, tail = list, 1, #list
	if tail > 0 then
		ensureRunning()
	end
end

local rescanPending = false
local function scheduleRescan()
	version += 1
	if rescanPending then
		return
	end
	rescanPending = true
	task.delay(0.25, function() 
		rescanPending = false
		rescan()
	end)
end

local function onAdded(obj)
	if isRelevant(obj) then
		tail += 1
		queue[tail] = obj
		ensureRunning()
	end
end

-- ---------- UI ----------
local rows = {}

local function refreshUI()
	for _, r in ipairs(rows) do
		local on = r.get()
		r.button.BackgroundColor3 = on and Color3.fromRGB(46, 150, 90) or Color3.fromRGB(80, 80, 88)
		r.button.BackgroundTransparency = (r.dependsOnMaster and not active) and 0.6 or 0.1
		r.button.Text = (on and "ON   " or "OFF  ") .. r.label
	end
end

local function onToggle(key)
	if key then
		flags[key] = not flags[key]
	else
		active = not active
	end
	applyGlobal()
	refreshUI()
	if key == nil or OBJECT_FEATURE[key] then
		scheduleRescan()
	end
end

local function buildUI()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "MobileOptimizerUI"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50

	local openBtn = Instance.new("TextButton")
	openBtn.Name = "OpenButton"
	openBtn.Size = UDim2.fromOffset(44, 44)
	openBtn.AnchorPoint = Vector2.new(0, 0.5)
	openBtn.Position = UDim2.new(0, 12, 0.5, 0)
	openBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	openBtn.BackgroundTransparency = 0.3
	openBtn.TextColor3 = Color3.new(1, 1, 1)
	openBtn.Font = Enum.Font.GothamBold
	openBtn.TextSize = 13
	openBtn.Text = "OPT"
	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(0, 10)
	c1.Parent = openBtn
	openBtn.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Visible = false
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 66, 0.5, 0)
	panel.Size = UDim2.new(0, 230, 0.75, 0)
	panel.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	panel.BackgroundTransparency = 0.1
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(0, 10)
	c2.Parent = panel
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(230, 340)
	limit.Parent = panel
	panel.Parent = gui

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.new(0, 6, 0, 6)
	list.Size = UDim2.new(1, -12, 1, -34)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local status = Instance.new("TextLabel")
	status.Position = UDim2.new(0, 6, 1, -26)
	status.Size = UDim2.new(1, -12, 0, 22)
	status.BackgroundTransparency = 1
	status.TextColor3 = Color3.fromRGB(190, 190, 200)
	status.Font = Enum.Font.Gotham
	status.TextSize = 12
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.Text = "Memproses..."
	status.Parent = panel
	setStatus = function(text)
		status.Text = text
	end

	local function makeRow(order, label, get, onClick, dependsOnMaster)
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = order
		btn.Size = UDim2.new(1, -8, 0, 32)
		btn.Font = Enum.Font.GothamMedium
		btn.TextSize = 14
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.TextXAlignment = Enum.TextXAlignment.Left
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 10)
		pad.Parent = btn
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = btn
		btn.Activated:Connect(onClick)
		btn.Parent = list
		rows[#rows + 1] = {
			button = btn,
			label = label,
			get = get,
			dependsOnMaster = dependsOnMaster,
		}
	end

	makeRow(0, "Optimasi (semua)", function()
		return active
	end, function()
		onToggle(nil)
	end, false)

	for i, f in ipairs(FEATURES) do
		local key = f.key
		makeRow(i, f.label, function()
			return flags[key]
		end, function()
			onToggle(key)
		end, true)
	end

	openBtn.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)

	refreshUI()
	gui.Parent = playerGui
end

applyGlobal()

if CONFIG.ShowUI then
	buildUI()
end

rescan()
Workspace.DescendantAdded:Connect(onAdded)
Lighting.DescendantAdded:Connect(onAdded)
