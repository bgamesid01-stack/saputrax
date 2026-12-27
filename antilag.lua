local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local StarterGui = game:GetService("StarterGui")
local Stats = game:GetService("Stats")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

-- ===== PENGATURAN (ubah sesuai selera) =====
local CONFIG = {
	ForceOnAllDevices = false,  -- true = aktif juga di PC (untuk tes)
	ShowUI = true,              -- tampilkan tombol dan panel
	ButtonImageId = 112357232258247, -- ID gambar (Image asset) untuk tombol buka dan logo
	FadeButton = true,          -- tombol memudar saat tidak dipakai
	FadeDelay = 3,              -- detik sebelum tombol memudar
	AnimateUI = true,           -- false = tanpa animasi UI (lebih ringan di HP kelas ringan)
	UIScalePercent = 100,       -- ukuran UI awal, 80 sampai 120
	QualityLevel = 3,           -- level grafis awal, 1 (paling ringan) sampai 10
	FrameBudgetMs = 1.5,        -- waktu maksimal per frame untuk memproses (ms), dicek setelah tiap objek
	DebugPrint = false,         -- cetak jumlah objek yang diproses ke Output
	BillboardMaxDistance = 120, -- jarak maksimal BillboardGui digambar (stud)
	AutoFpsThreshold = 25,      -- mode otomatis aktif jika FPS di bawah angka ini

	-- Ikon opsional per fitur (ID gambar). Contoh: { shadows = 123456789 }
	-- Kosong = baris fitur tampil tanpa ikon.
	Icons = {},

	-- Keadaan awal tiap fitur (bisa diubah lewat UI saat bermain)
	Defaults = {
		quality = true,   -- grafis ke level yang dipilih
		shadows = true,   -- matikan shadow (termasuk shadow milik lampu)
		lighting = true,  -- matikan fog dan pantulan lingkungan
		terrain = true,   -- air dan dekorasi terrain disederhanakan
		post = true,      -- Bloom, Blur, SunRays, DepthOfField, Clouds, Atmosphere
		particles = true, -- Particle, Trail, Smoke, Fire, Sparkles, Beam, Highlight
		lights = false,   -- matikan PointLight, SpotLight, SurfaceLight
		materials = false, -- part jadi SmoothPlastic, tanpa reflectance
		mesh = true,      -- RenderFidelity = Performance
		hide = false,     -- part tembus (CanCollide=false) jadi transparan
		decals = false,   -- decal dan texture disembunyikan
		ui3d = true,      -- BillboardGui jauh tidak digambar
		nametag = false,  -- nama dan bar HP karakter disembunyikan
		coregui = false,  -- matikan chat dan player list bawaan
		pbr = false,      -- lepas tekstur PBR (bisa dikembalikan dengan mematikan saklar)
		saver = false,    -- hemat daya: render 3D dimatikan (layar hitam)
		auto = false,     -- pindah ke preset Hemat jika FPS rendah terus
	},

	-- Pengecualian
	ExcludeTag = "NoOptimize",
	ExcludeNames = {},          -- contoh: {"Grass", "Flower", "Door"}
	HideMaxSize = 20,           -- part tembus lebih besar dari ini (stud) tidak disembunyikan; 0 = tanpa batas
	HideExcludeTag = "NoHide",  -- Tag atau Attribute: objek ini (dan isinya) tidak ikut disembunyikan
	HideExcludeNames = {},      -- nama objek yang tidak disembunyikan, contoh: {"Sign", "Waterfall"}
	HideStrict = true,          -- true = hanya sembunyikan part anchored tanpa decal, lampu, atau tampilan di dalamnya
	HideProtectWords = { "door", "sign", "light", "lamp", "lantern", "window", "glass", "water", "screen", "button", "portal", "gate", "torch", "laser" }, -- kata di nama objek (atau induknya) yang melindungi dari disembunyikan; kosongkan untuk menonaktifkan
}
-- ===========================================

local VERSION = "1.4.11"

-- Deteksi HP/tablet lewat platform, bukan ada tidaknya keyboard, supaya perangkat
-- dengan keyboard atau mouse eksternal tetap terdeteksi. VR dan TV dikecualikan.
local function detectMobile()
	if UIS.VREnabled then
		return false
	end
	local okTV, isTV = pcall(function()
		return GuiService:IsTenFootInterface()
	end)
	if okTV and isTV then
		return false
	end
	local okPlatform, platform = pcall(function()
		return UIS:GetPlatform()
	end)
	if okPlatform then
		if platform == Enum.Platform.IOS or platform == Enum.Platform.Android then
			return true
		end
		if platform ~= Enum.Platform.None then
			return false -- PC, Mac, konsol, dan lainnya
		end
	end
	-- Platform tidak diketahui: andalkan layar sentuh tanpa keyboard
	return UIS.TouchEnabled and not UIS.KeyboardEnabled
end

local isMobile = detectMobile()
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

local localPlayer = Players.LocalPlayer
if not localPlayer then
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	localPlayer = Players.LocalPlayer
end

-- ---------- Daftar fitur ----------
local G_VISUAL, G_OBJECT, G_OTHER = "Grafis & cahaya", "Objek", "Lainnya"

local FEATURES = {
	{ key = "quality",   group = G_VISUAL, label = "Grafis rendah",          desc = "Turunkan level grafis Roblox",       objects = false },
	{ key = "shadows",   group = G_VISUAL, label = "Shadow",                 desc = "Matikan bayangan",                   objects = true },
	{ key = "lighting",  group = G_VISUAL, label = "Lighting ringan",        desc = "Tanpa kabut dan pantulan",           objects = false },
	{ key = "terrain",   group = G_VISUAL, label = "Air & terrain",          desc = "Air datar, tanpa rumput",            objects = false },
	{ key = "post",      group = G_VISUAL, label = "Efek layar & atmosfer",  desc = "Bloom, blur, awan, atmosfer",        objects = true },
	{ key = "particles", group = G_OBJECT, label = "Particle & efek",        desc = "Particle, trail, beam, highlight",   objects = true },
	{ key = "lights",    group = G_OBJECT, label = "Lampu dinamis",          desc = "Matikan PointLight dan SpotLight",   objects = true },
	{ key = "materials", group = G_OBJECT, label = "Material polos",         desc = "Tanpa pantulan material",            objects = true },
	{ key = "mesh",      group = G_OBJECT, label = "Mesh ringan",            desc = "Sering diblokir Roblox",             objects = true },
	{ key = "hide",      group = G_OBJECT, label = "Part tembus transparan", desc = "Part tanpa tabrakan disembunyikan",  objects = true },
	{ key = "decals",    group = G_OBJECT, label = "Decal & texture",        desc = "Sembunyikan decal dan texture",      objects = true },
	{ key = "ui3d",      group = G_OBJECT, label = "Billboard jauh",         desc = "Label 3D jauh tidak digambar",       objects = true },
	{ key = "nametag",   group = G_OBJECT, label = "Nama & bar HP",          desc = "Sembunyikan nama di atas kepala",    objects = true },
	{ key = "coregui",   group = G_OTHER,  label = "Chat & player list",     desc = "Matikan chat dan daftar pemain",     objects = false },
	{ key = "pbr",       group = G_OTHER,  label = "Tekstur PBR",            desc = "Lepas tekstur PBR (bisa kembali)",   objects = true },
	{ key = "saver",     group = G_OTHER,  label = "Hemat daya",             desc = "Layar 3D mati, UI tetap tampil",     objects = false, warn = true },
	{ key = "auto",      group = G_OTHER,  label = "Mode otomatis",          desc = "Preset Hemat jika FPS rendah",       objects = false },
}

local PRESETS = {
	{
		name = "Hemat",
		level = 1,
		flags = {
			quality = true, shadows = true, lighting = true, terrain = true, post = true,
			particles = true, lights = true, materials = true, mesh = true, hide = true, decals = true,
			ui3d = true, nametag = false, coregui = false, pbr = false,
		},
	},
	{
		name = "Seimbang",
		level = 3,
		flags = {
			quality = true, shadows = true, lighting = true, terrain = true, post = true,
			particles = true, lights = false, materials = false, mesh = true, hide = false, decals = false,
			ui3d = true, nametag = false, coregui = false, pbr = false,
		},
	},
	{
		name = "Cantik",
		level = 8,
		flags = {
			quality = true, shadows = false, lighting = false, terrain = false, post = false,
			particles = false, lights = false, materials = false, mesh = false, hide = false, decals = false,
			ui3d = true, nametag = false, coregui = false, pbr = false,
		},
	},
}

local OBJECT_FEATURE = {}
local LABEL_OF = {}
local flags = {}
for _, f in ipairs(FEATURES) do
	OBJECT_FEATURE[f.key] = f.objects
	LABEL_OF[f.key] = f.label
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
local uiScalePct = math.clamp(CONFIG.UIScalePercent, 80, 120)

