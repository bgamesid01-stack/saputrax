local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local StarterGui = game:GetService("StarterGui")
local Stats = game:GetService("Stats")
local TweenService = game:GetService("TweenService")

-- ===== PENGATURAN (ubah sesuai selera) =====
local CONFIG = {
	ForceOnAllDevices = false,  -- true = aktif juga di PC (untuk tes)
	ShowUI = true,              -- tampilkan tombol dan panel
	ButtonImageId = 112357232258247, -- ID gambar (Image asset) untuk tombol buka dan logo
	FadeButton = true,          -- tombol memudar saat tidak dipakai
	FadeDelay = 3,              -- detik sebelum tombol memudar
	UIScalePercent = 100,       -- ukuran UI awal, 80 sampai 120
	QualityLevel = 3,           -- level grafis awal, 1 (paling ringan) sampai 10
	FrameBudgetMs = 2,          -- waktu maksimal per frame untuk memproses (ms), dicek setelah tiap objek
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
}
-- ===========================================

local VERSION = "1.4.2"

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
	{ key = "mesh",      group = G_OBJECT, label = "Mesh ringan",            desc = "Detail mesh diturunkan",             objects = true },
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
local function applySaver()
	local want = eff("saver") == true
	if want ~= saverOn then
		saverOn = want
		pcall(function()
			RunService:Set3dRenderingEnabled(not want)
		end)
	end
end

