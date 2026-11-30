
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local StarterGui = game:GetService("StarterGui")
local Stats = game:GetService("Stats")

-- ===== PENGATURAN (ubah sesuai selera) =====
local CONFIG = {
	ForceOnAllDevices = false,  -- true = aktif juga di PC (untuk tes)
	ShowUI = true,              -- tampilkan tombol dan panel
	ButtonImageId = 112357232258247, -- ID gambar (Image asset) untuk tombol buka
	QualityLevel = 1,           -- level grafis awal, 1 (paling ringan) sampai 10
	FrameBudgetMs = 2,          -- waktu maksimal per frame untuk memproses (ms)
	DebugPrint = false,         -- cetak jumlah objek yang diproses ke Output
	BillboardMaxDistance = 120, -- jarak maksimal BillboardGui digambar (stud)
	AutoFpsThreshold = 25,      -- mode otomatis aktif jika FPS di bawah angka ini

	-- Keadaan awal tiap fitur (bisa diubah lewat UI saat bermain)
	Defaults = {
		quality = true,   -- grafis ke level yang dipilih
		shadows = true,   -- matikan shadow
		lighting = true,  -- matikan fog dan pantulan lingkungan
		terrain = true,   -- air dan dekorasi terrain disederhanakan
		post = true,      -- Bloom, Blur, SunRays, DepthOfField, ColorCorrection, Clouds, Atmosphere
		particles = true, -- Particle, Trail, Smoke, Fire, Sparkles, Beam, Highlight
		materials = true, -- part jadi SmoothPlastic, tanpa reflectance
		mesh = true,      -- RenderFidelity = Performance
		hide = true,      -- part tembus (CanCollide=false) jadi transparan
		decals = false,   -- decal dan texture disembunyikan
		ui3d = true,      -- BillboardGui jauh tidak digambar
		nametag = false,  -- nama dan bar HP karakter disembunyikan
		coregui = false,  -- matikan chat dan player list bawaan
		pbr = false,      -- hapus tekstur PBR (PERMANEN sampai masuk ulang)
		auto = false,     -- pindah ke preset Hemat jika FPS rendah terus
	},

	-- Pengecualian
	ExcludeTag = "NoOptimize",
	ExcludeNames = {},          -- contoh: {"Grass", "Flower", "Door"}
}
-- ===========================================

local VERSION = "1.3.6"

local isMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
if not isMobile and not CONFIG.ForceOnAllDevices then
	return
end

-- Cegah salinan ganda
if _G.__MobileOptimizer then
	warn("[MobileOptimizer] Sudah ada salinan yang berjalan (v" .. tostring(_G.__MobileOptimizer)
		.. "). Salinan ini dihentikan. Hapus script MobileOptimizer yang ganda.")
	return
end
_G.__MobileOptimizer = VERSION

if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- ---------- Daftar fitur ----------
local G_VISUAL, G_OBJECT, G_OTHER = "Grafis & cahaya", "Objek", "Lainnya"

local FEATURES = {
	{ key = "quality",   group = G_VISUAL, label = "Grafis rendah",         desc = "Turunkan level grafis Roblox",       objects = false },
	{ key = "shadows",   group = G_VISUAL, label = "Shadow",                desc = "Matikan bayangan",                   objects = true },
	{ key = "lighting",  group = G_VISUAL, label = "Lighting ringan",       desc = "Tanpa kabut dan pantulan",           objects = false },
	{ key = "terrain",   group = G_VISUAL, label = "Air & terrain",         desc = "Air datar, tanpa rumput",            objects = false },
	{ key = "post",      group = G_VISUAL, label = "Efek layar & atmosfer", desc = "Bloom, blur, awan, atmosfer",        objects = true },
	{ key = "particles", group = G_OBJECT, label = "Particle & efek",       desc = "Particle, trail, beam, highlight",   objects = true },
	{ key = "materials", group = G_OBJECT, label = "Material polos",        desc = "Tanpa pantulan material",            objects = true },
	{ key = "mesh",      group = G_OBJECT, label = "Mesh ringan",           desc = "Detail mesh diturunkan",             objects = true },
	{ key = "hide",      group = G_OBJECT, label = "Part tembus transparan", desc = "Part tanpa tabrakan disembunyikan",  objects = true },
	{ key = "decals",    group = G_OBJECT, label = "Decal & texture",       desc = "Sembunyikan decal dan texture",      objects = true },
	{ key = "ui3d",      group = G_OBJECT, label = "Billboard jauh",        desc = "Label 3D jauh tidak digambar",       objects = true },
	{ key = "nametag",   group = G_OBJECT, label = "Nama & bar HP",         desc = "Sembunyikan nama di atas kepala",    objects = true },
	{ key = "coregui",   group = G_OTHER,  label = "Chat & player list",    desc = "Matikan chat dan daftar pemain",     objects = false },
	{ key = "pbr",       group = G_OTHER,  label = "Tekstur PBR",           desc = "Hapus tekstur PBR (permanen)",       objects = true, warn = true },
	{ key = "auto",      group = G_OTHER,  label = "Mode otomatis",         desc = "Pakai preset Hemat jika FPS rendah", objects = false },
}