-- Log error singkat (ditampilkan di UI agar tidak perlu membuka Output)
local errorLog = {}
local function logError(message)
	errorLog[#errorLog + 1] = message
	if #errorLog > 6 then
		table.remove(errorLog, 1)
	end
end

-- ---------- Pengaturan global ----------
-- Mengembalikan true hanya jika nilai benar-benar berubah menjadi value
local function trySet(inst, prop, value)
	local ok = pcall(function()
		inst[prop] = value
	end)
	if not ok then
		return false
	end
	local readable, now = pcall(function()
		return inst[prop]
	end)
	return readable and now == value
end

-- Nama yang tampil di log jika sebuah pengaturan global tidak bisa diterapkan
local GLOBAL_LABEL = {
	quality = "Level grafis",
	shadows = "Shadow global",
	fog = "Fog",
	specular = "Pantulan lingkungan",
	t_decoration = "Dekorasi terrain",
	t_waveSize = "Air terrain",
	t_waveSpeed = "Air terrain",
	t_reflect = "Air terrain",
}
local globalFailed = {}

local function reportGlobal(id, ok)
	local label = GLOBAL_LABEL[id] or id
	if ok then
		globalFailed[label] = nil
	elseif not globalFailed[label] then
		globalFailed[label] = true
		local message = label .. " tidak bisa diubah (dibatasi game atau Roblox)"
		lastEvent = message
		logError(message)
	end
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
		if on then
			reportGlobal(id, false)
		end
		return
	end
	if on then
		if cur ~= newValue then
			-- Nilai asli dicatat sekali saja; jangan menimpanya jika game mengubah nilai
			local fresh = GSaved[id] == nil
			if fresh then
				GSaved[id] = cur
			end
			local ok = trySet(inst, prop, newValue)
			if not ok and fresh then
				GSaved[id] = nil -- tidak ada yang berubah, tidak ada yang perlu dipulihkan
			end
			reportGlobal(id, ok)
		else
			reportGlobal(id, true)
		end
	else
		local old = GSaved[id]
		if old ~= nil then
			-- Pulihkan hanya jika nilai saat ini masih milik kita
			if cur == newValue then
				if not trySet(inst, prop, old) then
					-- Gagal memulihkan: catatan dipertahankan, dicoba lagi pada pemanggilan berikutnya
					reportGlobal(id, false)
					return
				end
				reportGlobal(id, true)
			end
			GSaved[id] = nil
		end
	end
end
local lastSelfQuality = 0 -- waktu terakhir kita sendiri mengubah level grafis

local function restoreQuality()
	lastSelfQuality = os.clock()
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

-- Hemat daya: matikan render 3D (UI ScreenGui tetap tampil)
local saverOn = false
local saverRetries = 0

local function applySaver()
	local want = eff("saver") == true
	if want == saverOn then
		saverRetries = 0
		return
	end
	-- Status hanya berubah jika API benar-benar berhasil
	local ok = pcall(function()
		RunService:Set3dRenderingEnabled(not want)
	end)
	if ok then
		saverOn = want
		saverRetries = 0
	elseif want then
		flags.saver = false -- saklar kembali mati: fitur tidak benar-benar aktif
		local message = "Hemat daya tidak bisa diterapkan (dibatasi game atau Roblox)"
		lastEvent = message
		logError(message)
	elseif saverRetries < 5 then
		-- Gagal mengembalikan render 3D: coba lagi sebentar lagi
		saverRetries += 1
		task.delay(1, applySaver)
	else
		local message = "Render 3D tidak bisa dikembalikan (dibatasi game atau Roblox)"
		lastEvent = message
		logError(message)
	end
end
-- Mode otomatis: pantau FPS, pindah ke preset Hemat sekali jika terus rendah
local applyPreset -- diisi di bagian aksi UI
local onAutoLow -- diisi di bagian aksi UI
local autoNeeded = function() -- diisi di bagian aksi UI
	return true
end
-- Koneksi pemroses antrean; mode otomatis memakainya untuk tahu kapan
-- optimizer sedang bekerja (FPS saat itu tidak mewakili)
local connection = nil
local autoConn = nil

local autoFocusConns = {}

local function stopAuto()
	if autoConn then
		autoConn:Disconnect()
		autoConn = nil
	end
	for _, c in ipairs(autoFocusConns) do
		c:Disconnect()
	end
	table.clear(autoFocusConns)
end

local function startAuto()
	if autoConn then
		return
	end
	-- FPS dihitung hanya dari frame saat optimizer menganggur, sehingga beban
	-- pemindaian dan pemrosesan milik optimizer sendiri tidak dihitung sebagai
	-- kelambatan game. cleanTime = lama frame bersih yang sudah terkumpul.
	local frames, cleanTime, windows, low = 0, 0, 0, 0
	local focused = true

	local function resetWindow()
		frames, cleanTime = 0, 0
	end

	-- Aplikasi ke background atau kembali merusak jendela pengukuran yang berjalan
	autoFocusConns[#autoFocusConns + 1] = UIS.WindowFocusReleased:Connect(function()
		focused = false
		resetWindow()
	end)
	autoFocusConns[#autoFocusConns + 1] = UIS.WindowFocused:Connect(function()
		focused = true
		resetWindow()
	end)

	autoConn = RunService.Heartbeat:Connect(function(dt)
		if not focused then
			return
		end
		if dt > 1 then
			resetWindow() -- jeda panjang (background atau macet total): buang data
			return
		end
		if connection then
			return -- optimizer sedang bekerja: frame ini tidak mewakili game
		end
		frames += 1
		cleanTime += dt
		if cleanTime < 5 then
			return
		end
		local fps = frames / cleanTime
		resetWindow()
		windows += 1
		if windows == 1 then
			return -- jendela bersih pertama diabaikan (game masih memuat)
		end
		if fps < CONFIG.AutoFpsThreshold then
			low += 1
			if low >= 2 then
				stopAuto()
				if onAutoLow then
					onAutoLow(fps)
				end
			end
		else
			low = 0
		end
	end)
end
-- Tekstur PBR: SurfaceAppearance dilepas dari part-nya (bukan dihapus) supaya
-- bisa dipasang kembali. Nilai tabel bersifat weak: part asal yang sudah tidak
-- dirujuk siapa pun ikut menghapus catatannya. Part yang hanya sementara keluar
-- dari game (misalnya pooling) tetap dicatat; pembersihan berkala hanya membuang
-- catatan milik part yang benar-benar sudah di-Destroy.
local pbrRemoved = setmetatable({}, { __mode = "v" }) -- SurfaceAppearance -> part asal
local pbrPruning = false
local PBR_PRUNE_INTERVAL = 30

-- Instance yang sudah di-Destroy tidak bisa dipindahkan lagi (Parent terkunci)
local function isDestroyed(inst)
	return not pcall(function()
		inst.Parent = inst.Parent
	end)
end

local function prunePBR()
	for sa, parent in pairs(pbrRemoved) do
		if not parent:IsDescendantOf(game) and isDestroyed(parent) then
			pbrRemoved[sa] = nil
		end
	end
end

local function schedulePBRPrune()
	if pbrPruning then
		return
	end
	pbrPruning = true
	task.delay(PBR_PRUNE_INTERVAL, function()
		pbrPruning = false
		prunePBR()
		if next(pbrRemoved) ~= nil then
			schedulePBRPrune()
		end
	end)
end

local function removePBR(sa)
	local parent = sa.Parent
	if parent then
		pbrRemoved[sa] = parent
		sa.Parent = nil
		schedulePBRPrune()
	end
end

-- Pemasangan kembali dicicil per frame agar tidak macet di map yang banyak PBR
local pbrJob = { running = false, again = false }

local function restorePBR()
	if next(pbrRemoved) == nil then
		return
	end
	pbrJob.again = true
	if pbrJob.running then
		return
	end
	pbrJob.running = true
	task.spawn(function()
		while pbrJob.again do
			pbrJob.again = false
			local list = {}
			for sa in pairs(pbrRemoved) do
				list[#list + 1] = sa
			end
			local start = os.clock()
			for _, sa in ipairs(list) do
				if eff("pbr") then
					break -- dinyalakan lagi saat sedang memulihkan
				end
				local parent = pbrRemoved[sa]
				-- Catatan hanya dihapus jika pemasangan kembali benar-benar berhasil
				if parent and pcall(function()
					sa.Parent = parent
				end) then
					pbrRemoved[sa] = nil
				end
				if os.clock() - start >= 0.0015 then
					task.wait()
					start = os.clock()
				end
			end
		end
		pbrJob.running = false
		if next(pbrRemoved) ~= nil then
			schedulePBRPrune()
		end
	end)
end
local function applyGlobal()
	lastSelfQuality = os.clock()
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
	applySaver()

	if not eff("pbr") then
		restorePBR()
	end

	-- Pantau FPS hanya jika perlu: mode otomatis menyala, render 3D tidak dimatikan
	-- (FPS tidak berarti saat itu), dan belum berada di preset Hemat
	if eff("auto") and not saverOn and autoNeeded() then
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

local LIGHTS = {
	PointLight = true,
	SpotLight = true,
	SurfaceLight = true,
}

-- Kelas mesh yang punya properti RenderFidelity
local MESHLIKE = {
	MeshPart = true,
	UnionOperation = true,
	IntersectOperation = true,
}

local SPECIAL = {
	Atmosphere = true,
	BillboardGui = true,
	SurfaceAppearance = true,
	Decal = true,
	Texture = true,
	Humanoid = true,
}

local excludeNames = {}
for _, name in ipairs(CONFIG.ExcludeNames) do
	excludeNames[name] = true
end

-- Hasil pemeriksaan induk dicache selama satu gelombang pemrosesan, supaya
-- ribuan part dalam model yang sama tidak menelusuri induknya berulang-ulang
local cache = {
	excluded = setmetatable({}, { __mode = "k" }),
	hide = setmetatable({}, { __mode = "k" }),
	char = setmetatable({}, { __mode = "k" }),
}

local function clearCaches()
	table.clear(cache.excluded)
	table.clear(cache.hide)
	table.clear(cache.char)
end

local function selfExcluded(obj)
	return excludeNames[obj.Name]
		or obj:GetAttribute("NoOptimize") == true
		or CollectionService:HasTag(obj, CONFIG.ExcludeTag)
end

local function ancestorExcluded(cur)
	if not cur or cur == Workspace or cur == Lighting or cur == game then
		return false
	end
	local result = cache.excluded[cur]
	if result == nil then
		result = selfExcluded(cur) or ancestorExcluded(cur.Parent)
		cache.excluded[cur] = result
	end
	return result
end

-- Objek dikecualikan jika dirinya atau salah satu induknya ditandai
local function isExcluded(obj)
	if obj == Workspace or obj == Lighting then
		return false
	end
	return selfExcluded(obj) or ancestorExcluded(obj.Parent)
end

-- Bagian dari karakter? (agar aksesori, badan, dan wajah tidak ikut hilang)
local function modelHasHumanoid(model)
	if not model then
		return false
	end
	local result = cache.char[model]
	if result == nil then
		result = model:FindFirstChildOfClass("Humanoid") ~= nil
			or modelHasHumanoid(model:FindFirstAncestorOfClass("Model"))
		cache.char[model] = result
	end
	return result
end

local function isInCharacter(obj)
	return modelHasHumanoid(obj:FindFirstAncestorOfClass("Model"))
end

-- Pengecualian khusus fitur "Part tembus transparan" (di luar NoOptimize dan
-- ExcludeNames yang berlaku untuk semua fitur)
local hideExcludeNames = {}
for _, name in ipairs(CONFIG.HideExcludeNames) do
	hideExcludeNames[name] = true
end

local NEVER_HIDE_CLASSES = { Seat = true, VehicleSeat = true, SpawnLocation = true }
local PROTECTED_MATERIALS = {
	[Enum.Material.Neon] = true,
	[Enum.Material.Glass] = true,
	[Enum.Material.ForceField] = true,
}

-- Kata pelindung diperiksa ke nama objek dan induknya; hasil dicache per nama
local protectWords = {}
for _, word in ipairs(CONFIG.HideProtectWords) do
	protectWords[#protectWords + 1] = string.lower(word)
end
local protectedNameCache = {}
local protectedNameCount = 0
local MAX_NAME_CACHE = 5000 -- game dengan nama acak tidak boleh membuat cache membengkak

local function isProtectedName(name)
	local cached = protectedNameCache[name]
	if cached == nil then
		cached = false
		local lowered = string.lower(name)
		for _, word in ipairs(protectWords) do
			if string.find(lowered, word, 1, true) then
				cached = true
				break
			end
		end
		if protectedNameCount >= MAX_NAME_CACHE then
			protectedNameCache = {}
			protectedNameCount = 0
		end
		protectedNameCache[name] = cached
		protectedNameCount += 1
	end
	return cached
end

local function selfHideExcluded(obj)
	return hideExcludeNames[obj.Name]
		or isProtectedName(obj.Name)
		or obj:GetAttribute(CONFIG.HideExcludeTag) == true
		or CollectionService:HasTag(obj, CONFIG.HideExcludeTag)
end

local function ancestorHideExcluded(cur)
	if not cur or cur == Workspace or cur == game then
		return false
	end
	local result = cache.hide[cur]
	if result == nil then
		result = selfHideExcluded(cur) or ancestorHideExcluded(cur.Parent)
		cache.hide[cur] = result
	end
	return result
end

local function isHideExcluded(obj)
	return selfHideExcluded(obj) or ancestorHideExcluded(obj.Parent)
end

-- Part milik tool atau aksesori yang tergeletak di Workspace
local function isWearable(obj)
	return obj:FindFirstAncestorWhichIsA("Tool") ~= nil
		or obj:FindFirstAncestorWhichIsA("Accoutrement") ~= nil
end

-- Hasil dicache per ClassName supaya IsA tidak dipanggil berulang
local relevantCache = {}
local function isRelevant(obj)
	local cls = obj.ClassName
	local cached = relevantCache[cls]
	if cached == nil then
		cached = PARTICLES[cls] or POST_EFFECTS[cls] or LIGHTS[cls] or SPECIAL[cls]
			or (cls ~= "Terrain" and obj:IsA("BasePart")) or false
		relevantCache[cls] = cached
	end
	return cached
end

--[[
  Nilai asli disimpan di tabel weak-key (saved[obj][NamaProperti]), bukan
  Attribute: lebih cepat, tidak menyentuh objek game, dan tetap hilang
  otomatis bersama objeknya.

  wantOn = true  : pasang newValue. Jika nilai saat ini berbeda dari newValue,
                   nilai itu dicatat sebagai nilai asli HANYA jika belum ada
                   catatan (catatan pertama tidak pernah ditimpa), lalu pasang
                   newValue.
  wantOn = false : kembalikan nilai asli, hanya jika nilai saat ini masih
                   newValue (belum diubah game).
]]
local saved = setmetatable({}, { __mode = "k" })

local function setProp(obj, key, wantOn, newValue)
	if wantOn then
		local cur = obj[key]
		if cur ~= newValue then
			-- Pasang dulu; nilai asli dicatat hanya jika pemasangan berhasil,
			-- agar kegagalan tidak meninggalkan catatan yang salah
			obj[key] = newValue
			local store = saved[obj]
			if not store then
				store = {}
				saved[obj] = store
			end
			-- Nilai asli dicatat sekali saja; perubahan dari game tidak menimpanya
			if store[key] == nil then
				store[key] = cur
			end
		end
	else
		local store = saved[obj]
		if store then
			local old = store[key]
			if old ~= nil then
				local current = obj[key]
				if current == newValue then
					-- Nilai masih milik kita: pulihkan, lalu pastikan benar-benar kembali
					obj[key] = old
					if obj[key] ~= old then
						return -- belum berhasil: catatan dipertahankan untuk percobaan berikutnya
					end
				end
				-- Sudah dipulihkan, atau nilainya sudah diubah game (tidak kita timpa)
				store[key] = nil
				if next(store) == nil then
					saved[obj] = nil -- tidak ada lagi yang perlu dipulihkan
				end
			end
		end
	end
end

-- Apakah part ini aman disembunyikan? Dicek berurutan dari yang termurah.
local function canHide(part)
	if NEVER_HIDE_CLASSES[part.ClassName] then
		return false
	end
	-- Neon, kaca, dan ForceField biasanya lampu, laser, jendela, atau papan:
	-- cek material aslinya (sebelum diratakan oleh fitur Material polos)
	local store = saved[part]
	local material = (store and store.Material) or part.Material
	if PROTECTED_MATERIALS[material] then
		return false
	end
	-- Part besar biasanya bagian penting visual (air, lantai, dinding)
	local maxSize = CONFIG.HideMaxSize
	if maxSize > 0 then
		local size = part.Size
		if math.max(size.X, size.Y, size.Z) > maxSize then
			return false
		end
	end
	-- Mode ketat: part yang bisa bergerak (projectile, efek, benda fisika)
	-- tidak dianggap dekorasi
	local strict = CONFIG.HideStrict
	if strict and not part.Anchored then
		return false
	end
	-- Part interaktif atau pembawa tampilan (papan, layar)
	if part:FindFirstChildOfClass("ClickDetector")
		or part:FindFirstChildOfClass("ProximityPrompt")
		or part:FindFirstChildOfClass("SurfaceGui") then
		return false
	end
	-- Mode ketat: decal, tekstur PBR, dan lampu di part ini adalah bagian tampilan
	if strict and (part:FindFirstChildWhichIsA("Decal")
		or part:FindFirstChildWhichIsA("SurfaceAppearance")
		or part:FindFirstChildWhichIsA("Light")) then
		return false
	end
	if isInCharacter(part) or isWearable(part) then
		return false
	end
	return not isHideExcluded(part)
end
-- RenderFidelity biasanya tidak boleh ditulis saat game berjalan. Setelah
-- beberapa kali gagal, berhenti mencoba agar tidak membuang waktu per mesh
local meshFails = 0

-- Samakan keadaan objek dengan pengaturan saat ini (idempoten)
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
	elseif LIGHTS[cls] then
		setProp(obj, "Enabled", eff("lights") and not excluded, false)
		setProp(obj, "Shadows", eff("shadows") and not excluded, false)
	elseif cls == "BillboardGui" then
		-- Hanya batasi yang jaraknya lebih jauh dari batas (>= agar stabil
		-- setelah nilai kita sendiri terpasang)
		local cap = CONFIG.BillboardMaxDistance
		local want = eff("ui3d") and not excluded and obj.MaxDistance >= cap
		setProp(obj, "MaxDistance", want, cap)
	elseif cls == "Decal" or cls == "Texture" then
		local hideDecal = eff("decals") and not excluded and not isInCharacter(obj)
		setProp(obj, "Transparency", hideDecal, 1)
	elseif cls == "Humanoid" then
		setProp(obj, "DisplayDistanceType", eff("nametag") and not excluded,
			Enum.HumanoidDisplayDistanceType.None)
	elseif cls == "SurfaceAppearance" then
		if eff("pbr") and not excluded then
			removePBR(obj)
		end
	else
		local allowed = not excluded
		setProp(obj, "CastShadow", eff("shadows") and allowed, false)

		local mat = eff("materials") and allowed
		setProp(obj, "Material", mat, Enum.Material.SmoothPlastic)
		setProp(obj, "Reflectance", mat, 0)

		local hide = eff("hide") and allowed and not obj.CanCollide and canHide(obj)
		setProp(obj, "Transparency", hide, 1)

		-- Dipisah: RenderFidelity bisa gagal di sebagian objek, jangan sampai
		-- memutus langkah lain
		if MESHLIKE[cls] then
			local want = eff("mesh") and allowed
			if not want or meshFails < 5 then
				local ok = pcall(setProp, obj, "RenderFidelity", want, Enum.RenderFidelity.Performance)
				if not ok then
					meshFails += 1
					if meshFails == 5 then
						lastEvent = "Mesh ringan diblokir Roblox, dilewati"
						logError(lastEvent)
					end
				end
			end
		end
	end
end

-- ---------- Antrean pemrosesan (per frame, dengan batas waktu) ----------
local queue, head, tail = {}, 1, 0
local processed = setmetatable({}, { __mode = "k" }) -- obj -> versi pengaturan
local retries = setmetatable({}, { __mode = "k" })   -- obj -> jumlah percobaan ulang yang sudah dipakai
local MAX_RETRY = 2 -- total seumur objek, jadi error permanen tidak berulang tanpa batas
local version = 1
local baseBudget = CONFIG.FrameBudgetMs / 1000
local batchCount = 0
local errorCount = 0
local warnedCount = 0

local SCAN_SHARE = 0.4       -- bagian dari budget frame untuk memindai
local SCAN_CHECK_EVERY = 8   -- cek jam tiap 8 objek saat memindai
local SKIP_CHECK_EVERY = 32  -- cek jam tiap 32 objek yang dilewati
local BACKLOG_BOOST = 5000   -- antrean sepanjang ini dianggap menumpuk
local MAX_PENDING = 30000    -- batas antrean (pemindaian awal berhenti sementara; objek baru ditangkap pemindaian ulang)
local overflow = false
local scanCheckEvery = SCAN_CHECK_EVERY -- disesuaikan otomatis (lihat scanSome)
local SCAN_SLICE = 0.0003 -- target lama kerja antar pengecekan jam (detik)
local budgetDebt, lastDeadline = 0, 0 -- kelebihan waktu frame sebelumnya dipotong dari frame berikutnya

local rescan -- diisi di bawah (dipakai step untuk menangkap objek yang tertinggal)
local rescanPending = false
local scanActive = false -- true selama pemindaian ulang berjalan (untuk teks status)

-- Saat satu fitur diubah, hanya jenis objek yang terpengaruh yang diproses ulang
local FEATURE_CATS = {
	shadows = { "part", "light" },
	post = { "post" },
	particles = { "particle" },
	lights = { "light" },
	materials = { "part" },
	mesh = { "part" },
	hide = { "part" },
	decals = { "decal" },
	ui3d = { "billboard" },
	nametag = { "humanoid" },
	pbr = { "surface", "part" },
}
local dirty = { all = true, cats = {} }

local function wanted(cls)
	if dirty.all then
		return true
	end
	local cat = "part"
	if PARTICLES[cls] then
		cat = "particle"
	elseif LIGHTS[cls] then
		cat = "light"
	elseif POST_EFFECTS[cls] or cls == "Atmosphere" then
		cat = "post"
	elseif cls == "BillboardGui" then
		cat = "billboard"
	elseif cls == "Decal" or cls == "Texture" then
		cat = "decal"
	elseif cls == "Humanoid" then
		cat = "humanoid"
	elseif cls == "SurfaceAppearance" then
		cat = "surface"
	end
	return dirty.cats[cat] == true
end

-- Pemindaian bertahap: pohon objek ditelusuri sedikit demi sedikit tiap frame,
-- bukan sekali lewat GetDescendants yang bisa memakan puluhan ms di map besar.
-- scanLists[i] = daftar anak, scanIdx[i] = indeks berikutnya. Dua larik sejajar
-- dipakai agar tidak perlu membuat tabel pembungkus untuk tiap wadah.
local scanLists, scanIdx, scanTop = {}, {}, 0

-- Objek yang pernah diubah (untuk dipulihkan saat rescan) dimasukkan ke antrean
-- bertahap lewat daftar salinan ini, bukan sekaligus, supaya MAX_PENDING berlaku
local restoreList, restoreIdx, restoreN = {}, 1, 0

-- Kelas yang hampir selalu punya anak: langsung ambil daftar anak (satu panggilan).
-- Kelas lain (kebanyakan part tanpa anak) dicek dulu dengan probe murah yang tidak
-- membuat tabel, supaya tidak ada tabel kosong yang dibuang untuk tiap part.
local ALWAYS_HAS_KIDS = {
	Model = true,
	Folder = true,
	Actor = true,
	Tool = true,
	Accessory = true,
	Accoutrement = true,
	Hat = true,
	WorldModel = true,
}

local setStatus = function(_) end -- diisi saat UI dibuat

-- Pakai ulang tabel antrean agar tidak mengalokasi ulang; antrean yang sempat
-- sangat besar dilepas supaya memorinya bisa dibebaskan
local function resetQueue()
	if tail > 20000 then
		queue = {}
	else
		table.clear(queue)
	end
	head, tail = 1, 0
end

local function resetScan()
	table.clear(scanLists)
	table.clear(scanIdx)
	scanTop = 0
	table.clear(restoreList)
	restoreIdx, restoreN = 1, 0
end

-- Pindahkan objek pemulihan ke antrean selama masih ada ruang di bawah MAX_PENDING
local function feedRestore()
	while restoreIdx <= restoreN and tail - head + 1 < MAX_PENDING do
		local obj = restoreList[restoreIdx]
		restoreList[restoreIdx] = nil -- lepas rujukan kuat secepatnya
		restoreIdx += 1
		if obj and wanted(obj.ClassName) then
			tail += 1
			queue[tail] = obj
		end
	end
	if restoreIdx > restoreN then
		restoreIdx, restoreN = 1, 0
	end
end

-- Kelas yang tidak pernah menjadi induk objek yang kita cari: tidak perlu ditelusuri
local LEAF_CLASSES = {
	Weld = true, WeldConstraint = true, Motor6D = true, ManualWeld = true,
	Sound = true, Animation = true, Animator = true,
	StringValue = true, IntValue = true, NumberValue = true, BoolValue = true,
	ObjectValue = true, Color3Value = true, Vector3Value = true, CFrameValue = true,
	BrickColorValue = true, ClickDetector = true, ProximityPrompt = true,
	Camera = true, Terrain = true, Sky = true,
}
local leafCache = {}

local function isLeafClass(cls)
	local cached = leafCache[cls]
	if cached == nil then
		-- Kelas yang kita ubah (kecuali part) juga tidak membawa anak yang relevan
		cached = LEAF_CLASSES[cls] or PARTICLES[cls] or POST_EFFECTS[cls]
			or LIGHTS[cls] or SPECIAL[cls] or false
		leafCache[cls] = cached
	end
	return cached
end

-- Mengembalikan true jika pemindaian belum selesai
local function scanSome(deadline)
	local n = 0
	local lastCheck = os.clock()
	while scanTop > 0 do
		-- Antrean penuh: berhenti sebelum mengambil objek berikutnya. Indeks belum
		-- maju, jadi tidak ada objek yang hilang; pemindaian lanjut setelah antrean
		-- terkuras oleh tahap 2 (minimal satu objek diproses tiap frame)
		if tail - head + 1 >= MAX_PENDING then
			return true
		end
		local list, i = scanLists[scanTop], scanIdx[scanTop]
		local obj = list[i]
		if obj == nil then
			scanLists[scanTop] = nil
			scanIdx[scanTop] = nil
			scanTop -= 1
		else
			scanIdx[scanTop] = i + 1
			local cls = obj.ClassName
			local relevant = relevantCache[cls]
			if relevant == nil then
				relevant = isRelevant(obj)
			end
			if relevant and wanted(cls) then
				tail += 1
				queue[tail] = obj
			end
			-- Paling banyak satu daftar anak per objek; kelas daun dilewati sama sekali
			local kids
			if ALWAYS_HAS_KIDS[cls] then
				kids = obj:GetChildren()
			else
				local leaf = leafCache[cls]
				if leaf == nil then
					leaf = isLeafClass(cls)
				end
				if not leaf and obj:FindFirstChildWhichIsA("Instance") then
					kids = obj:GetChildren()
				end
			end
			if kids and #kids > 0 then
				scanTop += 1
				scanLists[scanTop] = kids
				scanIdx[scanTop] = 1
			end
			n += 1
			if n >= scanCheckEvery then
				n = 0
				local now = os.clock()
				if now >= deadline then
					return true
				end
				-- Adaptif: jarak antar pengecekan jam disesuaikan agar satu potongan
				-- kerja tetap pendek, terutama di HP yang lambat
				local slice = now - lastCheck
				lastCheck = now
				if slice > SCAN_SLICE then
					scanCheckEvery = math.max(1, math.floor(scanCheckEvery / 2))
				elseif slice < SCAN_SLICE / 4 then
					scanCheckEvery = math.min(32, scanCheckEvery * 2)
				end
			end
		end
	end
	return false
end
local function stepInner(dt)
	-- Budget menyesuaikan diri: kecil saat frame sedang lambat, dan sedikit
	-- lebih besar hanya jika frame sehat tetapi antrean menumpuk
	local budget = baseBudget
	if dt > 0.05 then
		budget = baseBudget * 0.25
	elseif dt > 0.034 then
		budget = baseBudget * 0.5
	elseif dt <= 0.022 and tail - head > BACKLOG_BOOST then
		budget = baseBudget * 2
	end

	-- Kelebihan waktu frame sebelumnya (satu operasi berat yang tidak bisa dipotong)
	-- dikurangkan dari budget frame ini
	budget = math.max(budget - budgetDebt, baseBudget * 0.25)
	local startTime = os.clock()
	local deadline = startTime + budget
	lastDeadline = deadline

	-- Tahap 1: pindai pohon objek (paling banyak SCAN_SHARE dari budget)
	if restoreN > 0 then
		feedRestore()
	end
	if scanTop > 0 then
		scanSome(startTime + budget * SCAN_SHARE)
	end

	-- Tahap 2: proses antrean. Jam dicek setelah setiap objek yang benar-benar
	-- diproses (bagian yang mahal) dan tiap SKIP_CHECK_EVERY objek yang dilewati,
	-- sehingga budget ditaati ketat. Minimal satu objek diproses per frame.
	local skipped = 0
	while head <= tail do
		local obj = queue[head]
		queue[head] = nil
		head += 1
		-- obj.Parent: lewati objek yang sudah dihapus dari game saat menunggu antrean
		if obj and obj.Parent and processed[obj] ~= version and isRelevant(obj) then
			processed[obj] = version
			local success, err = pcall(sync, obj)
			batchCount += 1
			totalProcessed += 1
			if success then
				retries[obj] = nil
			elseif (retries[obj] or 0) < MAX_RETRY and tail - head + 1 < MAX_PENDING then
				-- Gagal: coba lagi sekali lagi di akhir antrean (sync aman diulang karena
				-- nilai asli sudah tercatat); belum dihitung sebagai error
				retries[obj] = (retries[obj] or 0) + 1
				processed[obj] = nil
				tail += 1
				queue[tail] = obj
			else
				errorCount += 1
				totalErrors += 1
				if warnedCount < 5 then
					warnedCount += 1
					local message = "gagal memproses " .. obj:GetFullName() .. ": " .. tostring(err)
					warn("[MobileOptimizer] " .. message)
					logError(message)
				end
			end
			if os.clock() >= deadline then
				return
			end
		else
			skipped += 1
			if skipped % SKIP_CHECK_EVERY == 0 and os.clock() >= deadline then
				return
			end
		end
	end

	-- Antrean habis tapi pemindaian atau pemulihan belum selesai: lanjut di frame berikutnya
	if scanTop > 0 or restoreN > 0 then
		return
	end

	-- Selesai: reset dan matikan koneksi sampai ada pekerjaan baru
	resetQueue()
	clearCaches()
	if not rescanPending then
		dirty.all = false
		table.clear(dirty.cats)
	end
	if CONFIG.DebugPrint and batchCount > 0 then
		print(("[MobileOptimizer v%s] %d objek diproses, %d gagal"):format(VERSION, batchCount, errorCount))
	end
	-- Objek baru yang muncul sesekali tidak mengubah teks status (hindari kedip)
	if errorCount > 0 then
		setStatus(("Selesai, %d error (lihat tab Statistik)"):format(errorCount))
	elseif scanActive then
		setStatus(("Selesai (%d objek)"):format(batchCount))
	end
	scanActive = false
	batchCount = 0
	errorCount = 0
	if connection then
		connection:Disconnect()
		connection = nil
	end

	-- Ada objek baru yang tidak sempat masuk antrean karena penuh: pindai ulang
	-- (objek yang sudah diproses dilewati karena versinya sama)
	if overflow then
		overflow = false
		dirty.all = true -- objek yang terlewat bisa dari jenis apa saja
		rescan()
	end
end

local function step(dt)
	stepInner(dt)
	local over = os.clock() - lastDeadline
	budgetDebt = over > 0 and math.min(over, baseBudget * 2) or 0
end
local function ensureRunning()
	if not connection then
		connection = RunService.Heartbeat:Connect(step)
	end
end

-- Scan ulang seluruh objek (dipecah per frame oleh step)
rescan = function()
	resetScan() -- antrean dibiarkan: objek baru yang menunggu tidak boleh hilang
	clearCaches()
	scanLists[1] = { Lighting, Workspace }
	scanIdx[1] = 1
	scanTop = 1
	-- Objek yang pernah kita ubah tetapi sudah pindah dari Workspace/Lighting
	-- (misalnya tool di Backpack) tetap perlu dipulihkan
	for obj in pairs(saved) do
		restoreN += 1
		restoreList[restoreN] = obj
	end
	scanActive = true
	setStatus("Memproses...")
	ensureRunning()
end
-- keys = daftar fitur yang berubah; nil = semua jenis objek
local function scheduleRescan(keys)
	if keys then
		for _, key in ipairs(keys) do
			for _, cat in ipairs(FEATURE_CATS[key] or {}) do
				dirty.cats[cat] = true
			end
		end
	else
		dirty.all = true
	end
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
	-- Objek yang sudah diproses pada versi pengaturan ini tidak perlu antre lagi
	if processed[obj] == version then
		return
	end
	if obj.ClassName == "Humanoid" then
		table.clear(cache.char) -- model ini sekarang dianggap karakter
	end
	if isRelevant(obj) then
		-- Antrean terlalu panjang: jangan menumpuk lagi; objek ini akan tertangkap
		-- pemindaian ulang setelah antrean habis
		if tail - head + 1 >= MAX_PENDING then
			overflow = true
			return
		end
		tail += 1
		queue[tail] = obj
		ensureRunning()
	end
end

-- ---------- Aksi UI (dipakai tombol) ----------
local rows = {} -- tiap elemen: { refresh = function(animate) }

-- skipAnim = true untuk pembaruan awal tanpa animasi
local function refreshUI(skipAnim)
	for _, r in ipairs(rows) do
		r.refresh(not skipAnim)
	end
end

local function onToggle(key)
	if key then
		flags[key] = not flags[key]
		lastEvent = LABEL_OF[key] .. (flags[key] and " dinyalakan" or " dimatikan")
	else
		active = not active
		lastEvent = active and "Optimizer diaktifkan" or "Optimizer dinonaktifkan"
	end
	applyGlobal()
	refreshUI()
	if key == nil or OBJECT_FEATURE[key] then
		scheduleRescan(key and { key } or nil)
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
	lastEvent = "Level grafis diubah ke " .. n
	applyGlobal()
	refreshUI()
end

applyPreset = function(preset)
	restoreQuality()
	local changed = {}
	for key, value in pairs(preset.flags) do
		if flags[key] ~= value and OBJECT_FEATURE[key] then
			changed[#changed + 1] = key
		end
		flags[key] = value
	end
	qualityLevel = preset.level
	qualityTarget = resolveQuality(qualityLevel)
	applyGlobal()
	refreshUI()
	if #changed > 0 then
		scheduleRescan(changed)
	end
end

local function presetMatches(preset)
	if not active or qualityLevel ~= preset.level then
		return false
	end
	for key, value in pairs(preset.flags) do
		if flags[key] ~= value then
			return false
		end
	end
	return true
end

autoNeeded = function()
	return not presetMatches(PRESETS[1])
end
onAutoLow = function(fps)
	flags.auto = false
	local fpsText = math.floor(fps + 0.5)
	if presetMatches(PRESETS[1]) then
		lastEvent = ("Otomatis: FPS %d, tetapi sudah di preset Hemat"):format(fpsText)
		refreshUI()
	else
		lastEvent = ("Otomatis: preset Hemat aktif (FPS %d)"):format(fpsText)
		applyPreset(PRESETS[1])
	end
end
local function currentPresetName()
	for _, preset in ipairs(PRESETS) do
		if presetMatches(preset) then
			return preset.name
		end
	end
	return "Kustom"
end

local function countEnabled()
	local n = 0
	for _, f in ipairs(FEATURES) do
		if flags[f.key] then
			n += 1
		end
	end
	return n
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
		return localPlayer:GetNetworkPing() * 1000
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

local function readQuality()
	return settings().Rendering.QualityLevel
end
local function shortLevel(item)
	return (item.Name:gsub("^Level0*", ""))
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

-- ---------- Tema UI ----------
local C = {
	bg = Color3.fromHex("#101521"),       -- Midnight Navy
	panel = Color3.fromHex("#171F2D"),    -- Deep Navy
	card = Color3.fromHex("#202B3B"),
	accent = Color3.fromHex("#438BFF"),   -- Electric Blue
	on = Color3.fromHex("#35C98A"),       -- Emerald
	warn = Color3.fromHex("#FFB84D"),     -- Amber
	text = Color3.fromHex("#F4F6FA"),
	sub = Color3.fromHex("#9BA9BB"),
	-- Turunan dari palet (garis tipis, tombol sekunder, saklar mati) dan
	-- satu warna bahaya untuk FPS rendah / error
	line = Color3.fromHex("#2B384B"),
	soft = Color3.fromHex("#2B384B"),
	track = Color3.fromHex("#3A475B"),
	bad = Color3.fromHex("#F06262"),
}

local TWEEN_UI = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_PRESS = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local activeTweens = 0
local MAX_TWEENS = 6 -- batas animasi yang berjalan bersamaan

-- Jika AnimateUI mati atau sudah terlalu banyak animasi berjalan, nilai langsung
-- dipasang tanpa animasi
local function tween(inst, info, props)
	if not CONFIG.AnimateUI or activeTweens >= MAX_TWEENS then
		for k, v in pairs(props) do
			inst[k] = v
		end
		return
	end
	activeTweens += 1
	local released = false
	local function release()
		if not released then
			released = true
			activeTweens -= 1
		end
	end
	local t = TweenService:Create(inst, info, props)
	local conn
	conn = t.Completed:Connect(function()
		conn:Disconnect()
		release()
	end)
	task.delay(info.Time + 0.3, release) -- jaga-jaga jika Completed tidak pernah terpicu
	t:Play()
end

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

-- Border tipis (bukan garis mencolok)
local function thinBorder(parent, color, transparency)
	return new("UIStroke", {
		Color = color or C.line,
		Thickness = 1,
		Transparency = transparency or 0.3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

-- Efek tekan halus: lapisan putih tipis yang memudar masuk/keluar
local function addPress(btn, radius)
	local overlay = new("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
	}, btn)
	round(overlay, radius)
	btn.InputBegan:Connect(function(input)
		local inputType = input.UserInputType
		if inputType ~= Enum.UserInputType.Touch and inputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		tween(overlay, TWEEN_PRESS, { BackgroundTransparency = 0.9 })
		local conn
		conn = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				conn:Disconnect()
				tween(overlay, TWEEN_UI, { BackgroundTransparency = 1 })
			end
		end)
	end)
end

-- Saklar modern. Mengembalikan fungsi setState(on, animate, dim)
local function makeSwitch(parent)
	local pill = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(46, 26),
		BackgroundColor3 = C.track,
		BorderSizePixel = 0,
	}, parent)
	round(pill, 13)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(20, 20),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, pill)
	round(knob, 10)

	local last = nil
	return function(on, animate, dim)
		local color = on and C.on or C.track
		local pos = on and UDim2.new(1, -23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
		if last ~= on then
			if animate and last ~= nil then
				tween(pill, TWEEN_UI, { BackgroundColor3 = color })
				tween(knob, TWEEN_UI, { Position = pos })
			else
				pill.BackgroundColor3 = color
				knob.Position = pos
			end
			last = on
		end
		pill.BackgroundTransparency = dim and 0.5 or 0
		knob.BackgroundTransparency = dim and 0.3 or 0
	end
end

-- Kotak pesan di layar jika seluruh UI gagal dibuat (agar bisa difoto/dibaca
-- tanpa membuka Output)
local function showFatalNotice(message)
	pcall(function()
		local playerGui = localPlayer:WaitForChild("PlayerGui", 5)
		if not playerGui then
			return
		end
		local old = playerGui:FindFirstChild("MobileOptimizerError")
		if old then
			old:Destroy()
		end
		local g = new("ScreenGui", {
			Name = "MobileOptimizerError",
			ResetOnSpawn = false,
			DisplayOrder = 60,
			IgnoreGuiInset = true,
		})
		pcall(function()
			g.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
		end)
		local box = new("TextButton", {
			Position = UDim2.new(0, 12, 0, 12),
			Size = UDim2.fromOffset(340, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = C.card,
			AutoButtonColor = false,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Font = Enum.Font.Gotham,
			TextSize = 13,
			TextColor3 = C.text,
			Text = "Mobile Optimizer v" .. VERSION .. ": UI gagal dibuat.\n"
				.. "Optimasi tetap berjalan. Kirim pesan ini ke pengembang:\n\n"
				.. tostring(message) .. "\n\n(Ketuk untuk menutup)",
		}, g)
		round(box, 12)
		thinBorder(box, C.bad, 0.2)
		new("UIPadding", {
			PaddingTop = UDim.new(0, 12),
			PaddingBottom = UDim.new(0, 12),
			PaddingLeft = UDim.new(0, 14),
			PaddingRight = UDim.new(0, 14),
		}, box)
		box.Activated:Connect(function()
			g:Destroy()
		end)
		g.Parent = playerGui
	end)
end

local function buildUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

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
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	-- Hindari notch, area status, dan navigasi perangkat (jika didukung Roblox)
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)

	local imageUrl = "rbxassetid://" .. tostring(CONFIG.ButtonImageId)

	-- Fungsi yang diisi di bagian bawah (dipakai lebih awal oleh tombol)
	local placePanel
	local setUiScale

	-- ===== Tombol buka (gambar, bisa digeser) =====
	local openBtn = new("ImageButton", {
		Name = "OpenButton",
		Size = UDim2.fromOffset(48, 48),
		Position = UDim2.new(0, 12, 0.5, -24),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = 0.2,
		Image = imageUrl,
		ScaleType = Enum.ScaleType.Fit,
		AutoButtonColor = false,
	}, gui)
	round(openBtn, 14)
	local openFallback = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = C.text,
		Text = "OPT",
	}, openBtn)
	local openDot = new("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -1, 1, -1),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = C.on,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, openBtn)
	round(openDot, 6)
	local openDotStroke = new("UIStroke", { Color = C.bg, Thickness = 2 }, openDot)

	local function updateOpenImage()
		local loaded = openBtn.IsLoaded
		openFallback.Visible = not loaded
		openBtn.BackgroundTransparency = loaded and 1 or 0.2
	end
	openBtn:GetPropertyChangedSignal("IsLoaded"):Connect(updateOpenImage)
	updateOpenImage()

	-- ===== Jendela panel =====
	local panel = new("Frame", {
		Name = "Panel",
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(330, 360),
		BackgroundColor3 = C.bg,
		ClipsDescendants = true,
	}, gui)
	round(panel, 16)
	thinBorder(panel, C.line, 0.1)
	local panelScale = new("UIScale", { Scale = uiScalePct / 100 }, panel)

	-- ===== Header: logo, judul, versi, tutup =====
	local logo = new("Frame", {
		Position = UDim2.new(0, 14, 0, 6),
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = C.accent,
	}, panel)
	round(logo, 9)
	local logoLetter = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "M",
	}, logo)
	local logoImage = new("ImageLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Image = imageUrl,
		ScaleType = Enum.ScaleType.Fit,
	}, logo)
	local function updateLogo()
		local loaded = logoImage.IsLoaded
		logoLetter.Visible = not loaded
		logo.BackgroundTransparency = loaded and 1 or 0
	end
	logoImage:GetPropertyChangedSignal("IsLoaded"):Connect(updateLogo)
	updateLogo()

	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 56, 0, 5),
		Size = UDim2.new(1, -108, 0, 20),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.text,
		Text = "Mobile Optimizer",
	}, panel)
	local subtitle = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 56, 0, 24),
		Size = UDim2.new(1, -108, 0, 16),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = C.sub,
		Text = "v" .. VERSION,
	}, panel)
	local closeBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 6),
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = C.card,
		AutoButtonColor = false,
		TextColor3 = C.text,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		Text = "×",
	}, panel)
	round(closeBtn, 10)
	thinBorder(closeBtn)
	addPress(closeBtn, 10)

	-- ===== Kartu status: Optimizer aktif / nonaktif =====
	local statusCard = new("TextButton", {
		Position = UDim2.new(0, 12, 0, 46),
		Size = UDim2.new(1, -24, 0, 48),
		BackgroundColor3 = C.card,
		AutoButtonColor = false,
		Text = "",
	}, panel)
	round(statusCard, 12)
	thinBorder(statusCard)
	local statusDot = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = C.on,
		BorderSizePixel = 0,
	}, statusCard)
	round(statusDot, 5)
	local statusTitle = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 34, 0, 7),
		Size = UDim2.new(1, -100, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.text,
		Text = "Optimizer aktif",
	}, statusCard)
	local statusSub = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 34, 0, 25),
		Size = UDim2.new(1, -100, 0, 16),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = C.sub,
		Text = "",
	}, statusCard)
	local statusSwitch = makeSwitch(statusCard)
	statusCard.Activated:Connect(function()
		onToggle(nil)
	end)
	addPress(statusCard, 12)

	local lastActive = nil
	rows[#rows + 1] = {
		refresh = function(animate)
			statusSwitch(active, animate, false)
			local dotColor = active and C.on or C.sub
			if animate and lastActive ~= nil and lastActive ~= active then
				tween(statusDot, TWEEN_UI, { BackgroundColor3 = dotColor })
				tween(openDot, TWEEN_UI, { BackgroundColor3 = dotColor })
			else
				statusDot.BackgroundColor3 = dotColor
				openDot.BackgroundColor3 = dotColor
			end
			lastActive = active
			statusTitle.Text = active and "Optimizer aktif" or "Optimizer nonaktif"
			if active then
				statusSub.Text = ("%d fitur menyala · %s"):format(countEnabled(), currentPresetName())
			else
				statusSub.Text = "Semua pengaturan dikembalikan"
			end
		end,
	}

	-- ===== Navigasi dengan indikator aktif =====
	local TAB_KEYS = { "features", "stats", "info" }
	local TAB_NAMES = { features = "Fitur", stats = "Statistik", info = "Info" }

	local tabBar = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 12, 0, 100),
		Size = UDim2.new(1, -24, 0, 34),
	}, panel)
	new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = C.line,
		BorderSizePixel = 0,
	}, tabBar)
	local indicator = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, 0),
		Size = UDim2.new(1 / 3, -28, 0, 3),
		BackgroundColor3 = C.accent,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, tabBar)
	round(indicator, 2)

	local tabButtons = {}
	for i, key in ipairs(TAB_KEYS) do
		tabButtons[key] = new("TextButton", {
			Position = UDim2.new((i - 1) / 3, 0, 0, 0),
			Size = UDim2.new(1 / 3, 0, 1, -3),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			TextColor3 = C.sub,
			Text = TAB_NAMES[key],
		}, tabBar)
	end

	-- ===== Area konten =====
	local content = new("Frame", {
		Position = UDim2.new(0, 10, 0, 138),
		Size = UDim2.new(1, -20, 1, -168),
		BackgroundColor3 = C.panel,
	}, panel)
	round(content, 14)
	thinBorder(content, C.line, 0.5)
	local pageHolder = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 0, 8),
		Size = UDim2.new(1, -16, 1, -16),
	}, content)

	local pages = {}
	local currentTab = "features"
	local lastFps, lastPing = nil, nil
	local refreshStatsNow = function() end -- diisi setelah updateStats dibuat

	local function makePage(name)
		local page = new("ScrollingFrame", {
			Name = name,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = C.track,
			Visible = false,
		}, pageHolder)
		new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, page)
		new("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8) }, page)
		pages[name] = page
		return page
	end

	local featPage = makePage("features")
	local statsPage = makePage("stats")
	local infoPage = makePage("info")

	local function showTab(name, animate)
		currentTab = name
		for key, page in pairs(pages) do
			page.Visible = (key == name)
		end
		for i, key in ipairs(TAB_KEYS) do
			local selected = (key == name)
			local color = selected and C.text or C.sub
			if animate then
				tween(tabButtons[key], TWEEN_UI, { TextColor3 = color })
			else
				tabButtons[key].TextColor3 = color
			end
			if selected then
				local pos = UDim2.new((i - 1) / 3, 14, 1, 0)
				if animate then
					tween(indicator, TWEEN_UI, { Position = pos })
				else
					indicator.Position = pos
				end
			end
		end
		if name == "stats" then
			refreshStatsNow() -- langsung isi data, tidak menunggu tik berikutnya
		end
	end

	for _, key in ipairs(TAB_KEYS) do
		tabButtons[key].Activated:Connect(function()
			showTab(key, true)
		end)
	end

	-- ===== Footer: status pemrosesan =====
	local status = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 1, -26),
		Size = UDim2.new(1, -32, 0, 20),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = C.sub,
		Text = "Memproses...",
	}, panel)
	setStatus = function(text)
		status.Text = text
	end

	-- =====================================================
	-- Halaman Fitur
	-- =====================================================
	local order = 0
	local function nextOrder()
		order += 1
		return order
	end

	-- Preset: tiga kartu
	local presetRow = new("Frame", {
		LayoutOrder = nextOrder(),
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 62),
	}, featPage)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, presetRow)

	local presetCards = {}
	for i, preset in ipairs(PRESETS) do
		local b = new("TextButton", {
			LayoutOrder = i,
			Size = UDim2.new(1 / #PRESETS, -6, 1, 0),
			BackgroundColor3 = C.card,
			AutoButtonColor = false,
			Text = "",
		}, presetRow)
		round(b, 12)
		local stroke = thinBorder(b)
		local nameLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 10),
			Size = UDim2.new(1, -24, 0, 20),
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.text,
			Text = preset.name,
		}, b)
		new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 32),
			Size = UDim2.new(1, -24, 0, 16),
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.sub,
			Text = "Level " .. preset.level,
		}, b)
		b.Activated:Connect(function()
			lastEvent = "Preset " .. preset.name .. " diterapkan"
			applyPreset(preset)
		end)
		addPress(b, 12)
		presetCards[i] = { stroke = stroke, name = nameLabel, preset = preset, last = nil }
	end
	rows[#rows + 1] = {
		refresh = function(animate)
			for _, pc in ipairs(presetCards) do
				local match = presetMatches(pc.preset)
				local strokeColor = match and C.accent or C.line
				local strokeAlpha = match and 0 or 0.3
				local nameColor = match and C.accent or C.text
				if animate and pc.last ~= nil and pc.last ~= match then
					tween(pc.stroke, TWEEN_UI, { Color = strokeColor, Transparency = strokeAlpha })
					tween(pc.name, TWEEN_UI, { TextColor3 = nameColor })
				else
					pc.stroke.Color = strokeColor
					pc.stroke.Transparency = strokeAlpha
					pc.name.TextColor3 = nameColor
				end
				pc.last = match
			end
		end,
	}

	-- Baris pengatur angka (-/+), dipakai untuk level grafis dan ukuran UI
	local function makeStepperRow(title, desc, getText, onMinus, onPlus, isDim)
		local row = new("Frame", {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, 56),
			BackgroundColor3 = C.card,
		}, featPage)
		round(row, 12)
		thinBorder(row)
		local titleLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 9),
			Size = UDim2.new(1, -140, 0, 18),
			Font = Enum.Font.GothamMedium,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = C.text,
			Text = title,
		}, row)
		local descLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 28),
			Size = UDim2.new(1, -140, 0, 16),
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = C.sub,
			Text = desc,
		}, row)

		local function stepButton(text, xOffset, callback)
			local b = new("TextButton", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, xOffset, 0.5, 0),
				Size = UDim2.fromOffset(32, 32),
				BackgroundColor3 = C.soft,
				AutoButtonColor = false,
				TextColor3 = C.text,
				Font = Enum.Font.GothamBold,
				TextSize = 18,
				Text = text,
			}, row)
			round(b, 10)
			b.Activated:Connect(callback)
			addPress(b, 10)
			return b
		end
		stepButton("-", -88, onMinus)
		stepButton("+", -12, onPlus)
		local valueLabel = new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -44, 0.5, 0),
			Size = UDim2.fromOffset(44, 32),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 15,
			TextColor3 = C.text,
			Text = getText(),
		}, row)

		rows[#rows + 1] = {
			refresh = function()
				valueLabel.Text = getText()
				local transparency = isDim() and 0.5 or 0
				titleLabel.TextTransparency = transparency
				descLabel.TextTransparency = transparency
				valueLabel.TextTransparency = transparency
			end,
		}
	end

	makeStepperRow("Level grafis", "1 = paling ringan", function()
		return tostring(qualityLevel)
	end, function()
		setQualityLevel(qualityLevel - 1)
	end, function()
		setQualityLevel(qualityLevel + 1)
	end, function()
		return not eff("quality")
	end)

	-- Kategori + baris fitur
	local function sectionHeader(text)
		local label = new("TextLabel", {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			TextColor3 = C.sub,
			Text = string.upper(text),
		}, featPage)
		new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 2) }, label)
	end

	local function makeToggleRow(feature)
		local key = feature.key
		local iconId = CONFIG.Icons[key]
		local textX = iconId and 48 or 14

		local btn = new("TextButton", {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, 56),
			BackgroundColor3 = C.card,
			AutoButtonColor = false,
			Text = "",
		}, featPage)
		round(btn, 12)
		thinBorder(btn)

		if iconId then
			new("ImageLabel", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 14, 0.5, 0),
				Size = UDim2.fromOffset(24, 24),
				BackgroundTransparency = 1,
				Image = "rbxassetid://" .. tostring(iconId),
				ImageColor3 = C.accent,
				ScaleType = Enum.ScaleType.Fit,
			}, btn)
		end

		local titleLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, textX, 0, 9),
			Size = UDim2.new(1, -(textX + 66), 0, 18),
			Font = Enum.Font.GothamMedium,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = C.text,
			Text = feature.label,
		}, btn)
		local descLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, textX, 0, 28),
			Size = UDim2.new(1, -(textX + 66), 0, 16),
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = feature.warn and C.warn or C.sub,
			Text = feature.desc,
		}, btn)
		local setSwitch = makeSwitch(btn)

		btn.Activated:Connect(function()
			onToggle(key)
		end)
		addPress(btn, 12)

		rows[#rows + 1] = {
			refresh = function(animate)
				local dim = not active
				setSwitch(flags[key], animate, dim)
				local transparency = dim and 0.5 or 0
				titleLabel.TextTransparency = transparency
				descLabel.TextTransparency = transparency
			end,
		}
	end

	local lastGroup = nil
	for _, f in ipairs(FEATURES) do
		if f.group ~= lastGroup then
			lastGroup = f.group
			sectionHeader(f.group)
		end
		makeToggleRow(f)
	end

	-- Tampilan
	sectionHeader("Tampilan")
	makeStepperRow("Ukuran UI", "Skala tampilan panel", function()
		return uiScalePct .. "%"
	end, function()
		setUiScale(uiScalePct - 10)
	end, function()
		setUiScale(uiScalePct + 10)
	end, function()
		return false
	end)

	-- =====================================================
	-- Halaman Statistik
	-- =====================================================
	local HISTORY = 30
	local fpsHistory = {}
	local statValues = {}

	local function makeCard(parent, props)
		props.BackgroundColor3 = props.BackgroundColor3 or C.card
		local f = new("Frame", props, parent)
		round(f, 12)
		thinBorder(f)
		return f
	end

	-- FPS besar
	local fpsCard = makeCard(statsPage, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 98) })
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 10),
		Size = UDim2.new(0.5, 0, 0, 16),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.sub,
		Text = "FPS",
	}, fpsCard)
	statValues.fps = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 28),
		Size = UDim2.new(0.5, 0, 0, 56),
		Font = Enum.Font.GothamBold,
		TextSize = 44,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.text,
		Text = "--",
	}, fpsCard)
	local fpsPill = new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(88, 28),
		BackgroundColor3 = C.soft,
	}, fpsCard)
	round(fpsPill, 14)
	local fpsPillText = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = C.sub,
		Text = "Mengukur",
	}, fpsPill)
	local fpsHint = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 50),
		Size = UDim2.new(0.5, -14, 0, 36),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.sub,
		Text = "",
	}, fpsCard)

	-- Grafik FPS (lebih luas, garis acuan 30 FPS)
	local graphCard = makeCard(statsPage, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 140) })
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 10),
		Size = UDim2.new(0.5, 0, 0, 16),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.sub,
		Text = "Grafik FPS",
	}, graphCard)
	new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10),
		Size = UDim2.new(0.5, 0, 0, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.sub,
		Text = "30 detik terakhir",
	}, graphCard)
	local graph = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 34),
		Size = UDim2.new(1, -28, 0, 92),
	}, graphCard)
	new("Frame", { -- garis acuan 30 FPS
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = C.track,
		BorderSizePixel = 0,
	}, graph)
	new("TextLabel", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 0.5, -2),
		Size = UDim2.fromOffset(40, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.sub,
		Text = "30",
	}, graph)
	local bars = {}
	for i = 1, HISTORY do
		bars[i] = new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new((i - 1) / HISTORY, 0, 1, 0),
			Size = UDim2.new(1 / HISTORY, -2, 0, 0),
			BackgroundColor3 = C.track,
			BorderSizePixel = 0,
		}, graph)
		round(bars[i], 2)
	end

	-- Kartu kecil: ping, memori, instance, objek diproses
	local grid = new("Frame", {
		LayoutOrder = 3,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, statsPage)
	new("UIGridLayout", {
		CellSize = UDim2.new(0.5, -4, 0, 64),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)

	local function smallCard(cardOrder, key, title)
		local c = makeCard(grid, { LayoutOrder = cardOrder })
		new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 10),
			Size = UDim2.new(1, -28, 0, 16),
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.sub,
			Text = title,
		}, c)
		statValues[key] = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 28),
			Size = UDim2.new(1, -28, 0, 26),
			Font = Enum.Font.GothamBold,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.text,
			Text = "-",
		}, c)
	end
	smallCard(1, "ping", "Ping")
	smallCard(2, "memory", "Memori Roblox")
	smallCard(3, "instances", "Instance")
	smallCard(4, "done", "Objek diproses")

	-- Detail
	local detailCard = makeCard(statsPage, {
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, detailCard)
	new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, detailCard)

	local function detailRow(rowOrder, key, title)
		local row = new("Frame", {
			LayoutOrder = rowOrder,
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundTransparency = 1,
		}, detailCard)
		new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 0),
			Size = UDim2.new(0.5, -14, 1, 0),
			Font = Enum.Font.Gotham,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.sub,
			Text = title,
		}, row)
		statValues[key] = new("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 0),
			Size = UDim2.new(0.5, -14, 1, 0),
			Font = Enum.Font.GothamMedium,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = C.text,
			Text = "-",
		}, row)
	end
	detailRow(1, "quality", "Level grafis aktif")
	detailRow(2, "errors", "Error")
	detailRow(3, "device", "Input perangkat")
	detailRow(4, "screen", "Ukuran layar")
	statValues.device.Text = deviceText()

	local eventCard = makeCard(statsPage, {
		LayoutOrder = 5,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
	}, eventCard)
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, eventCard)
	new("TextLabel", {
		LayoutOrder = 1,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.text,
		Text = "Peristiwa terakhir",
	}, eventCard)
	local eventLabel = new("TextLabel", {
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.sub,
		Text = "-",
	}, eventCard)

	-- Log error (tampil hanya jika ada error)
	local logCard = makeCard(statsPage, {
		LayoutOrder = 6,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
	})
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
	}, logCard)
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, logCard)
	new("TextLabel", {
		LayoutOrder = 1,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.bad,
		Text = "Log error",
	}, logCard)
	local logLabel = new("TextLabel", {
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
		Text = "",
	}, logCard)

	-- Ubah teks/warna hanya jika berbeda, agar tidak memicu hitung ulang tata letak
	local function setText(label, text)
		if label.Text ~= text then
			label.Text = text
		end
	end

	local function setColor(label, color)
		if label.TextColor3 ~= color then
			label.TextColor3 = color
		end
	end

	local barState = {} -- nilai terakhir tiap batang; hanya yang berubah digambar ulang

	local function updateStats(fps, ping)
		-- Grafik
		local count = #fpsHistory
		for i = 1, HISTORY do
			local value = math.floor((fpsHistory[i - (HISTORY - count)] or 0) + 0.5)
			if barState[i] ~= value then
				barState[i] = value
				local bar = bars[i]
				bar.Size = UDim2.new(1 / HISTORY, -2, math.clamp(value / 60, 0, 1), 0)
				if value >= 45 then
					bar.BackgroundColor3 = C.on
				elseif value >= 30 then
					bar.BackgroundColor3 = C.warn
				elseif value > 0 then
					bar.BackgroundColor3 = C.bad
				else
					bar.BackgroundColor3 = C.track
				end
			end
		end

		-- FPS besar dan label kondisi
		local color, label = C.bad, "Berat"
		if fps >= 45 then
			color, label = C.on, "Lancar"
		elseif fps >= 30 then
			color, label = C.warn, "Cukup"
		end
		setText(statValues.fps, tostring(math.floor(fps + 0.5)))
		setColor(statValues.fps, color)
		setText(fpsPillText, label)
		setColor(fpsPillText, color)

		local hint = ""
		if saverOn then
			hint = "Hemat daya aktif: render 3D mati"
		elseif fps < 30 then
			hint = "HP berat: turunkan level grafis"
		elseif ping and ping > 200 then
			hint = "Ping tinggi: cek koneksi"
		end
		setText(fpsHint, hint)

		-- Kartu kecil
		setText(statValues.ping, ping and (math.floor(ping + 0.5) .. " ms") or "-")
		setColor(statValues.ping, (ping and ping > 200) and C.bad or C.text)
		local mem = readMemoryMb()
		setText(statValues.memory, mem and (math.floor(mem + 0.5) .. " MB") or "-")
		local inst = readInstanceCount()
		setText(statValues.instances, inst and fmtInt(inst) or "-")
		setText(statValues.done, fmtInt(totalProcessed))

		-- Detail
		local okQ, q = pcall(readQuality)
		if okQ and typeof(q) == "EnumItem" then
			if eff("quality") and q ~= qualityTarget then
				setText(statValues.quality, ("%s (target %s)"):format(shortLevel(q), shortLevel(qualityTarget)))
				setColor(statValues.quality, C.warn)
			else
				setText(statValues.quality, q.Name)
				setColor(statValues.quality, C.text)
			end
		else
			setText(statValues.quality, "-")
		end
		setText(statValues.errors, tostring(totalErrors))
		setColor(statValues.errors, totalErrors > 0 and C.bad or C.text)
		setText(statValues.screen, ("%d x %d"):format(gui.AbsoluteSize.X, gui.AbsoluteSize.Y))
		setText(eventLabel, lastEvent)

		-- Log error
		if #errorLog > 0 then
			logCard.Visible = true
			setText(logLabel, table.concat(errorLog, "\n"))
		else
			logCard.Visible = false
		end
	end
	refreshStatsNow = function()
		if lastFps then
			updateStats(lastFps, lastPing)
		end
	end

	-- =====================================================
	-- Halaman Info
	-- =====================================================
	local infoOrder = 0
	local function infoCard(title, body)
		infoOrder += 1
		local card = makeCard(infoPage, {
			LayoutOrder = infoOrder,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		})
		new("UIPadding", {
			PaddingTop = UDim.new(0, 12),
			PaddingBottom = UDim.new(0, 12),
			PaddingLeft = UDim.new(0, 14),
			PaddingRight = UDim.new(0, 14),
		}, card)
		new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, card)
		new("TextLabel", {
			LayoutOrder = 1,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 18),
			Font = Enum.Font.GothamBold,
			TextSize = 14,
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
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = C.sub,
			Text = body,
		}, card)
	end

	-- Kartu versi
	infoOrder += 1
	local heroCard = makeCard(infoPage, {
		LayoutOrder = infoOrder,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	new("UIPadding", {
		PaddingTop = UDim.new(0, 14),
		PaddingBottom = UDim.new(0, 14),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
	}, heroCard)
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, heroCard)
	local heroTop = new("Frame", {
		LayoutOrder = 1,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 44),
	}, heroCard)
	local heroLogo = new("Frame", {
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = C.accent,
	}, heroTop)
	round(heroLogo, 12)
	local heroLetter = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "M",
	}, heroLogo)
	local heroImage = new("ImageLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Image = imageUrl,
		ScaleType = Enum.ScaleType.Fit,
	}, heroLogo)
	local function updateHeroLogo()
		local loaded = heroImage.IsLoaded
		heroLetter.Visible = not loaded
		heroLogo.BackgroundTransparency = loaded and 1 or 0
	end
	heroImage:GetPropertyChangedSignal("IsLoaded"):Connect(updateHeroLogo)
	updateHeroLogo()
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 56, 0, 3),
		Size = UDim2.new(1, -56, 0, 20),
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.text,
		Text = "Mobile Optimizer",
	}, heroTop)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 56, 0, 24),
		Size = UDim2.new(1, -56, 0, 16),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.accent,
		Text = "Versi " .. VERSION,
	}, heroTop)
	new("TextLabel", {
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.sub,
		Text = "Menurunkan beban rendering di HP dengan mengubah tampilan di sisi kamu saja. "
			.. "Pemain lain dan server tidak terpengaruh.",
	}, heroCard)

	infoCard("Cara pakai", "Ketuk kartu untuk menyalakan atau mematikan fitur. Mematikan fitur "
		.. "mengembalikan nilai aslinya. Tombol bulat bisa digeser ke mana saja, ketuk sekali untuk "
		.. "membuka atau menutup panel. Tombol memudar sendiri saat tidak dipakai.")
	infoCard("Preset", "Hemat: semua pengurangan aktif (termasuk lampu dinamis), grafis level 1. "
		.. "Seimbang: visual lebih bagus, tetap ringan, grafis level 3. "
		.. "Cantik: hampir semua pengurangan mati, grafis level 8. "
		.. "Preset yang sedang berlaku diberi garis biru dan namanya tampil di kartu status; "
		.. "jika pengaturan diubah manual, namanya menjadi Kustom.")
	infoCard("Membaca FPS dan ping", "FPS di bawah 30 berarti HP yang berat (rendering). "
		.. "FPS normal tapi ping di atas 200 ms berarti koneksi bermasalah. "
		.. "Lihat grafik dan angkanya di tab Statistik. Angka Memori Roblox adalah memori yang "
		.. "dipakai Roblox di perangkat ini, bukan sisa RAM HP.")
	infoCard("Hemat daya", "Mematikan render 3D sehingga layar menjadi hitam, tetapi panel ini tetap "
		.. "tampil. Cocok saat AFK untuk menghemat baterai dan mengurangi panas. Matikan saklarnya "
		.. "untuk kembali. Jika layar tidak menjadi hitam, fitur ini dibatasi oleh game atau Roblox.")
	infoCard("Pengecualian", "Beri Tag atau Attribute NoOptimize pada objek yang tidak boleh diubah, "
		.. "atau isi ExcludeNames di bagian CONFIG pada script. Fitur part tembus lebih berhati-hati: "
		.. "karakter, tool, Seat, part Neon atau Glass, part besar, part yang tidak anchored, dan part "
		.. "dengan decal, lampu, ClickDetector, ProximityPrompt, atau SurfaceGui dilewati. Objek yang "
		.. "namanya (atau nama induknya) memuat kata seperti door, sign, light, window, atau water juga "
		.. "dilindungi. Atur lewat HideProtectWords, HideExcludeNames, tag NoHide, atau HideStrict.")
	infoCard("Catatan", "Tekstur PBR yang dilepas dipasang kembali saat saklarnya dimatikan. "
		.. "Chat dan player list bawaan mati selama saklarnya aktif. Mode otomatis pindah ke preset "
		.. "Hemat sekali saja jika FPS rendah terus selama sekitar 10 detik (setelah 5 detik pertama), dan tidak memantau saat aplikasi di background, optimizer sedang bekerja, Hemat daya aktif, atau sudah di preset Hemat. "
		.. "Grafik FPS hanya terisi saat panel terbuka. Jika ada error, lihat Log error di tab Statistik.")
	infoCard("Baru di v" .. VERSION, "Mengubah satu fitur hanya memproses ulang objek yang terkait. "
		.. "Pemeriksaan pengecualian dicache, tekstur PBR dipasang kembali bertahap, animasi buka panel "
		.. "lebih ringan, dan Mesh ringan berhenti mencoba jika diblokir Roblox.")

	-- =====================================================
	-- Posisi panel, ukuran, meter, buka/tutup
	-- =====================================================

	-- Tinggi bilah atas Roblox; tombol dan panel dijaga agar tidak menutupinya
	local function safeTop()
		local ok, topLeft = pcall(function()
			return GuiService:GetGuiInset()
		end)
		if ok and typeof(topLeft) == "Vector2" then
			return topLeft.Y
		end
		return 0
	end

	-- Posisi dan ukuran tombol dihitung dari nilai Position/Size (bukan
	-- AbsolutePosition) agar langsung akurat setelah tombol digeser
	local function buttonRect()
		local screen = gui.AbsoluteSize
		local p, s = openBtn.Position, openBtn.Size
		return p.X.Scale * screen.X + p.X.Offset,
			p.Y.Scale * screen.Y + p.Y.Offset,
			s.X.Offset,
			s.Y.Offset
	end

	-- Jaga agar tombol selalu berada di dalam layar dan di bawah bilah atas Roblox
	local function clampButton()
		local screen = gui.AbsoluteSize
		if screen.X <= 0 or screen.Y <= 0 then
			return
		end
		local x, y, w, h = buttonRect()
		local minY = safeTop()
		openBtn.Position = UDim2.fromOffset(
			math.clamp(x, 0, math.max(0, screen.X - w)),
			math.clamp(y, minY, math.max(minY, screen.Y - h))
		)
	end

	placePanel = function()
		local screen = gui.AbsoluteSize
		local s = uiScalePct / 100
		local top = safeTop() + 8
		local pw = math.min(330, (screen.X - 16) / s)
		local ph = math.min(440, (screen.Y - top - 8) / s)
		panel.Size = UDim2.fromOffset(pw, ph)
		local spw, sph = pw * s, ph * s -- ukuran setelah diskala
		local bx, by, bw, bh = buttonRect()
		local x = bx + bw + 8
		if x + spw > screen.X - 8 then
			x = bx - spw - 8
		end
		x = math.clamp(x, 8, math.max(8, screen.X - spw - 8))
		local y = math.clamp(by + bh / 2 - sph / 2, top, math.max(top, screen.Y - sph - 8))
		panel.Position = UDim2.fromOffset(x + spw / 2, y + sph / 2) -- AnchorPoint di tengah
	end

	setUiScale = function(pct)
		pct = math.clamp(pct, 80, 120)
		if pct == uiScalePct then
			return
		end
		uiScalePct = pct
		panelScale.Scale = pct / 100
		if panel.Visible then
			placePanel()
		end
		refreshUI()
	end

	-- Tombol memudar saat tidak dipakai
	local fadeToken = 0
	local function setButtonFaded(faded)
		local t = faded and 0.55 or 0
		tween(openBtn, TWEEN_UI, { ImageTransparency = t })
		tween(openFallback, TWEEN_UI, { TextTransparency = t })
		tween(openDot, TWEEN_UI, { BackgroundTransparency = t })
		tween(openDotStroke, TWEEN_UI, { Transparency = t })
	end
	local function wakeButton()
		fadeToken += 1
		setButtonFaded(false)
		if not CONFIG.FadeButton then
			return
		end
		local token = fadeToken
		task.delay(CONFIG.FadeDelay, function()
			if token == fadeToken and not panel.Visible then
				setButtonFaded(true)
			end
		end)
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
			lastFps, lastPing = fps, ping

			fpsHistory[#fpsHistory + 1] = fps
			if #fpsHistory > HISTORY then
				table.remove(fpsHistory, 1)
			end

			subtitle.Text = ("v%s · FPS %d · %s"):format(
				VERSION,
				math.floor(fps + 0.5),
				ping and (math.floor(ping + 0.5) .. " ms") or "- ms"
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
			fadeToken += 1
			setButtonFaded(false)
			placePanel()
			local target = panel.Position
			panel.Position = target + UDim2.fromOffset(0, 12)
			panel.Visible = true
			tween(panel, TWEEN_UI, { Position = target })
			startMeter()
		else
			panel.Visible = false
			stopMeter()
			wakeButton()
		end
	end

	closeBtn.Activated:Connect(function()
		setPanelVisible(false)
	end)

	-- Tombol buka: geser untuk memindahkan, ketuk untuk buka/tutup
	local function makeDraggable(btn, onTap, onPress)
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
			onPress()

			local moved = false
			local finished = false
			local startX, startY = input.Position.X, input.Position.Y
			local basePos = btn.Position
			local moveConn, endConn, endedConn

			-- Dipanggil sekali saat sentuhan selesai, dari salah satu sinyal
			-- (Changed atau InputEnded) supaya tombol tidak macet
			local function finish()
				if finished then
					return
				end
				finished = true
				if moveConn then
					moveConn:Disconnect()
				end
				if endConn then
					endConn:Disconnect()
				end
				if endedConn then
					endedConn:Disconnect()
				end
				pressed = false
				if moved then
					clampButton() -- rapikan: pastikan tombol tetap di dalam layar
					if panel.Visible then
						placePanel()
					else
						wakeButton()
					end
				else
					onTap()
				end
			end

			moveConn = UIS.InputChanged:Connect(function(changed)
				if changed ~= input and changed.UserInputType ~= Enum.UserInputType.MouseMovement then
					return
				end
				local dx = changed.Position.X - startX
				local dy = changed.Position.Y - startY
				if not moved and (dx * dx + dy * dy) > 64 then
					moved = true
				end
				if moved then
					btn.Position = UDim2.new(
						basePos.X.Scale, basePos.X.Offset + dx,
						basePos.Y.Scale, basePos.Y.Offset + dy
					)
				end
			end)

			endConn = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					finish()
				end
			end)
			endedConn = UIS.InputEnded:Connect(function(ended)
				if ended == input then
					finish()
				end
			end)
		end)
	end

	makeDraggable(openBtn, function()
		setPanelVisible(not panel.Visible)
	end, function()
		fadeToken += 1
		setButtonFaded(false)
	end)

	showTab("features", false)
	refreshUI(true)
	gui.Parent = playerGui
	wakeButton()

	-- Layar berubah ukuran (rotasi, split screen): rapikan tombol dan panel
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		clampButton()
		if panel.Visible then
			placePanel()
		end
	end)