-- Mode otomatis: pantau FPS, pindah ke preset Hemat sekali jika terus rendah
local applyPreset -- diisi di bagian aksi UI
local onAutoLow -- diisi di bagian aksi UI
-- Koneksi pemroses antrean; mode otomatis memakainya untuk tahu kapan
-- optimizer sedang bekerja (FPS saat itu tidak mewakili)
local connection = nil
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
	local frames, acc, windows, low, maxDt, busy = 0, 0, 0, 0, 0, false
	autoConn = RunService.Heartbeat:Connect(function(dt)
		frames += 1
		acc += dt
		if dt > maxDt then
			maxDt = dt
		end
		if connection then
			busy = true -- optimizer sedang memproses objek, FPS saat ini tidak mewakili
		end
		if acc < 5 then
			return
		end
		local fps = frames / acc
		-- Jendela dilewati jika optimizer sedang bekerja atau game sempat berhenti
		-- lama (misalnya aplikasi di background)
		local skip = busy or maxDt > 1
		frames, acc, maxDt, busy = 0, 0, 0, false
		windows += 1
		if windows == 1 or skip then
			return -- jendela pertama diabaikan (game masih memuat)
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
-- bisa dipasang kembali. Nilai tabel bersifat weak: jika part-nya sudah hilang,
-- catatannya ikut hilang.
local pbrRemoved = setmetatable({}, { __mode = "v" })

local function removePBR(sa)
	local parent = sa.Parent
	if parent then
		pbrRemoved[sa] = parent
		sa.Parent = nil
	end
end

local function restorePBR()
	for sa, parent in pairs(pbrRemoved) do
		pbrRemoved[sa] = nil
		pcall(function()
			sa.Parent = parent
		end)
	end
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

-- Pengecualian khusus fitur "Part tembus transparan" (di luar NoOptimize dan
-- ExcludeNames yang berlaku untuk semua fitur)
local hideExcludeNames = {}
for _, name in ipairs(CONFIG.HideExcludeNames) do
	hideExcludeNames[name] = true
end

local NEVER_HIDE_CLASSES = { Seat = true, VehicleSeat = true, SpawnLocation = true }

local function isHideExcluded(obj)
	local cur = obj
	while cur and cur ~= Workspace and cur ~= game do
		if hideExcludeNames[cur.Name]
			or cur:GetAttribute(CONFIG.HideExcludeTag) == true
			or CollectionService:HasTag(cur, CONFIG.HideExcludeTag) then
			return true
		end
		cur = cur.Parent
	end
	return false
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

  wantOn = true  : pasang newValue. Jika nilai saat ini berbeda dari newValue
                   (pertama kali, atau game mengubahnya), simpan nilai saat
                   ini sebagai nilai asli lalu pasang newValue.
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
			store[key] = cur
		end
	else
		local store = saved[obj]
		if store then
			local old = store[key]
			if old ~= nil then
				-- Pulihkan dulu; catatan dihapus hanya jika tidak ada error,
				-- sehingga percobaan berikutnya masih bisa memulihkan
				if obj[key] == newValue then
					obj[key] = old
				end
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
	-- Neon biasanya lampu, laser, atau papan: cek material aslinya
	local store = saved[part]
	local material = (store and store.Material) or part.Material
	if material == Enum.Material.Neon then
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
	-- Part interaktif atau pembawa tampilan (papan, layar)
	if part:FindFirstChildOfClass("ClickDetector")
		or part:FindFirstChildOfClass("ProximityPrompt")
		or part:FindFirstChildOfClass("SurfaceGui") then
		return false
	end
	if isInCharacter(part) or isWearable(part) then
		return false
	end
	return not isHideExcluded(part)
end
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
			pcall(setProp, obj, "RenderFidelity", eff("mesh") and allowed, Enum.RenderFidelity.Performance)
		end
	end
end

-- ---------- Antrean pemrosesan (per frame, dengan batas waktu) ----------
local queue, head, tail = {}, 1, 0
local processed = setmetatable({}, { __mode = "k" }) -- obj -> versi pengaturan
local version = 1
local baseBudget = CONFIG.FrameBudgetMs / 1000
local batchCount = 0
local errorCount = 0
local warnedCount = 0

-- Pemindaian bertahap: pohon objek ditelusuri sedikit demi sedikit tiap frame,
-- bukan sekali lewat GetDescendants yang bisa memakan puluhan ms di map besar.
-- Setiap elemen scanStack adalah { daftar anak, indeks berikutnya }.
local scanStack, scanTop = {}, 0
local SCAN_SHARE = 0.4 -- bagian dari budget frame untuk memindai

local setStatus = function(_) end -- diisi saat UI dibuat

-- Mengembalikan true jika pemindaian belum selesai
local function scanSome(deadline)
	local n = 0
	while scanTop > 0 do
		local frame = scanStack[scanTop]
		local obj = frame[1][frame[2]]
		if obj == nil then
			scanStack[scanTop] = nil
			scanTop -= 1
		else
			frame[2] += 1
			if isRelevant(obj) then
				tail += 1
				queue[tail] = obj
			end
			local kids = obj:GetChildren()
			if #kids > 0 then
				scanTop += 1
				scanStack[scanTop] = { kids, 1 }
			end
			n += 1
			if n % 64 == 0 and os.clock() >= deadline then
				return true
			end
		end
	end
	return false
end

local function step(dt)
	-- Budget menyesuaikan diri: kecil saat frame sedang lambat
	local budget = baseBudget
	if dt > 0.05 then
		budget = baseBudget * 0.25
	elseif dt > 0.034 then
		budget = baseBudget * 0.5
	end

	local startTime = os.clock()
	local deadline = startTime + budget

	-- Tahap 1: pindai pohon objek (paling banyak SCAN_SHARE dari budget)
	if scanTop > 0 then
		scanSome(startTime + budget * SCAN_SHARE)
	end

	-- Tahap 2: proses antrean. Jam dicek setelah setiap objek yang benar-benar
	-- diproses (bagian yang mahal) dan tiap 64 objek yang dilewati, sehingga
	-- budget ditaati ketat. Minimal satu objek diproses per frame.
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
			if not success then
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
			if skipped % 64 == 0 and os.clock() >= deadline then
				return
			end
		end
	end

	-- Antrean habis tapi pemindaian belum selesai: lanjut di frame berikutnya
	if scanTop > 0 then
		return
	end

	-- Selesai: reset dan matikan koneksi sampai ada pekerjaan baru
	queue, head, tail = {}, 1, 0
	if CONFIG.DebugPrint and batchCount > 0 then
		print(("[MobileOptimizer v%s] %d objek diproses, %d gagal"):format(VERSION, batchCount, errorCount))
	end
	if errorCount > 0 then
		setStatus(("Selesai, %d error (lihat tab Statistik)"):format(errorCount))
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
	queue, head, tail = {}, 1, 0
	scanStack, scanTop = { { { Lighting, Workspace }, 1 } }, 1
	-- Objek yang pernah kita ubah tetapi sudah pindah dari Workspace/Lighting
	-- (misalnya tool di Backpack) tetap perlu dipulihkan
	for obj in pairs(saved) do
		tail += 1
		queue[tail] = obj
	end
	ensureRunning()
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
	lastEvent = "Level grafis diubah ke " .. n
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

local function tween(inst, info, props)
	TweenService:Create(inst, info, props):Play()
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
	smallCard(2, "memory", "Memori")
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

	local function updateStats(fps, ping)
		-- Grafik
		local count = #fpsHistory
		for i = 1, HISTORY do
			local value = fpsHistory[i - (HISTORY - count)] or 0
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

		-- FPS besar dan label kondisi
		local color, label = C.bad, "Berat"
		if fps >= 45 then
			color, label = C.on, "Lancar"
		elseif fps >= 30 then
			color, label = C.warn, "Cukup"
		end
		statValues.fps.Text = tostring(math.floor(fps + 0.5))
		statValues.fps.TextColor3 = color
		fpsPillText.Text = label
		fpsPillText.TextColor3 = color

		if saverOn then
			fpsHint.Text = "Hemat daya aktif: render 3D mati"
		elseif fps < 30 then
			fpsHint.Text = "HP berat: turunkan level grafis"
		elseif ping and ping > 200 then
			fpsHint.Text = "Ping tinggi: cek koneksi"
		else
			fpsHint.Text = ""
		end

		-- Kartu kecil
		statValues.ping.Text = ping and (math.floor(ping + 0.5) .. " ms") or "-"
		statValues.ping.TextColor3 = (ping and ping > 200) and C.bad or C.text
		local mem = readMemoryMb()
		statValues.memory.Text = mem and (math.floor(mem + 0.5) .. " MB") or "-"
		local inst = readInstanceCount()
		statValues.instances.Text = inst and fmtInt(inst) or "-"
		statValues.done.Text = fmtInt(totalProcessed)

		-- Detail
		local okQ, q = pcall(function()
			return settings().Rendering.QualityLevel
		end)
		statValues.quality.Text = (okQ and typeof(q) == "EnumItem") and q.Name or "-"
		statValues.errors.Text = tostring(totalErrors)
		statValues.errors.TextColor3 = totalErrors > 0 and C.bad or C.text
		statValues.screen.Text = ("%d x %d"):format(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
		eventLabel.Text = lastEvent

		-- Log error
		if #errorLog > 0 then
			logCard.Visible = true
			logLabel.Text = table.concat(errorLog, "\n")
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
		.. "Lihat grafik dan angkanya di tab Statistik.")
	infoCard("Hemat daya", "Mematikan render 3D sehingga layar menjadi hitam, tetapi panel ini tetap "
		.. "tampil. Cocok saat AFK untuk menghemat baterai dan mengurangi panas. Matikan saklarnya "
		.. "untuk kembali. Jika layar tidak menjadi hitam, fitur ini dibatasi oleh game atau Roblox.")
	infoCard("Pengecualian", "Beri Tag atau Attribute NoOptimize pada objek yang tidak boleh diubah, "
		.. "atau isi ExcludeNames di bagian CONFIG pada script. Fitur part tembus punya "
		.. "pengecualian sendiri: NoHide atau HideExcludeNames. Karakter, tool, Seat, part Neon, "
		.. "part besar, serta part dengan ClickDetector, ProximityPrompt, atau SurfaceGui "
		.. "otomatis dilewati.")
	infoCard("Catatan", "Tekstur PBR yang dilepas dipasang kembali saat saklarnya dimatikan. "
		.. "Chat dan player list bawaan mati selama saklarnya aktif. Mode otomatis pindah ke preset "
		.. "Hemat sekali saja jika FPS rendah terus selama sekitar 10 detik (setelah 5 detik pertama). "
		.. "Grafik FPS hanya terisi saat panel terbuka. Jika ada error, lihat Log error di tab Statistik.")
	infoCard("Baru di v" .. VERSION, "Nilai asli lebih aman dipulihkan, termasuk untuk objek yang sudah "
		.. "pindah dari Workspace. Pemindaian ulang dipecah per frame, tekstur PBR bisa dikembalikan, "
		.. "mode otomatis tidak salah baca saat optimizer sedang bekerja, budget frame ditaati lebih "
		.. "ketat, dan fitur part tembus punya lebih banyak pengecualian.")

	-- =====================================================
	-- Posisi panel, ukuran, meter, buka/tutup
	-- =====================================================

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

	-- Jaga agar tombol selalu berada di dalam layar
	local function clampButton()
		local screen = gui.AbsoluteSize
		if screen.X <= 0 or screen.Y <= 0 then
			return
		end
		local x, y, w, h = buttonRect()
		openBtn.Position = UDim2.fromOffset(
			math.clamp(x, 0, math.max(0, screen.X - w)),
			math.clamp(y, 0, math.max(0, screen.Y - h))
		)
	end

	placePanel = function()
		local screen = gui.AbsoluteSize
		local s = uiScalePct / 100
		local pw = math.min(330, (screen.X - 16) / s)
		local ph = math.min(440, (screen.Y - 16) / s)
		panel.Size = UDim2.fromOffset(pw, ph)
		local spw, sph = pw * s, ph * s -- ukuran setelah diskala
		local bx, by, bw, bh = buttonRect()
		local x = bx + bw + 8
		if x + spw > screen.X - 8 then
			x = bx - spw - 8
		end
		x = math.clamp(x, 8, math.max(8, screen.X - spw - 8))
		local y = math.clamp(by + bh / 2 - sph / 2, 8, math.max(8, screen.Y - sph - 8))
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
			local target = uiScalePct / 100
			panelScale.Scale = target * 0.94
			panel.Visible = true
			tween(panelScale, TWEEN_UI, { Scale = target })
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
-- Level grafis diubah sistem lain (menu Roblox, script game)? Cukup dicatat;
-- kita tidak melawan perubahan itu supaya tidak terjadi tarik-menarik.
pcall(function()
	settings().Rendering:GetPropertyChangedSignal("QualityLevel"):Connect(function()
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
Workspace.DescendantAdded:Connect(onAdded)
Lighting.DescendantAdded:Connect(onAdded)