local PRESETS = {
	{
		name = "Hemat",
		level = 1,
		flags = {
			quality = true, shadows = true, lighting = true, terrain = true, post = true,
			particles = true, materials = true, mesh = true, hide = true, decals = true,
			ui3d = true, nametag = false, coregui = false, pbr = false,
		},
	},
	{
		name = "Seimbang",
		level = 3,
		flags = {
			quality = true, shadows = true, lighting = true, terrain = true, post = true,
			particles = true, materials = false, mesh = true, hide = false, decals = false,
			ui3d = true, nametag = false, coregui = false, pbr = false,
		},
	},
	{
		name = "Cantik",
		level = 8,
		flags = {
			quality = true, shadows = false, lighting = false, terrain = false, post = false,
			particles = false, materials = false, mesh = false, hide = false, decals = false,
			ui3d = true, nametag = false, coregui = false, pbr = false,
		},
	},
}

local OBJECT_FEATURE = {}
local flags = {}
for _, f in ipairs(FEATURES) do
	OBJECT_FEATURE[f.key] = f.objects
	flags[f.key] = CONFIG.Defaults[f.key] == true
end

local active = true -- saklar utama

local function eff(key)
	return active and flags[key]
end

-- Informasi yang ditampilkan di tab Statistik
local totalProcessed = 0
local totalErrors = 0
local lastEvent = "-"

-- ---------- Pengaturan global ----------
local function trySet(inst, prop, value)
	pcall(function()
		inst[prop] = value
	end)
end

local function resolveQuality(n)
	for _, item in ipairs(Enum.QualityLevel:GetEnumItems()) do
		if item.Value == n then
			return item
		end
	end
	return Enum.QualityLevel.Level01
end

local qualityLevel = math.clamp(CONFIG.QualityLevel, 1, 10)
local qualityTarget = resolveQuality(qualityLevel)
local terrain = Workspace:FindFirstChildOfClass("Terrain")

-- Nilai asli global (kunci berupa string). Restore hanya dilakukan jika
-- nilai saat ini masih sama dengan yang kita pasang.
local GSaved = {}

local function syncGlobal(id, inst, prop, on, newValue)
	local readable, cur = pcall(function()
		return inst[prop]
	end)
	if not readable then
		return
	end
	if on then
		if cur ~= newValue then
			GSaved[id] = cur
			trySet(inst, prop, newValue)
		end
	else
		local old = GSaved[id]
		if old ~= nil then
			GSaved[id] = nil
			if cur == newValue then
				trySet(inst, prop, old)
			end
		end
	end
end

local function restoreQuality()
	syncGlobal("quality", settings().Rendering, "QualityLevel", false, qualityTarget)
end

-- Chat dan player list bawaan Roblox
local CORE_TYPES = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat }
local CSaved = {}

local function applyCoreGui()
	local on = eff("coregui")
	for _, coreType in ipairs(CORE_TYPES) do
		local readable, cur = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, coreType)
		if readable then
			if on then
				if cur then
					CSaved[coreType] = true -- hanya yang kita matikan sendiri
					pcall(StarterGui.SetCoreGuiEnabled, StarterGui, coreType, false)
				end
			elseif CSaved[coreType] then
				CSaved[coreType] = nil
				if not cur then
					pcall(StarterGui.SetCoreGuiEnabled, StarterGui, coreType, true)
				end
			end
		end
	end
end

-- Mode otomatis: pantau FPS, pindah ke preset Hemat sekali jika terus rendah
local applyPreset -- diisi di bagian UI
local autoConn = nil

local function stopAuto()
	if autoConn then
		autoConn:Disconnect()
		autoConn = nil
	end
end

local function startAuto()
	if autoConn then
		return
	end
	local frames, acc, windows, low = 0, 0, 0, 0
	autoConn = RunService.Heartbeat:Connect(function(dt)
		frames += 1
		acc += dt
		if acc < 5 then
			return
		end
		local fps = frames / acc
		frames, acc = 0, 0
		windows += 1
		if windows == 1 then
			return -- abaikan 5 detik pertama (game masih memuat)
		end
		if fps < CONFIG.AutoFpsThreshold then
			low += 1
			if low >= 2 then
				stopAuto()
				flags.auto = false
				lastEvent = ("Otomatis: preset Hemat aktif (FPS %d)"):format(math.floor(fps + 0.5))
				if applyPreset then
					applyPreset(PRESETS[1])
				end
			end
		else
			low = 0
		end
	end)
end

local function applyGlobal()
	syncGlobal("quality", settings().Rendering, "QualityLevel", eff("quality"), qualityTarget)
	syncGlobal("shadows", Lighting, "GlobalShadows", eff("shadows"), false)

	local light = eff("lighting")
	syncGlobal("fog", Lighting, "FogEnd", light, 1e6)
	syncGlobal("specular", Lighting, "EnvironmentSpecularScale", light, 0)

	if terrain then
		local on = eff("terrain")
		syncGlobal("t_decoration", terrain, "Decoration", on, false)
		syncGlobal("t_waveSize", terrain, "WaterWaveSize", on, 0)
		syncGlobal("t_waveSpeed", terrain, "WaterWaveSpeed", on, 0)
		syncGlobal("t_reflect", terrain, "WaterReflectance", on, 0)
	end

	applyCoreGui()

	if eff("auto") then
		startAuto()
	else
		stopAuto()
	end