end

-- ---------- Jalankan ----------
local addedConns = {} -- koneksi permanen; diputus saat pemain keluar
-- Level grafis diubah sistem lain (menu Roblox, script game)? Cukup dicatat;
-- kita tidak melawan perubahan itu supaya tidak terjadi tarik-menarik.
pcall(function()
	addedConns[#addedConns + 1] = settings().Rendering:GetPropertyChangedSignal("QualityLevel"):Connect(function()
		if not eff("quality") or os.clock() - lastSelfQuality < 1 then
			return
		end
		local ok, cur = pcall(function()
			return settings().Rendering.QualityLevel
		end)
		if ok and cur ~= qualityTarget then
			lastEvent = "Level grafis diubah sistem lain: " .. cur.Name
		end
	end)
end)

-- Saat pemain keluar: kembalikan pengaturan global (grafis, chat, render 3D)
Players.PlayerRemoving:Connect(function(player)
	if player == localPlayer then
		active = false
		for _, c in ipairs(addedConns) do
			c:Disconnect()
		end
		table.clear(addedConns)
		pcall(applyGlobal)
	end
end)
applyGlobal()

if CONFIG.ShowUI then
	local okUI, errUI = pcall(buildUI)
	if not okUI then
		warn("[MobileOptimizer] UI gagal dibuat: " .. tostring(errUI))
		showFatalNotice(errUI)
	end
end

rescan()
addedConns[#addedConns + 1] = Workspace.DescendantAdded:Connect(onAdded)
addedConns[#addedConns + 1] = Lighting.DescendantAdded:Connect(onAdded)