end

-- ---------- Optimasi per objek ----------
local POST_EFFECTS = {
	BloomEffect = true,
	BlurEffect = true,
	SunRaysEffect = true,
	DepthOfFieldEffect = true,
	ColorCorrectionEffect = true,
	Clouds = true,
}

local PARTICLES = {
	ParticleEmitter = true,
	Trail = true,
	Smoke = true,
	Fire = true,
	Sparkles = true,
	Beam = true,
	Highlight = true,
}

local excludeNames = {}
for _, name in ipairs(CONFIG.ExcludeNames) do
	excludeNames[name] = true
end

-- Objek dikecualikan jika dirinya atau salah satu induknya ditandai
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

-- Bagian dari karakter? (agar aksesori, badan, dan wajah tidak ikut hilang)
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
	if PARTICLES[cls] or POST_EFFECTS[cls] then
		return true
	end
	if cls == "Atmosphere" or cls == "BillboardGui" or cls == "SurfaceAppearance"
		or cls == "Decal" or cls == "Texture" or cls == "Humanoid" then
		return true
	end
	return cls ~= "Terrain" and obj:IsA("BasePart")
end

--[[
  Nilai asli disimpan sebagai Attribute di objek itu sendiri:
    MO_<NamaProperti> = nilai asli
    MO_touched        = penanda bahwa objek pernah diubah
  Attribute ikut hidup dan mati bersama objeknya. Perubahan Attribute di
  client tidak direplikasi ke server.

  wantOn = true  : pasang newValue. Jika nilai saat ini berbeda dari newValue
                   (pertama kali, atau game mengubahnya), simpan nilai saat
                   ini sebagai nilai asli lalu pasang newValue.
  wantOn = false : kembalikan nilai asli, hanya jika nilai saat ini masih
                   newValue (belum diubah game).
]]
local MARK = "MO_touched"

local ATTR = setmetatable({}, {
	__index = function(t, key)
		local name = "MO_" .. key
		t[key] = name
		return name
	end,
})

-- Attribute tidak mendukung Enum, jadi disimpan sebagai nama (string)
local ENUM_OF = {
	Material = Enum.Material,
	RenderFidelity = Enum.RenderFidelity,
	DisplayDistanceType = Enum.HumanoidDisplayDistanceType,
}

local function setProp(obj, key, wantOn, newValue, touched)
	local attr = ATTR[key]
	if wantOn then
		local cur = obj[key]
		if cur ~= newValue then
			if ENUM_OF[key] then
				obj:SetAttribute(attr, cur.Name)
			elseif cur == math.huge then
				obj:SetAttribute(attr, "inf") -- tak terhingga disimpan sebagai teks
			else
				obj:SetAttribute(attr, cur)
			end
			obj:SetAttribute(MARK, true)
			obj[key] = newValue
		end
	elseif touched then
		local old = obj:GetAttribute(attr)
		if old ~= nil then
			obj:SetAttribute(attr, nil)
			if obj[key] == newValue then
				local enumType = ENUM_OF[key]
				if enumType then
					old = enumType[old]
				elseif old == "inf" then
					old = math.huge
				end
				obj[key] = old
			end
		end
	end
end

-- Samakan keadaan objek dengan pengaturan saat ini (idempoten)
local function sync(obj)
	local cls = obj.ClassName
	local excluded = active and isExcluded(obj)
	local touched = obj:GetAttribute(MARK) == true

	if cls == "Atmosphere" then
		local on = eff("post") and not excluded
		setProp(obj, "Density", on, 0, touched)
		setProp(obj, "Haze", on, 0, touched)
	elseif POST_EFFECTS[cls] then
		setProp(obj, "Enabled", eff("post") and not excluded, false, touched)
	elseif PARTICLES[cls] then
		setProp(obj, "Enabled", eff("particles") and not excluded, false, touched)
	elseif cls == "BillboardGui" then
		-- Hanya batasi yang jaraknya lebih jauh dari batas (>= agar stabil
		-- setelah nilai kita sendiri terpasang)
		local cap = CONFIG.BillboardMaxDistance
		local want = eff("ui3d") and not excluded and obj.MaxDistance >= cap
		setProp(obj, "MaxDistance", want, cap, touched)
	elseif cls == "Decal" or cls == "Texture" then
		local hideDecal = eff("decals") and not excluded and not isInCharacter(obj)
		setProp(obj, "Transparency", hideDecal, 1, touched)
	elseif cls == "Humanoid" then
		setProp(obj, "DisplayDistanceType", eff("nametag") and not excluded,
			Enum.HumanoidDisplayDistanceType.None, touched)
	elseif cls == "SurfaceAppearance" then
		if eff("pbr") and not excluded then
			obj:Destroy()
		end
	else
		local allowed = not excluded
		setProp(obj, "CastShadow", eff("shadows") and allowed, false, touched)

		local mat = eff("materials") and allowed
		setProp(obj, "Material", mat, Enum.Material.SmoothPlastic, touched)
		setProp(obj, "Reflectance", mat, 0, touched)

		local hide = eff("hide") and allowed and not obj.CanCollide and not isInCharacter(obj)
		setProp(obj, "Transparency", hide, 1, touched)

		-- Dipisah: RenderFidelity bisa gagal di sebagian objek, jangan sampai
		-- memutus langkah lain
		if cls == "MeshPart" then
			pcall(setProp, obj, "RenderFidelity", eff("mesh") and allowed, Enum.RenderFidelity.Performance, touched)
		end
	end
end

-- ---------- Antrean pemrosesan (per frame, dengan batas waktu) ----------
local queue, head, tail = {}, 1, 0
local processed = setmetatable({}, { __mode = "k" }) -- obj -> versi pengaturan
local version = 1
local connection = nil
local baseBudget = CONFIG.FrameBudgetMs / 1000
local batchCount = 0
local errorCount = 0
local warnedCount = 0

local setStatus = function(_) end -- diisi saat UI dibuat

local function step(dt)
	-- Budget menyesuaikan diri: kecil saat frame sedang lambat
	local budget = baseBudget
	if dt > 0.05 then
		budget = baseBudget * 0.25
	elseif dt > 0.034 then
		budget = baseBudget * 0.5
	end

	local deadline = os.clock() + budget
	local n = 0
	while head <= tail do
		local obj = queue[head]
		queue[head] = nil
		head += 1
		if obj and processed[obj] ~= version and isRelevant(obj) then
			processed[obj] = version
			local success, err = pcall(sync, obj)
			batchCount += 1
			totalProcessed += 1
			if not success then
				errorCount += 1
				totalErrors += 1
				if warnedCount < 5 then
					warnedCount += 1
					warn("[MobileOptimizer] gagal memproses " .. obj:GetFullName() .. ": " .. tostring(err))
				end
			end
		end
		n += 1
		if n % 32 == 0 and os.clock() >= deadline then
			return
		end
	end

	-- Antrean kosong: reset dan matikan koneksi sampai ada pekerjaan baru
	queue, head, tail = {}, 1, 0
	if CONFIG.DebugPrint and batchCount > 0 then
		print(("[MobileOptimizer v%s] %d objek diproses, %d gagal"):format(VERSION, batchCount, errorCount))
	end
	if errorCount > 0 then
		setStatus(("Selesai, %d error (lihat Output)"):format(errorCount))
	else
		setStatus(("Selesai (%d objek)"):format(batchCount))
	end
	batchCount = 0
	errorCount = 0
	if connection then
		connection:Disconnect()
		connection = nil
	end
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
	task.delay(0.25, function() -- gabungkan klik beruntun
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

-- ---------- Aksi UI (dipakai tombol) ----------
local rows = {} -- tiap elemen: { refresh = function }

local function refreshUI()
	for _, r in ipairs(rows) do
		r.refresh()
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

local function setQualityLevel(n)
	n = math.clamp(n, 1, 10)
	if n == qualityLevel then
		return
	end
	restoreQuality() -- kembalikan dulu dengan target lama
	qualityLevel = n
	qualityTarget = resolveQuality(n)
	applyGlobal()
	refreshUI()
end

applyPreset = function(preset)
	restoreQuality()
	for key, value in pairs(preset.flags) do
		flags[key] = value
	end
	qualityLevel = preset.level
	qualityTarget = resolveQuality(qualityLevel)
	applyGlobal()
	refreshUI()
	scheduleRescan()
end

-- ---------- Bantuan statistik ----------
local function readPing()
	local ok, value = pcall(function()
		return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	if ok and type(value) == "number" then
		return value
	end
	local ok2, p = pcall(function()
		return Players.LocalPlayer:GetNetworkPing() * 1000
	end)
	if ok2 and type(p) == "number" then
		return p
	end
	return nil
end

local function readMemoryMb()
	local ok, value = pcall(function()
		return Stats:GetTotalMemoryUsageMb()
	end)
	if ok and type(value) == "number" then
		return value
	end
	return nil
end

local function readInstanceCount()
	local ok, value = pcall(function()
		return Stats.InstanceCount
	end)
	if ok and type(value) == "number" then
		return value
	end
	return nil
end

local function fmtInt(n)
	local s = tostring(math.floor(n + 0.5))
	local r = s:reverse():gsub("(%d%d%d)", "%1.")
	r = r:reverse()
	if r:sub(1, 1) == "." then
		r = r:sub(2)
	end
	return r
end

local function deviceText()
	local parts = {}
	if UIS.TouchEnabled then
		parts[#parts + 1] = "Sentuh"
	end
	if UIS.KeyboardEnabled then
		parts[#parts + 1] = "Keyboard"
	end
	if UIS.GamepadEnabled then
		parts[#parts + 1] = "Gamepad"
	end
	if #parts == 0 then
		return "-"
	end
	return table.concat(parts, " + ")
end

-- ---------- UI ----------
local C = {
	panel = Color3.fromRGB(20, 22, 28),
	card = Color3.fromRGB(34, 37, 46),
	cardHi = Color3.fromRGB(52, 57, 70),
	text = Color3.fromRGB(240, 242, 248),
	sub = Color3.fromRGB(150, 156, 172),
	accent = Color3.fromRGB(64, 140, 255),
	on = Color3.fromRGB(48, 184, 112),
	off = Color3.fromRGB(84, 88, 100),
	warn = Color3.fromRGB(255, 190, 70),
	bad = Color3.fromRGB(240, 90, 90),
	stroke = Color3.fromRGB(60, 64, 78),
}

local function new(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function round(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function buildUI()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local oldGui = playerGui:FindFirstChild("MobileOptimizerUI")
	if oldGui then
		warn("[MobileOptimizer] UI lama ditemukan: kemungkinan ada script MobileOptimizer lain "
			.. "(versi lama) yang masih aktif. Hapus script yang lama.")
		oldGui:Destroy()
	end

	local gui = new("ScreenGui", {
		Name = "MobileOptimizerUI",
		ResetOnSpawn = false,
		DisplayOrder = 50,
		IgnoreGuiInset = true,
	})

	-- ===== Tombol buka (gambar, bisa digeser) =====
	local openBtn = new("ImageButton", {
		Name = "OpenButton",
		Size = UDim2.fromOffset(48, 48),
		Position = UDim2.new(0, 12, 0.5, -24),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.3,
		Image = "rbxassetid://" .. tostring(CONFIG.ButtonImageId),
		ScaleType = Enum.ScaleType.Fit,
		AutoButtonColor = false,
	}, gui)
	round(openBtn, 12)
	local fallbackLabel = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = C.text,
		Text = "OPT",
	}, openBtn)

	local function updateImageState()
		local loaded = openBtn.IsLoaded
		fallbackLabel.Visible = not loaded
		openBtn.BackgroundTransparency = loaded and 1 or 0.3
	end
	openBtn:GetPropertyChangedSignal("IsLoaded"):Connect(updateImageState)
	updateImageState()

	-- ===== Panel =====
	local panel = new("Frame", {
		Name = "Panel",
		Visible = false,
		Size = UDim2.fromOffset(290, 340),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.03,
		ClipsDescendants = true,
	}, gui)
	round(panel, 14)
	new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.3 }, panel)

	-- Header
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 12, 0, 6),
		Size = UDim2.new(1, -56, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.text,
		Text = "Mobile Optimizer",
	}, panel)
	local subtitle = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 12, 0, 24),
		Size = UDim2.new(1, -56, 0, 14),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.sub,
		Text = "v" .. VERSION,
	}, panel)
	local closeBtn = new("TextButton", {
		Position = UDim2.new(1, -36, 0, 6),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = C.card,
		TextColor3 = C.text,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		Text = "×",
	}, panel)
	round(closeBtn, 8)

	-- Tab
	local tabBar = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 0, 44),
		Size = UDim2.new(1, -16, 0, 28),
	}, panel)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabBar)

	local pageHolder = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 0, 78),
		Size = UDim2.new(1, -16, 1, -106),
	}, panel)

	local pages, tabButtons = {}, {}
	local currentTab = "features"

	local function makePage(name)
		local page = new("ScrollingFrame", {
			Name = name,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 3,
			Visible = false,
		}, pageHolder)
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)
		pages[name] = page
		return page
	end

	local featPage = makePage("features")
	local statsPage = makePage("stats")
	local infoPage = makePage("info")

	local function showTab(name)
		currentTab = name
		for key, page in pairs(pages) do
			page.Visible = (key == name)
		end
		for key, btn in pairs(tabButtons) do
			local selected = (key == name)
			btn.BackgroundColor3 = selected and C.accent or C.card
			btn.TextColor3 = selected and Color3.new(1, 1, 1) or C.sub
		end
	end

	for i, info in ipairs({ { "features", "Fitur" }, { "stats", "Statistik" }, { "info", "Info" } }) do
		local btn = new("TextButton", {
			LayoutOrder = i,
			Size = UDim2.new(1 / 3, -4, 1, 0),
			BackgroundColor3 = C.card,
			TextColor3 = C.sub,
			Font = Enum.Font.GothamMedium,
			TextSize = 13,
			Text = info[2],
			AutoButtonColor = false,
		}, tabBar)
		round(btn, 8)
		btn.Activated:Connect(function()
			showTab(info[1])
		end)
		tabButtons[info[1]] = btn
	end

	-- Footer (status pemrosesan)
	local status = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 12, 1, -24),
		Size = UDim2.new(1, -24, 0, 20),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.sub,
		Text = "Memproses...",
	}, panel)
	setStatus = function(text)
		status.Text = text
	end

	-- ===== Tab Fitur =====
	local order = 0
	local function nextOrder()
		order += 1
		return order
	end

	local function makeToggleRow(title, desc, get, onClick, dependsOnMaster, warnColor)
		local btn = new("TextButton", {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -6, 0, 46),
			BackgroundColor3 = C.card,
			AutoButtonColor = false,
			Text = "",
		}, featPage)
		round(btn, 8)
		local titleLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 6),
			Size = UDim2.new(1, -64, 0, 18),
			Font = Enum.Font.GothamMedium,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = C.text,
			Text = title,
		}, btn)
		local descLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 24),
			Size = UDim2.new(1, -64, 0, 16),
			Font = Enum.Font.Gotham,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = warnColor and C.warn or C.sub,
			Text = desc,
		}, btn)
		local pill = new("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(40, 22),
			BackgroundColor3 = C.off,
		}, btn)
		round(pill, 11)
		local knob = new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 2, 0.5, 0),
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = Color3.new(1, 1, 1),
		}, pill)
		round(knob, 9)

		btn.Activated:Connect(onClick)
		rows[#rows + 1] = {
			refresh = function()
				local on = get()
				pill.BackgroundColor3 = on and C.on or C.off
				knob.Position = on and UDim2.new(1, -20, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
				local dim = dependsOnMaster and not active
				local transparency = dim and 0.5 or 0
				titleLabel.TextTransparency = transparency
				descLabel.TextTransparency = transparency
				pill.BackgroundTransparency = transparency
			end,
		}
	end

	local function sectionHeader(text)
		local label = new("TextLabel", {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -6, 0, 20),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.accent,
			Text = string.upper(text),
		}, featPage)
		new("UIPadding", { PaddingLeft = UDim.new(0, 4) }, label)
	end

	-- Saklar utama
	makeToggleRow("Optimasi aktif", "Saklar utama semua fitur", function()
		return active
	end, function()
		onToggle(nil)
	end, false, false)

	-- Preset
	local presetCard = new("Frame", {
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -6, 0, 58),
		BackgroundColor3 = C.card,
	}, featPage)
	round(presetCard, 8)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 6),
		Size = UDim2.new(1, -20, 0, 14),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.sub,
		Text = "Preset",
	}, presetCard)
	local presetRow = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 0, 24),
		Size = UDim2.new(1, -16, 0, 28),
	}, presetCard)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, presetRow)
	for i, preset in ipairs(PRESETS) do
		local b = new("TextButton", {
			LayoutOrder = i,
			Size = UDim2.new(1 / #PRESETS, -4, 1, 0),
			BackgroundColor3 = C.cardHi,
			TextColor3 = C.text,
			Font = Enum.Font.GothamMedium,
			TextSize = 13,
			Text = preset.name,
		}, presetRow)
		round(b, 6)
		b.Activated:Connect(function()
			lastEvent = "Preset " .. preset.name .. " diterapkan"
			applyPreset(preset)
		end)
	end

	-- Pengatur level grafis
	local stepCard = new("Frame", {
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -6, 0, 46),
		BackgroundColor3 = C.card,
	}, featPage)
	round(stepCard, 8)
	local stepTitle = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 6),
		Size = UDim2.new(1, -120, 0, 18),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.text,
		Text = "Level grafis",
	}, stepCard)
	local stepDesc = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 24),
		Size = UDim2.new(1, -120, 0, 16),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.sub,
		Text = "1 = paling ringan",
	}, stepCard)
	local minusBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -78, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = C.cardHi,
		TextColor3 = C.text,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		Text = "-",
	}, stepCard)
	round(minusBtn, 8)
	local levelLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -46, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = C.text,
		Text = tostring(qualityLevel),
	}, stepCard)
	local plusBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = C.cardHi,
		TextColor3 = C.text,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		Text = "+",
	}, stepCard)
	round(plusBtn, 8)
	minusBtn.Activated:Connect(function()
		setQualityLevel(qualityLevel - 1)
	end)
	plusBtn.Activated:Connect(function()
		setQualityLevel(qualityLevel + 1)
	end)
	rows[#rows + 1] = {
		refresh = function()
			levelLabel.Text = tostring(qualityLevel)
			local dim = not eff("quality")
			local transparency = dim and 0.5 or 0
			stepTitle.TextTransparency = transparency
			stepDesc.TextTransparency = transparency
			levelLabel.TextTransparency = transparency
		end,
	}

	-- Daftar fitur per kelompok
	local lastGroup = nil
	for _, f in ipairs(FEATURES) do
		if f.group ~= lastGroup then
			lastGroup = f.group
			sectionHeader(f.group)
		end
		local key = f.key
		makeToggleRow(f.label, f.desc, function()
			return flags[key]
		end, function()
			onToggle(key)
		end, true, f.warn)
	end

	-- ===== Tab Statistik =====
	local HISTORY = 30
	local fpsHistory = {}
	local statValues = {}

	local graphCard = new("Frame", {
		LayoutOrder = 1,
		Size = UDim2.new(1, -6, 0, 78),
		BackgroundColor3 = C.card,
	}, statsPage)
	round(graphCard, 8)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 6),
		Size = UDim2.new(1, -20, 0, 14),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.sub,
		Text = "FPS (30 detik terakhir)",
	}, graphCard)
	local graph = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 24),
		Size = UDim2.new(1, -20, 0, 46),
	}, graphCard)
	local bars = {}
	for i = 1, HISTORY do
		bars[i] = new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new((i - 1) / HISTORY, 0, 1, 0),
			Size = UDim2.new(1 / HISTORY, -1, 0.02, 0),
			BackgroundColor3 = C.off,
			BorderSizePixel = 0,
		}, graph)
	end

	local listCard = new("Frame", {
		LayoutOrder = 2,
		Size = UDim2.new(1, -6, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.card,
	}, statsPage)
	round(listCard, 8)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, listCard)
	new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, listCard)

	local function statRow(rowOrder, key, title)
		local row = new("Frame", {
			LayoutOrder = rowOrder,
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
		}, listCard)
		new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 0),
			Size = UDim2.new(0.5, -10, 1, 0),
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.sub,
			Text = title,
		}, row)
		statValues[key] = new("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 0),
			Size = UDim2.new(0.5, -10, 1, 0),
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = C.text,
			Text = "-",
		}, row)
	end

	statRow(1, "fps", "FPS")
	statRow(2, "ping", "Ping")
	statRow(3, "memory", "Memori")
	statRow(4, "instances", "Jumlah Instance")
	statRow(5, "quality", "Level grafis aktif")
	statRow(6, "done", "Objek diproses")
	statRow(7, "errors", "Error")
	statRow(8, "device", "Input perangkat")
	statRow(9, "screen", "Ukuran layar")
	statValues.device.Text = deviceText()

	local eventCard = new("Frame", {
		LayoutOrder = 3,
		Size = UDim2.new(1, -6, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.card,
	}, statsPage)
	round(eventCard, 8)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, eventCard)
	local eventLabel = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.sub,
		Text = "",
	}, eventCard)

	local function updateStats(fps, ping)
		-- Grafik
		local count = #fpsHistory
		for i = 1, HISTORY do
			local idx = i - (HISTORY - count)
			local value = fpsHistory[idx] or 0
			local bar = bars[i]
			bar.Size = UDim2.new(1 / HISTORY, -1, math.clamp(value / 60, 0.02, 1), 0)
			bar.BackgroundColor3 = value >= 45 and C.on or (value >= 30 and C.warn or (value > 0 and C.bad or C.off))
		end

		local fpsRounded = math.floor(fps + 0.5)
		statValues.fps.Text = tostring(fpsRounded)
		statValues.fps.TextColor3 = fps >= 45 and C.on or (fps >= 30 and C.warn or C.bad)
		statValues.ping.Text = ping and (math.floor(ping + 0.5) .. " ms") or "-"
		statValues.ping.TextColor3 = (ping and ping > 200) and C.bad or C.text

		local mem = readMemoryMb()
		statValues.memory.Text = mem and (math.floor(mem + 0.5) .. " MB") or "-"
		local inst = readInstanceCount()
		statValues.instances.Text = inst and fmtInt(inst) or "-"

		local okQ, q = pcall(function()
			return settings().Rendering.QualityLevel
		end)
		statValues.quality.Text = (okQ and typeof(q) == "EnumItem") and q.Name or "-"
		statValues.done.Text = fmtInt(totalProcessed)
		statValues.errors.Text = tostring(totalErrors)
		statValues.errors.TextColor3 = totalErrors > 0 and C.bad or C.text
		statValues.screen.Text = ("%d x %d"):format(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
		eventLabel.Text = "Peristiwa terakhir: " .. lastEvent
	end

	-- ===== Tab Info =====
	local function infoCard(infoOrder, title, body)
		local card = new("Frame", {
			LayoutOrder = infoOrder,
			Size = UDim2.new(1, -6, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = C.card,
		}, infoPage)
		round(card, 8)
		new("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}, card)
		new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, card)
		new("TextLabel", {
			LayoutOrder = 1,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 16),
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.text,
			Text = title,
		}, card)
		new("TextLabel", {
			LayoutOrder = 2,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = C.sub,
			Text = body,
		}, card)
	end

	infoCard(1, "Tentang", "MobileOptimizer v" .. VERSION .. " menurunkan beban rendering di HP dengan "
		.. "mengubah tampilan di sisi kamu saja. Pemain lain dan server tidak terpengaruh.")
	infoCard(2, "Cara pakai", "Ketuk baris untuk menyalakan atau mematikan fitur. Mematikan fitur "
		.. "mengembalikan nilai aslinya. Tombol bulat bisa digeser ke mana saja, ketuk sekali untuk "
		.. "membuka atau menutup panel.")
	infoCard(3, "Preset", "Hemat: semua pengurangan aktif, grafis level 1. "
		.. "Seimbang: visual lebih bagus, tetap ringan, grafis level 3. "
		.. "Cantik: hampir semua pengurangan mati, grafis level 8. "
		.. "Preset tidak pernah mengaktifkan penghapusan tekstur PBR.")
	infoCard(4, "Membaca FPS dan ping", "FPS di bawah 30 berarti HP yang berat (rendering). "
		.. "FPS normal tapi ping di atas 200 ms berarti koneksi bermasalah. "
		.. "Lihat grafik dan angkanya di tab Statistik.")
	infoCard(5, "Pengecualian", "Beri Tag atau Attribute NoOptimize pada objek yang tidak boleh diubah, "
		.. "atau isi ExcludeNames di bagian CONFIG pada script.")
	infoCard(6, "Catatan", "Tekstur PBR yang dihapus tidak kembali sampai kamu masuk ulang. "
		.. "Chat dan player list bawaan mati selama saklarnya aktif. Mode otomatis pindah ke preset "
		.. "Hemat sekali saja jika FPS rendah terus selama sekitar 10 detik.")

	-- ===== Posisi panel, meter, buka/tutup =====
	local function placePanel()
		local screen = gui.AbsoluteSize
		local pw = math.min(290, screen.X - 16)
		local ph = math.min(400, screen.Y - 16)
		panel.Size = UDim2.fromOffset(pw, ph)
		local bx, by = openBtn.AbsolutePosition.X, openBtn.AbsolutePosition.Y
		local bw, bh = openBtn.AbsoluteSize.X, openBtn.AbsoluteSize.Y
		local x = bx + bw + 8
		if x + pw > screen.X - 8 then
			x = bx - pw - 8
		end
		x = math.clamp(x, 8, math.max(8, screen.X - pw - 8))
		local y = math.clamp(by + bh / 2 - ph / 2, 8, math.max(8, screen.Y - ph - 8))
		panel.Position = UDim2.fromOffset(x, y)
	end

	-- Meter FPS dan ping: hanya berjalan saat panel terbuka
	local meterConn = nil
	local function startMeter()
		if meterConn then
			return
		end
		local frames, acc = 0, 0
		meterConn = RunService.Heartbeat:Connect(function(dt)
			frames += 1
			acc += dt
			if acc < 1 then
				return
			end
			local fps = frames / acc
			frames, acc = 0, 0
			local ping = readPing()

			fpsHistory[#fpsHistory + 1] = fps
			if #fpsHistory > HISTORY then
				table.remove(fpsHistory, 1)
			end

			local hint = ""
			if fps < 30 then
				hint = " · HP berat"
			elseif ping and ping > 200 then
				hint = " · koneksi"
			end
			subtitle.Text = ("v%s · FPS %d · %s%s"):format(
				VERSION,
				math.floor(fps + 0.5),
				ping and (math.floor(ping + 0.5) .. " ms") or "- ms",
				hint
			)

			if currentTab == "stats" then
				updateStats(fps, ping)
			end
		end)
	end
	local function stopMeter()
		if meterConn then
			meterConn:Disconnect()
			meterConn = nil
		end
	end

	local function setPanelVisible(visible)
		if visible then
			placePanel()
			panel.Visible = true
			startMeter()
		else
			panel.Visible = false
			stopMeter()
		end
	end

	closeBtn.Activated:Connect(function()
		setPanelVisible(false)
	end)

	-- Tombol buka: geser untuk memindahkan, ketuk untuk buka/tutup
	local function makeDraggable(btn, onTap)
		local pressed = false
		btn.InputBegan:Connect(function(input)
			local inputType = input.UserInputType
			if inputType ~= Enum.UserInputType.Touch and inputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			if pressed then
				return
			end
			pressed = true

			local moved = false
			local startX, startY = input.Position.X, input.Position.Y
			local basePos = btn.Position
			local curDx, curDy = 0, 0
			local moveConn, endConn

			moveConn = UIS.InputChanged:Connect(function(changed)
				if changed ~= input and changed.UserInputType ~= Enum.UserInputType.MouseMovement then
					return
				end
				curDx = changed.Position.X - startX
				curDy = changed.Position.Y - startY
				if not moved and (curDx * curDx + curDy * curDy) > 64 then
					moved = true
				end
				if moved then
					btn.Position = UDim2.new(
						basePos.X.Scale, basePos.X.Offset + curDx,
						basePos.Y.Scale, basePos.Y.Offset + curDy
					)
				end
			end)

			endConn = input.Changed:Connect(function()
				if input.UserInputState ~= Enum.UserInputState.End then
					return
				end
				endConn:Disconnect()
				moveConn:Disconnect()
				pressed = false
				if moved then
					-- Rapikan: pastikan tombol tetap di dalam layar
					local screen = gui.AbsoluteSize
					local w, h = btn.Size.X.Offset, btn.Size.Y.Offset
					local x = basePos.X.Scale * screen.X + basePos.X.Offset + curDx
					local y = basePos.Y.Scale * screen.Y + basePos.Y.Offset + curDy
					btn.Position = UDim2.fromOffset(
						math.clamp(x, 0, math.max(0, screen.X - w)),
						math.clamp(y, 0, math.max(0, screen.Y - h))
					)
					if panel.Visible then
						placePanel()
					end
				else
					onTap()
				end
			end)
		end)
	end

	makeDraggable(openBtn, function()
		setPanelVisible(not panel.Visible)
	end)

	showTab("features")
	refreshUI()
	gui.Parent = playerGui
end

-- ---------- Jalankan ----------
applyGlobal()

if CONFIG.ShowUI then
	local okUI, errUI = pcall(buildUI)
	if not okUI then
		warn("[MobileOptimizer] UI gagal dibuat: " .. tostring(errUI))
	end
end

rescan()
Workspace.DescendantAdded:Connect(onAdded)
Lighting.DescendantAdded:Connect(onAdded)
