--!nocheck
-- DmaineHub | Anime Pixel Legend (v1.3.6.4) — Hardcoded Raid Bosses, Event Mode Rename & Mutual Exclusion

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local unpackFn = table.unpack or unpack

local function getExecutorEnv(): { [string]: any }
	local ok, env = pcall(function()
		if type(getgenv) == "function" then
			return getgenv()
		end
		local okF, fenv = pcall(function()
			local fn = (debug and (debug :: any).getfenv) or nil
			return type(fn) == "function" and fn(0) or _G
		end)
		return okF and fenv or _G
	end)
	return (ok and type(env) == "table") and env or {}
end

local EXEC_ENV = getExecutorEnv()
local QUEUE_TELEPORT_FN = EXEC_ENV.queue_on_teleport
	or EXEC_ENV.queueonteleport
	or (EXEC_ENV.syn and EXEC_ENV.syn.queue_on_teleport)
	or nil

export type GamePaths = {
	root: string,
	gameDir: string,
	configsDir: string,
	autoloadFile: string,
	metaFile: string,
	logFile: string,
	playCacheFile: string,
	loaderFile: string,
	legacyLoaderFile: string,
}

export type PlayModeId =
	"AutoStory"
	| "AutoStage"
	| "AutoRaid"
	| "BossRush"
	| "Infinite"
	| "ElemRush"
	| "WorldBoss"
	| "Arena"
	| "EventRaid"

export type HubFns = {
	stopAlertSound: (() -> ())?,
	setMinimized: ((boolean) -> ())?,
	refreshNavStyles: ((number) -> ())?,
	showConfirm: ((string, string, string?, (() -> ())?) -> ())?,
	dismissHitBanner: (() -> ())?,
	showTargetPullBanner: ((string, string?, string?) -> ())?,
	triggerPersistentAlert: ((string, string, string) -> ())?,
	rebuildWatchlistRows: (() -> ())?,
	refreshCharts: (() -> ())?,
	refreshSummonUi: (() -> ())?,
	refreshConfigList: (() -> ())?,
	runSummonBatch: (() -> ())?,
	syncTracker: (() -> ())?,
	refreshPlayUi: (() -> ())?,
	tickPlayModes: (() -> ())?,
	resetPlayCache: (() -> ())?,
	startEventRaidWorker: ((number) -> ())?,
}

local THEME = {
	Bg = Color3.fromRGB(15, 12, 16),
	Sidebar = Color3.fromRGB(20, 14, 18),
	Surface = Color3.fromRGB(26, 16, 22),
	Card = Color3.fromRGB(32, 19, 25),
	CardHover = Color3.fromRGB(43, 22, 31),
	Border = Color3.fromRGB(235, 30, 60),
	BorderDark = Color3.fromRGB(95, 8, 22),
	Hover = Color3.fromRGB(217, 4, 41),
	Text = Color3.fromRGB(245, 240, 242),
	Muted = Color3.fromRGB(178, 160, 168),
	Ok = Color3.fromRGB(255, 82, 110),
	Queue = Color3.fromRGB(245, 180, 95),
	Soft = Color3.fromRGB(130, 195, 255),
	Mint = Color3.fromRGB(120, 230, 175),
}

local DEFAULT_ALERT_SOUND = "rbxassetid://9118823106"
local LOADER_URL: string? = "https://raw.githubusercontent.com/DmaineHub/AnimePixelLegends/refs/heads/main/loader.lua"
local ROOT_FOLDER = "DmaineHub"
local GAME_NAME = "Anime Pixel Legends"

local SHARED_ROSTER_MODULES = {
	"RosterMythics",
	"RosterKnights",
	"RosterGreatTomb",
	"Roster8",
	"RosterAnime",
	"RosterHealers",
	"Roster7",
	"RosterMasks",
}

local PITY_TIERS = {
	{ label = "NORMAL (x1)", pityPerPull = 1, gemsPerPull = 100 },
	{ label = "GOLD (x15)", pityPerPull = 15, gemsPerPull = 1000 },
	{ label = "DIAMOND (x75)", pityPerPull = 75, gemsPerPull = 5000 },
}

local SUMMON_MULTIPLIERS = { 1, 10, 50 }
local STORY_DIFF_TIERS = { "NORMAL", "NIGHTMARE", "ABYSS" }
local RAID_DIFF_TIERS = { "NORMAL", "NIGHTMARE", "ABYSS" }
local EVENT_DIFF_TIERS = { "NORMAL", "NIGHTMARE", "BLIZZARD" }
local EVENT_REPLAY_MODES = { "UI_FIRST", "REMOTE_ONLY", "BACK_RESET" }
local ELEM_BOSS_PRESETS = { "ADAM", "PUCK", "IFRIT", "GUANYIN", "STATUE OF GOD" }

-- Hardcoded Raid Boss registry (manually add future bosses here)
local RAID_BOSS_REGISTRY: { { id: string, label: string } } = {
	{ id = "raid_gun", label = "ARSENAL HORROR" },
	{ id = "rb_golem", label = "SIEGE GOLEM" },
	{ id = "rb_twin",  label = "TWIN DEVILS" },
}

local RAID_ID_TO_LABEL: { [string]: string } = {}
local RAID_LABEL_TO_ID: { [string]: string } = {}
for _, entry in ipairs(RAID_BOSS_REGISTRY) do
	RAID_ID_TO_LABEL[entry.id] = entry.label
	RAID_LABEL_TO_ID[string.upper(entry.label)] = entry.id
end

local EVENT_DIFF_MAP: { [string]: number } = {
	NORMAL = 1,
	NIGHTMARE = 2,
	BLIZZARD = 3,
}

local STORY_DIFF_MAP: { [string]: number } = {
	NORMAL = 1,
	HARD = 2,
	NIGHTMARE = 2,
	ABYSS = 3,
}

local PLAY_GRID_MODES = {
	{ id = "AutoStory",  title = "STORY",          tag = "CAMPAIGN",   hasDiff = true,  diffs = STORY_DIFF_TIERS },
	{ id = "AutoStage",  title = "STAGE FARM",     tag = "GUARDED",    hasStage = true },
	{ id = "AutoRaid",   title = "RAID BOSS",      tag = "HARDCODED",  hasDiff = true,  diffs = RAID_DIFF_TIERS, hasRaidBoss = true },
	{ id = "EventRaid",  title = "EVENT MODE",     tag = "SOLO+START", hasDiff = true,  diffs = EVENT_DIFF_TIERS, isEvent = true },
	{ id = "Infinite",   title = "INFINITE TOWER", tag = "ENDLESS",    hasWave = true },
	{ id = "ElemRush",   title = "ELEMENTAL RUSH", tag = "DAILY CAP",  hasBoss = true,  bosses = ELEM_BOSS_PRESETS },
	{ id = "BossRush",   title = "BOSS RUSH",      tag = "GUARDED",    desc = "Auto-continue; leave locked" },
	{ id = "WorldBoss",  title = "WORLD BOSS",     tag = "SPAWN WATCH",desc = "Auto-join on cycle" },
	{ id = "Arena",      title = "ARENA",          tag = "OPT-IN",     desc = "Manual-safe queue" },
}

local PACING_MODES = {
	{ name = "TURBO", base = 0.35, jitter = 0.12 },
	{ name = "ADAPTIVE", base = 0.55, jitter = 0.25 },
	{ name = "SAFE", base = 1.05, jitter = 0.35 },
}

local function trim(str: any): string
	local s = tostring(str or "")
	s = string.gsub(s, "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	return s
end

local function normalizeEventDiff(raw: any): string
	local up = string.upper(trim(tostring(raw or "NORMAL")))
	if up == "NIGHTMARE" then return "NIGHTMARE" end
	if up == "BLIZZARD" then return "BLIZZARD" end
	return "NORMAL"
end

local function sanitizeConfigName(raw: any): string
	local s = trim(raw)
	s = string.gsub(s, "[^%w_%- ]", "")
	s = string.gsub(s, " +", "_")
	return s
end

local function normalizeSoundId(raw: any): string
	local s = trim(raw)
	if s == "" then return DEFAULT_ALERT_SOUND end
	if string.match(s, "^%d+$") then return "rbxassetid://" .. s end
	return s
end

local function nowEpoch(): number
	local ok, srv = pcall(function() return workspace:GetServerTimeNow() end)
	if ok and type(srv) == "number" and srv > 0 then return srv end
	return os.time()
end

local function formatCommas(n: any): string
	local s = tostring(math.floor(tonumber(n) or 0))
	while true do
		local nextS, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = nextS
		if k == 0 then break end
	end
	return s
end

local function parseFirstNumber(raw: any): number?
	if type(raw) == "number" then return raw end
	if type(raw) ~= "string" then return nil end
	local m = string.match(raw, "([%d,]+)")
	if not m then return nil end
	return tonumber((string.gsub(m, ",", "")))
end

local function parseClockSeconds(txt: string): number?
	local h, m, s = string.match(txt, "(%d+):(%d%d):(%d%d)")
	if h and m and s then
		return (tonumber(h) or 0) * 3600 + (tonumber(m) or 0) * 60 + (tonumber(s) or 0)
	end
	local mm, ss = string.match(txt, "(%d+):(%d%d)")
	if mm and ss then
		return (tonumber(mm) or 0) * 60 + (tonumber(ss) or 0)
	end
	return nil
end

local function prettifySlug(slug: any): string
	local s = string.gsub(tostring(slug or ""), "[_%-]+", " ")
	return string.upper(trim(s))
end

local function normalizeHardcodedRaidId(raw: any): string
	local s = string.lower(trim(tostring(raw or "")))
	if RAID_ID_TO_LABEL[s] then return s end
	if s == "arsenal_horror" or s == "gun_devil" or s == "gun" then return "raid_gun" end
	if s == "siege_golem" or s == "golem" then return "rb_golem" end
	if s == "twin_devils" or s == "twin" then return "rb_twin" end
	local byLabel = RAID_LABEL_TO_ID[string.upper(s)]
	if byLabel then return byLabel end
	return "raid_gun"
end

local function prettifyRaidBossId(raw: any): string
	local id = normalizeHardcodedRaidId(raw)
	return RAID_ID_TO_LABEL[id] or "ARSENAL HORROR"
end

local function buildGamePaths(gameName: string?): GamePaths
	local safeGame = string.gsub(tostring(gameName or "Default"), '[<>:"/\\|?*]', "")
	safeGame = trim(safeGame)
	if safeGame == "" then safeGame = "Default" end
	local base = ROOT_FOLDER .. "/" .. safeGame
	return {
		root = ROOT_FOLDER,
		gameDir = base,
		configsDir = base .. "/configs",
		autoloadFile = base .. "/autoload.txt",
		metaFile = base .. "/runtime_meta.json",
		logFile = base .. "/summon_log.json",
		playCacheFile = base .. "/play_cache.json",
		loaderFile = base .. "/loader.lua",
		legacyLoaderFile = ROOT_FOLDER .. "/apl_main.lua",
	}
end

local initialPaths: GamePaths = buildGamePaths(GAME_NAME)
local initialFns: HubFns = {}

local HUB = {
	lp = Players.LocalPlayer,
	ui = {} :: { [string]: any },
	paths = initialPaths,
	fns = initialFns,
	api = {
		hasFileApi = (type(EXEC_ENV.writefile) == "function") and (type(EXEC_ENV.readfile) == "function") and (type(EXEC_ENV.isfile) == "function"),
		hasMakeFolder = type(EXEC_ENV.makefolder) == "function",
		hasDelFile = type(EXEC_ENV.delfile) == "function",
		hasListFiles = type(EXEC_ENV.listfiles) == "function",
		hasClipboard = type(EXEC_ENV.setclipboard) == "function",
		queueTeleportFn = type(QUEUE_TELEPORT_FN) == "function" and QUEUE_TELEPORT_FN or nil,
	},
	state = {
		unmounted = false,
		lastRosterTotal = 0,
		lastPrioritySignature = "",
		autoExecEnabled = true,
		alertNextEnabled = true,
		alertLiveEnabled = true,
		soundMuted = false,
		soundVolume = 0.65,
		alertSoundId = DEFAULT_ALERT_SOUND,
		pulseEnabled = true,
		preferAttributes = true,
		pauseWhenMinimized = false,
		selectedTierIdx = 1,
		toggleKey = Enum.KeyCode.RightShift,
		isBindingKey = false,
		isMinimized = false,
		autoSummonEnabled = false,
		selectedMultiplier = 50,
		gemReserveFloor = 5000,
		pacingIdx = 2,
		summonCooldown = 0.55,
		effectiveDelay = 0.55,
		avgLatencyMs = 0,
		consecutiveErrors = 0,
		maxErrorsBeforeTrip = 3,
		autoSkipPreviews = true,
		pauseOnTargetHit = true,
		stopOnNewUnit = false,
		minStarStop = 6,
		summonBusy = false,
		autoSummonPausedByHit = false,
		pullsSentCount = 0,
		unitsPulledCount = 0,
		previewsDismissedCount = 0,
		totalRefundGems = 0,
		grossCostEstimate = 0,
		lastRollSummary = "None yet",
		currentLiveSlug = nil :: string?,
		currentLiveLabel = "--",
		lastAlertCycleKey = nil :: string?,
		lastFeaturedKey = nil :: string?,
		lastSummary = "",
		lastWatchedGlowState = "",
		selectedConfigName = nil :: string?,
		autoloadConfigName = nil :: string?,
		confirmCallback = nil :: (() -> ())?,
		volIdx = 3,
		cachedGemSource = nil :: any,

		-- Mutual-exclusion & remote lock guards (v1.3.6.4)
		raidModeOwner = nil :: string?, -- nil | "EventRaid" | "AutoRaid"
		raidRemoteBusy = false,
		lastRaidInvokeAt = 0,
		minRaidInvokeGap = 0.35,

		autoYieldStory = true,
		storyDiff = "NORMAL",
		storyStageNum = 1,
		raidDiffIdx = 1,
		raidId = "raid_gun",
		raidCreateFormat = "HARDCODED" :: string,
		eventRaidDiff = "NORMAL",
		eventTag = "Winter",
		eventBossId = "krampus",
		eventStartDelay = 0.65,
		eventPollInterval = 0.45,
		eventPostResultWait = 0.6,
		eventResultCooldownPad = 0.3,
		eventMaxCooldownWait = 8.0,
		eventRetryDelay = 2.5,
		eventRunTimeout = 28.0,
		eventRunStartedAt = 0,
		eventReplayMode = "UI_FIRST",
		eventReplayToken = nil :: number?,
		eventReplayAttempts = 0,
		eventMaxReplayAttempts = 1,
		eventPhase = "IDLE",
		eventLastAction = "none",
		eventLastError = "none",
		eventStopToken = 0,
		eventWorkerRunning = false,
		bossRushId = "bijuu",
		bossRushAllowAutoLeave = false,
		infiniteRestartWave = 50,
		stageWorld = 1,
		stageChapter = 7,
		stageIndex = 3,
		elemBossIdx = 3,
		arenaAllowQueue = false,
		playFailThreshold = 5,
		lastEventRaidSig = "",
		eventRaidEnded = false,
		eventRaidBoss = "KRAMPUS",
		eventRaidRecPower = 158000,
		eventRaidLeft = "--",
		playRunsCount = 0,
		lastPlayStatus = "Standby",
	},
	tables = {
		connections = {} :: { RBXScriptConnection },
		tweens = {} :: { Tween },
		activeObjTweens = {} :: { [any]: { [string]: Tween } },
		rosterKeys = {} :: { string },
		rosterChars = {} :: { [string]: any },
		rosterIndex = {} :: { [string]: any },
		watchedSlugs = {} :: { [string]: boolean },
		watchlistRows = {} :: { [string]: any },
		rowPriorityMap = {} :: { [string]: any },
		rotationHistory = {} :: { string },
		rarityCounts = { [5] = 0, [6] = 0, evo = 0, newUnits = 0 },
		batchSparkHistory = {} :: { number },
		sessionLogEntries = {} :: { string },
		alertedHitKeys = {} :: { [string]: boolean },
		pages = {} :: { [string]: ScrollingFrame },
		navButtons = {} :: { TextButton },
		queueChips = {} :: { any },
		bannerBarFills = {} :: { [string]: Frame },
		bannerBarLabels = {} :: { [string]: TextLabel },
		bannerSparkBars = {} :: { Frame },
		multButtons = {} :: { [number]: any },
		volSteps = { 0.25, 0.5, 0.65, 1.0 },
		playEnabled = {
			AutoStory = false,
			AutoStage = false,
			AutoRaid = false,
			BossRush = false,
			Infinite = false,
			ElemRush = false,
			WorldBoss = false,
			Arena = false,
			EventRaid = false,
		} :: { [PlayModeId]: boolean },
		playFailCounts = {} :: { [PlayModeId]: number },
		playLastFire = {} :: { [string]: number },
		playSwitchSetters = {} :: { [string]: (boolean) -> () },
		playCards = {} :: { [string]: any },
	},
}

local function trackConn(conn: RBXScriptConnection): RBXScriptConnection
	table.insert(HUB.tables.connections, conn)
	return conn
end

local function tween(obj: Instance?, info: TweenInfo, props: { [string]: any }, slot: string?): Tween?
	if not obj or not obj.Parent then return nil end
	local key = slot or "default"
	local map = HUB.tables.activeObjTweens
	map[obj] = map[obj] or {}
	local prev = map[obj][key]
	if prev then pcall(function() prev:Cancel() end) end
	local tw = TweenService:Create(obj, info, props)
	map[obj][key] = tw
	table.insert(HUB.tables.tweens, tw)
	tw:Play()
	return tw
end

local function safeIsFile(path: string): boolean
	if not HUB.api.hasFileApi then return false end
	local ok, res = pcall(EXEC_ENV.isfile, path)
	return ok and res == true
end

local function ensureGameFolders(): boolean
	if not HUB.api.hasMakeFolder then return false end
	for _, dir in ipairs({ HUB.paths.root, HUB.paths.gameDir, HUB.paths.configsDir }) do
		local exists = false
		if type(EXEC_ENV.isfolder) == "function" then
			local ok, r = pcall(EXEC_ENV.isfolder, dir)
			exists = ok and r == true
		end
		if not exists then pcall(EXEC_ENV.makefolder, dir) end
	end
	return true
end

local function writeFileSafe(path: string, content: string): boolean
	if not HUB.api.hasFileApi then return false end
	ensureGameFolders()
	local tmpPath = path .. ".tmp"
	local okTmp = pcall(EXEC_ENV.writefile, tmpPath, content)
	local okMain = pcall(EXEC_ENV.writefile, path, content)
	if okTmp and HUB.api.hasDelFile then pcall(EXEC_ENV.delfile, tmpPath) end
	return okMain == true
end

local function savePlayCache()
	if not HUB.api.hasFileApi then return end
	local st = HUB.state
	local payload = HttpService:JSONEncode({
		schemaVersion = 11,
		game = GAME_NAME,
		placeId = game.PlaceId,
		updatedAt = os.time(),
		modes = {
			Story = { startVerb = "start", stageNum = st.storyStageNum, diff = st.storyDiff },
			Raid = {
				createVerb = "create",
				startVerb = "start",
				backVerb = "back",
				raidId = normalizeHardcodedRaidId(st.raidId),
				diffIdx = st.raidDiffIdx,
				createFormat = "HARDCODED",
			},
			EventMode = {
				eventTag = st.eventTag,
				soloVerb = "solo" .. tostring(st.eventTag),
				startVerb = "start",
				replayVerb = "replay" .. tostring(st.eventTag),
				backVerb = "back",
				replayMode = st.eventReplayMode,
				bossId = st.eventBossId,
				diff = normalizeEventDiff(st.eventRaidDiff),
				status = "ACTIVE",
			},
			BossRush = {
				startVerb = "start",
				continueVerb = "continue",
				leaveVerb = "leave",
				bossId = st.bossRushId,
				allowAutoLeave = st.bossRushAllowAutoLeave,
			},
		},
	})
	writeFileSafe(HUB.paths.playCacheFile, payload)
end

local function loadPlayCache()
	if not safeIsFile(HUB.paths.playCacheFile) then return end
	local ok, raw = pcall(EXEC_ENV.readfile, HUB.paths.playCacheFile)
	if not ok or type(raw) ~= "string" or raw == "" then return end
	local dok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not dok or type(data) ~= "table" or type(data.modes) ~= "table" then return end
	local st = HUB.state
	local m = data.modes
	if type(m.Story) == "table" then
		if type(m.Story.stageNum) == "number" then st.storyStageNum = math.max(1, math.floor(m.Story.stageNum)) end
		if type(m.Story.diff) == "string" then st.storyDiff = m.Story.diff end
	end
	if type(m.Raid) == "table" then
		if type(m.Raid.raidId) == "string" and m.Raid.raidId ~= "" then st.raidId = normalizeHardcodedRaidId(m.Raid.raidId) end
		if type(m.Raid.diffIdx) == "number" then st.raidDiffIdx = math.clamp(math.floor(m.Raid.diffIdx), 1, 3) end
		st.raidCreateFormat = "HARDCODED"
	end
	local ev = (type(m.EventMode) == "table" and m.EventMode) or (type(m.EventRaid) == "table" and m.EventRaid) or nil
	if ev then
		if type(ev.eventTag) == "string" and ev.eventTag ~= "" then st.eventTag = ev.eventTag end
		if type(ev.bossId) == "string" and ev.bossId ~= "" then st.eventBossId = string.lower(trim(ev.bossId)) end
		if type(ev.diff) == "string" then st.eventRaidDiff = normalizeEventDiff(ev.diff) end
		if type(ev.replayMode) == "string" then
			local rm = string.upper(trim(ev.replayMode))
			if rm == "UI_FIRST" or rm == "REMOTE_ONLY" or rm == "BACK_RESET" then
				st.eventReplayMode = rm
			end
		end
	end
	st.eventRaidEnded = false
	if type(m.BossRush) == "table" then
		if type(m.BossRush.bossId) == "string" and m.BossRush.bossId ~= "" then st.bossRushId = m.BossRush.bossId end
		if type(m.BossRush.allowAutoLeave) == "boolean" then st.bossRushAllowAutoLeave = m.BossRush.allowAutoLeave end
	end
end

local function buildRemoteLoaderContent(): string?
	if type(LOADER_URL) ~= "string" or trim(LOADER_URL) == "" then return nil end
	return table.concat({
		"if not game:IsLoaded() then game.Loaded:Wait() end",
		"task.wait(1.5)",
		string.format("loadstring(game:HttpGet(%q))()", trim(LOADER_URL)),
	}, "\n")
end

local function isStubOrPlaceholderLoader(path: string): boolean
	if not safeIsFile(path) then return true end
	local ok, raw = pcall(EXEC_ENV.readfile, path)
	if not ok or type(raw) ~= "string" then return true end
	local s = trim(string.lower(raw))
	return s == "" or s == "default" or string.find(s, "auto-generated dmaine hub loader stub", 1, true) ~= nil or string.find(s, "replace stub in", 1, true) ~= nil
end

local function resolveWorkspaceLoaderPath(): string?
	if safeIsFile(HUB.paths.loaderFile) and not isStubOrPlaceholderLoader(HUB.paths.loaderFile) then return HUB.paths.loaderFile end
	if safeIsFile(HUB.paths.legacyLoaderFile) and not isStubOrPlaceholderLoader(HUB.paths.legacyLoaderFile) then return HUB.paths.legacyLoaderFile end
	return nil
end

local function syncGameLoader(forceOverwrite: boolean?): (boolean, string)
	if not HUB.api.hasFileApi then return false, "No file API" end
	ensureGameFolders()
	local remoteContent = buildRemoteLoaderContent()
	if not remoteContent then
		local existingPath = resolveWorkspaceLoaderPath()
		return existingPath ~= nil, existingPath and ("Ready: " .. existingPath) or "No LOADER_URL configured"
	end
	if forceOverwrite == true or isStubOrPlaceholderLoader(HUB.paths.loaderFile) then
		local ok = writeFileSafe(HUB.paths.loaderFile, remoteContent)
		if not ok or not safeIsFile(HUB.paths.loaderFile) then return false, "Failed to write loader.lua" end
		return true, "Synced: " .. HUB.paths.loaderFile
	end
	return true, "Ready: " .. HUB.paths.loaderFile
end

local function flushSummonLog()
	if not HUB.api.hasFileApi then return end
	ensureGameFolders()
	local st = HUB.state
	writeFileSafe(HUB.paths.logFile, HttpService:JSONEncode({
		game = GAME_NAME,
		placeId = game.PlaceId,
		flushedAt = os.time(),
		batches = st.pullsSentCount,
		units = st.unitsPulledCount,
		previewsDismissed = st.previewsDismissedCount,
		refundedGems = st.totalRefundGems,
		rarityCounts = HUB.tables.rarityCounts,
		entries = HUB.tables.sessionLogEntries,
	}))
end

local function writeRuntimeMeta()
	if not HUB.api.hasFileApi then return end
	ensureGameFolders()
	local st = HUB.state
	writeFileSafe(HUB.paths.metaFile, HttpService:JSONEncode({
		game = GAME_NAME,
		placeId = game.PlaceId,
		updatedAt = os.time(),
		autoload = st.autoloadConfigName,
		pullsSent = st.pullsSentCount,
		unitsPulled = st.unitsPulledCount,
		previewsDismissed = st.previewsDismissedCount,
		refundedGems = st.totalRefundGems,
		playRuns = st.playRunsCount,
		raidId = normalizeHardcodedRaidId(st.raidId),
		raidCreateFormat = "HARDCODED",
		eventRaidEnded = false,
		bossRushAllowAutoLeave = st.bossRushAllowAutoLeave,
		lastRoll = st.lastRollSummary,
	}))
	savePlayCache()
end

local function queueAutoExec(): (boolean, string)
	local st = HUB.state
	if not st.autoExecEnabled then return false, "OFF" end
	if not HUB.api.queueTeleportFn then return false, "No queue_on_teleport API" end
	local loaderOk, loaderMsg = syncGameLoader(false)
	local payload = buildRemoteLoaderContent()
	if not payload then
		local loaderPath = resolveWorkspaceLoaderPath()
		payload = loaderPath
			and string.format("if isfile and isfile(%q) then loadstring(readfile(%q))() end", loaderPath, loaderPath)
			or string.format("if isfile and isfile(%q) then loadstring(readfile(%q))() elseif isfile and isfile(%q) then loadstring(readfile(%q))() end", HUB.paths.loaderFile, HUB.paths.loaderFile, HUB.paths.legacyLoaderFile, HUB.paths.legacyLoaderFile)
	end
	local ok = pcall(function() (HUB.api.queueTeleportFn :: any)(payload) end)
	if not ok then return false, "Queue failed" end
	return true, loaderOk and loaderMsg or ("Queued (file check: " .. loaderMsg .. ")")
end

local function getGuiParent(): Instance
	local ok, res = pcall(function() return CoreGui end)
	if ok and res then
		local testOk = pcall(function()
			local f = Instance.new("Folder")
			f.Parent = res
			f:Destroy()
		end)
		if testOk then return res end
	end
	return HUB.lp:WaitForChild("PlayerGui")
end

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number?, gradAngle: number?, colorOverride: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 1.25
	s.Color = colorOverride or THEME.Border
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	if gradAngle then
		local g = Instance.new("UIGradient")
		g.Rotation = gradAngle
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, THEME.Border),
			ColorSequenceKeypoint.new(0.5, THEME.Hover),
			ColorSequenceKeypoint.new(1, THEME.BorderDark),
		})
		g.Parent = s
	end
	return s
end

local function attachCardPhysics(target: GuiObject, strokeObj: UIStroke?, hoverScale: number?, baseColor: Color3?, hoverColor: Color3?, onClick: (() -> ())?)
	local sc = target:FindFirstChildOfClass("UIScale")
	if not sc then
		sc = Instance.new("UIScale")
		sc.Scale = 1
		sc.Parent = target
	end
	local hit: GuiButton? = target:IsA("GuiButton") and (target :: GuiButton) or nil
	if not hit then
		local btn = Instance.new("TextButton")
		btn.Name = "CardHit"
		btn.Size = UDim2.fromScale(1, 1)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.ZIndex = (target.ZIndex or 1) + 4
		btn.Parent = target
		hit = btn
	end
	local button = hit :: GuiButton
	trackConn(button.MouseEnter:Connect(function()
		if HUB.state.unmounted then return end
		tween(sc, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = hoverScale or 1.018 }, "scale")
		if baseColor and hoverColor then tween(target, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { BackgroundColor3 = hoverColor, BackgroundTransparency = 0.06 }, "bg") end
		if strokeObj then tween(strokeObj, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { Color = THEME.Hover }, "stroke") end
	end))
	trackConn(button.MouseLeave:Connect(function()
		if HUB.state.unmounted then return end
		tween(sc, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }, "scale")
		if baseColor then tween(target, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { BackgroundColor3 = baseColor, BackgroundTransparency = 0.14 }, "bg") end
		if strokeObj then tween(strokeObj, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Color = THEME.BorderDark }, "stroke") end
	end))
	trackConn(button.MouseButton1Down:Connect(function()
		if HUB.state.unmounted then return end
		tween(sc, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Scale = 0.985 }, "scale")
	end))
	trackConn(button.MouseButton1Up:Connect(function()
		if HUB.state.unmounted then return end
		tween(sc, TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = hoverScale or 1.018 }, "scale")
	end))
	if onClick then trackConn(button.MouseButton1Click:Connect(onClick)) end
end

local function makeSectionCard(parent: Instance, sectionLabel: string, height: number, layoutOrder: number): Frame
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -6, 0, height)
	card.LayoutOrder = layoutOrder
	card.BackgroundColor3 = THEME.Card
	card.BackgroundTransparency = 0.14
	card.Parent = parent
	corner(card, 10)
	stroke(card, 1.1, nil, THEME.BorderDark)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -24, 0, 20)
	lbl.Position = UDim2.fromOffset(12, 8)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 10
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = THEME.Border
	lbl.Text = string.upper(sectionLabel)
	lbl.Parent = card
	return card
end

local function makeRow(card: Frame, labelText: string, yPos: number): TextLabel
	local k = Instance.new("TextLabel")
	k.Size = UDim2.new(0.42, -12, 0, 20)
	k.Position = UDim2.fromOffset(12, yPos)
	k.BackgroundTransparency = 1
	k.Font = Enum.Font.GothamMedium
	k.TextSize = 11
	k.TextXAlignment = Enum.TextXAlignment.Left
	k.TextColor3 = THEME.Muted
	k.Text = labelText
	k.Parent = card

	local v = Instance.new("TextLabel")
	v.Size = UDim2.new(0.58, -12, 0, 20)
	v.Position = UDim2.new(0.42, 0, 0, yPos)
	v.BackgroundTransparency = 1
	v.Font = Enum.Font.GothamBold
	v.TextSize = 12
	v.TextXAlignment = Enum.TextXAlignment.Right
	v.TextTruncate = Enum.TextTruncate.AtEnd
	v.TextColor3 = THEME.Text
	v.Text = "--"
	v.Parent = card
	return v
end

local function makeToggleRow(parent: Frame, titleStr: string, descStr: string, yPos: number, initial: boolean, onChange: (boolean) -> ()): (boolean) -> ()
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.78, -12, 0, 18)
	lbl.Position = UDim2.fromOffset(12, yPos)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = THEME.Text
	lbl.Text = titleStr
	lbl.Parent = parent

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(0.78, -12, 0, 14)
	sub.Position = UDim2.fromOffset(12, yPos + 16)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamMedium
	sub.TextSize = 9
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextColor3 = THEME.Muted
	sub.Text = descStr
	sub.Parent = parent

	local sw = Instance.new("TextButton")
	sw.Size = UDim2.fromOffset(48, 24)
	sw.Position = UDim2.new(1, -60, 0, yPos + 4)
	sw.BackgroundColor3 = initial and THEME.Border or THEME.Surface
	sw.Text = ""
	sw.Parent = parent
	corner(sw, 12)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(18, 18)
	knob.Position = initial and UDim2.new(1, -21, 0.5, -9) or UDim2.fromOffset(3, 3)
	knob.BackgroundColor3 = THEME.Text
	knob.Parent = sw
	corner(knob, 9)

	local state = initial
	local function setVisual(v: boolean)
		state = v
		tween(sw, TweenInfo.new(0.18), { BackgroundColor3 = state and THEME.Border or THEME.Surface }, "swBg")
		tween(knob, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
			Position = state and UDim2.new(1, -21, 0.5, -9) or UDim2.fromOffset(3, 3),
		}, "knob")
	end

	trackConn(sw.MouseButton1Click:Connect(function()
		local nextVal = not state
		setVisual(nextVal)
		onChange(nextVal)
	end))
	return setVisual
end

local function makeDraggable(dragHandle: GuiObject, target: GuiObject)
	local dragging, dragStart, startPos = false, nil :: Vector3?, nil :: UDim2?
	trackConn(dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
			dragging = true; dragStart = input.Position; startPos = target.Position
		end
	end))
	trackConn(UserInputService.InputChanged:Connect(function(input)
		if dragging and dragStart and startPos and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))
	trackConn(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then dragging = false end
	end))
end

-- ==================== GUI CONSTRUCTION ====================
do
	local guiParent = getGuiParent()
	local existing = guiParent:FindFirstChild("DmaineHub_APL")
	if existing then existing:Destroy() end

	local ui = HUB.ui
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DmaineHub_APL"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = guiParent
	ui.screenGui = screenGui

	local alertSound = Instance.new("Sound")
	alertSound.Name = "DmaineAlertLoop"
	alertSound.SoundId = HUB.state.alertSoundId
	alertSound.Looped = true
	alertSound.Volume = HUB.state.soundVolume
	alertSound.Parent = screenGui
	ui.alertSound = alertSound

	local hitChime = Instance.new("Sound")
	hitChime.Name = "DmaineHitChime"
	hitChime.SoundId = HUB.state.alertSoundId
	hitChime.Looped = false
	hitChime.Volume = HUB.state.soundVolume
	hitChime.Parent = screenGui
	ui.hitChime = hitChime

	local main = Instance.new("Frame")
	main.Name = "MainWindow"
	main.Size = UDim2.fromOffset(740, 504)
	main.Position = UDim2.new(0.5, -370, 0.5, -252)
	main.BackgroundColor3 = THEME.Bg
	main.BackgroundTransparency = 0.06
	main.ClipsDescendants = true
	main.Parent = screenGui
	corner(main, 14)
	ui.main = main
	ui.mainStroke = stroke(main, 1.8, 35)

	local mainScale = Instance.new("UIScale")
	mainScale.Scale = 0.94
	mainScale.Parent = main
	ui.mainScale = mainScale

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundColor3 = THEME.Sidebar
	header.BackgroundTransparency = 0.1
	header.BorderSizePixel = 0
	header.Parent = main

	local winTitleLbl = Instance.new("TextLabel")
	winTitleLbl.Size = UDim2.new(1, -110, 1, 0)
	winTitleLbl.Position = UDim2.fromOffset(18, 0)
	winTitleLbl.BackgroundTransparency = 1
	winTitleLbl.Font = Enum.Font.GothamBold
	winTitleLbl.TextSize = 15
	winTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	winTitleLbl.TextColor3 = THEME.Text
	winTitleLbl.Text = "ᛟ DM  |  DMAINEHUB  |  ANIME PIXEL LEGEND  (v1.3.6.4)"
	winTitleLbl.Parent = header

	local miniBtn = Instance.new("TextButton")
	miniBtn.Size = UDim2.fromOffset(32, 30)
	miniBtn.Position = UDim2.new(1, -78, 0.5, -15)
	miniBtn.BackgroundColor3 = THEME.Card
	miniBtn.Font = Enum.Font.GothamBold
	miniBtn.TextSize = 15
	miniBtn.TextColor3 = THEME.Text
	miniBtn.Text = "-"
	miniBtn.Parent = header
	corner(miniBtn, 8)
	stroke(miniBtn, 1.1)
	ui.miniBtn = miniBtn

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(32, 30)
	closeBtn.Position = UDim2.new(1, -40, 0.5, -15)
	closeBtn.BackgroundColor3 = THEME.Card
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 13
	closeBtn.TextColor3 = THEME.Text
	closeBtn.Text = "X"
	closeBtn.Parent = header
	corner(closeBtn, 8)
	stroke(closeBtn, 1.1)
	ui.closeBtn = closeBtn

	local headerLine = Instance.new("Frame")
	headerLine.Size = UDim2.new(1, 0, 0, 1)
	headerLine.Position = UDim2.fromOffset(0, 48)
	headerLine.BackgroundColor3 = THEME.BorderDark
	headerLine.BorderSizePixel = 0
	headerLine.Parent = main

	local pill = Instance.new("TextButton")
	pill.Size = UDim2.fromOffset(280, 36)
	pill.Position = UDim2.new(0, 18, 0.78, 0)
	pill.BackgroundColor3 = THEME.Bg
	pill.BackgroundTransparency = 0.06
	pill.Visible = false
	pill.Font = Enum.Font.GothamBold
	pill.TextSize = 12
	pill.TextColor3 = THEME.Text
	pill.Text = "MYTHIC  --:--"
	pill.Parent = screenGui
	corner(pill, 10)
	stroke(pill, 1.6, 25)
	ui.pill = pill

	local hitBanner = Instance.new("Frame")
	hitBanner.Name = "TargetPullAlert"
	hitBanner.Size = UDim2.fromOffset(456, 94)
	hitBanner.Position = UDim2.new(0.5, -228, 0, -124)
	hitBanner.BackgroundColor3 = THEME.Bg
	hitBanner.BackgroundTransparency = 0.04
	hitBanner.Visible = false
	hitBanner.ZIndex = 60
	hitBanner.Parent = screenGui
	corner(hitBanner, 14)
	ui.hitBanner = hitBanner
	ui.hitStroke = stroke(hitBanner, 2.2, 20, THEME.Ok)

	local hitScale = Instance.new("UIScale")
	hitScale.Scale = 0.88
	hitScale.Parent = hitBanner
	ui.hitScale = hitScale

	local hitShimmerBar = Instance.new("Frame")
	hitShimmerBar.Size = UDim2.new(1, 0, 0, 3)
	hitShimmerBar.BackgroundColor3 = THEME.Border
	hitShimmerBar.BorderSizePixel = 0
	hitShimmerBar.ZIndex = 61
	hitShimmerBar.Parent = hitBanner

	local hitShimmerGrad = Instance.new("UIGradient")
	hitShimmerGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.BorderDark),
		ColorSequenceKeypoint.new(0.5, THEME.Ok),
		ColorSequenceKeypoint.new(1, THEME.BorderDark),
	})
	hitShimmerGrad.Parent = hitShimmerBar
	ui.hitShimmerGrad = hitShimmerGrad

	local hitBadge = Instance.new("TextLabel")
	hitBadge.Size = UDim2.new(1, -116, 0, 20)
	hitBadge.Position = UDim2.fromOffset(16, 12)
	hitBadge.BackgroundTransparency = 1
	hitBadge.Font = Enum.Font.GothamBold
	hitBadge.TextSize = 11
	hitBadge.TextXAlignment = Enum.TextXAlignment.Left
	hitBadge.TextColor3 = THEME.Ok
	hitBadge.ZIndex = 61
	hitBadge.Parent = hitBanner
	ui.hitBadge = hitBadge

	local hitTitle = Instance.new("TextLabel")
	hitTitle.Size = UDim2.new(1, -116, 0, 26)
	hitTitle.Position = UDim2.fromOffset(16, 32)
	hitTitle.BackgroundTransparency = 1
	hitTitle.Font = Enum.Font.GothamBold
	hitTitle.TextSize = 17
	hitTitle.TextXAlignment = Enum.TextXAlignment.Left
	hitTitle.TextTruncate = Enum.TextTruncate.AtEnd
	hitTitle.TextColor3 = THEME.Text
	hitTitle.ZIndex = 61
	hitTitle.Parent = hitBanner
	ui.hitTitle = hitTitle

	local hitSub = Instance.new("TextLabel")
	hitSub.Size = UDim2.new(1, -116, 0, 20)
	hitSub.Position = UDim2.fromOffset(16, 60)
	hitSub.BackgroundTransparency = 1
	hitSub.Font = Enum.Font.GothamMedium
	hitSub.TextSize = 11
	hitSub.TextXAlignment = Enum.TextXAlignment.Left
	hitSub.TextTruncate = Enum.TextTruncate.AtEnd
	hitSub.TextColor3 = THEME.Muted
	hitSub.ZIndex = 61
	hitSub.Parent = hitBanner
	ui.hitSub = hitSub

	local hitDismissBtn = Instance.new("TextButton")
	hitDismissBtn.Size = UDim2.fromOffset(86, 34)
	hitDismissBtn.Position = UDim2.new(1, -100, 0.5, -17)
	hitDismissBtn.BackgroundColor3 = Color3.fromRGB(58, 14, 24)
	hitDismissBtn.Font = Enum.Font.GothamBold
	hitDismissBtn.TextSize = 11
	hitDismissBtn.TextColor3 = THEME.Text
	hitDismissBtn.ZIndex = 62
	hitDismissBtn.Text = "DISMISS"
	hitDismissBtn.Parent = hitBanner
	corner(hitDismissBtn, 8)
	stroke(hitDismissBtn, 1.2, nil, THEME.Border)
	ui.hitDismissBtn = hitDismissBtn

	local confirmOverlay = Instance.new("Frame")
	confirmOverlay.Name = "ConfirmModal"
	confirmOverlay.Size = UDim2.fromOffset(366, 166)
	confirmOverlay.Position = UDim2.new(0.5, -183, 0.5, -83)
	confirmOverlay.BackgroundColor3 = THEME.Bg
	confirmOverlay.BackgroundTransparency = 0.02
	confirmOverlay.Visible = false
	confirmOverlay.ZIndex = 50
	confirmOverlay.Parent = screenGui
	corner(confirmOverlay, 12)
	stroke(confirmOverlay, 2, 20, THEME.Border)
	ui.confirmOverlay = confirmOverlay

	local confirmTitle = Instance.new("TextLabel")
	confirmTitle.Size = UDim2.new(1, -28, 0, 24)
	confirmTitle.Position = UDim2.fromOffset(14, 14)
	confirmTitle.BackgroundTransparency = 1
	confirmTitle.Font = Enum.Font.GothamBold
	confirmTitle.TextSize = 13
	confirmTitle.TextXAlignment = Enum.TextXAlignment.Left
	confirmTitle.TextColor3 = THEME.Ok
	confirmTitle.ZIndex = 51
	confirmTitle.Text = "CONFIRM ACTION"
	confirmTitle.Parent = confirmOverlay
	ui.confirmTitle = confirmTitle

	local confirmBody = Instance.new("TextLabel")
	confirmBody.Size = UDim2.new(1, -28, 0, 58)
	confirmBody.Position = UDim2.fromOffset(14, 42)
	confirmBody.BackgroundTransparency = 1
	confirmBody.Font = Enum.Font.GothamMedium
	confirmBody.TextSize = 12
	confirmBody.TextWrapped = true
	confirmBody.TextXAlignment = Enum.TextXAlignment.Left
	confirmBody.TextYAlignment = Enum.TextYAlignment.Top
	confirmBody.TextColor3 = THEME.Text
	confirmBody.ZIndex = 51
	confirmBody.Parent = confirmOverlay
	ui.confirmBody = confirmBody

	local confirmYesBtn = Instance.new("TextButton")
	confirmYesBtn.Size = UDim2.new(0.5, -18, 0, 34)
	confirmYesBtn.Position = UDim2.fromOffset(14, 1, -46)
	confirmYesBtn.BackgroundColor3 = THEME.Border
	confirmYesBtn.Font = Enum.Font.GothamBold
	confirmYesBtn.TextSize = 11
	confirmYesBtn.TextColor3 = THEME.Text
	confirmYesBtn.ZIndex = 51
	confirmYesBtn.Text = "CONFIRM"
	confirmYesBtn.Parent = confirmOverlay
	corner(confirmYesBtn, 8)
	ui.confirmYesBtn = confirmYesBtn

	local confirmNoBtn = Instance.new("TextButton")
	confirmNoBtn.Size = UDim2.new(0.5, -18, 0, 34)
	confirmNoBtn.Position = UDim2.new(0.5, 4, 1, -46)
	confirmNoBtn.BackgroundColor3 = THEME.Card
	confirmNoBtn.Font = Enum.Font.GothamBold
	confirmNoBtn.TextSize = 11
	confirmNoBtn.TextColor3 = THEME.Muted
	confirmNoBtn.ZIndex = 51
	confirmNoBtn.Text = "CANCEL"
	confirmNoBtn.Parent = confirmOverlay
	corner(confirmNoBtn, 8)
	stroke(confirmNoBtn, 1, nil, THEME.BorderDark)
	ui.confirmNoBtn = confirmNoBtn

	local alertOverlay = Instance.new("Frame")
	alertOverlay.Name = "PersistentAlert"
	alertOverlay.Size = UDim2.fromOffset(396, 188)
	alertOverlay.Position = UDim2.new(0.5, -198, 0.5, -94)
	alertOverlay.BackgroundColor3 = THEME.Bg
	alertOverlay.BackgroundTransparency = 0.02
	alertOverlay.Visible = false
	alertOverlay.ZIndex = 45
	alertOverlay.Parent = screenGui
	corner(alertOverlay, 12)
	ui.alertOverlay = alertOverlay
	ui.alertStroke = stroke(alertOverlay, 2.2, 20, THEME.Border)

	local alertBadge = Instance.new("TextLabel")
	alertBadge.Size = UDim2.new(1, -28, 0, 26)
	alertBadge.Position = UDim2.fromOffset(14, 14)
	alertBadge.BackgroundTransparency = 1
	alertBadge.Font = Enum.Font.GothamBold
	alertBadge.TextSize = 13
	alertBadge.TextXAlignment = Enum.TextXAlignment.Left
	alertBadge.TextColor3 = THEME.Ok
	alertBadge.ZIndex = 46
	alertBadge.Text = "URGENT ALERT"
	alertBadge.Parent = alertOverlay
	ui.alertBadge = alertBadge

	local alertMsg = Instance.new("TextLabel")
	alertMsg.Size = UDim2.new(1, -28, 0, 74)
	alertMsg.Position = UDim2.fromOffset(14, 46)
	alertMsg.BackgroundTransparency = 1
	alertMsg.Font = Enum.Font.GothamMedium
	alertMsg.TextSize = 12
	alertMsg.TextWrapped = true
	alertMsg.TextXAlignment = Enum.TextXAlignment.Left
	alertMsg.TextYAlignment = Enum.TextYAlignment.Top
	alertMsg.TextColor3 = THEME.Text
	alertMsg.ZIndex = 46
	alertMsg.Text = ""
	alertMsg.Parent = alertOverlay
	ui.alertMsg = alertMsg

	local dismissAlertBtn = Instance.new("TextButton")
	dismissAlertBtn.Size = UDim2.new(1, -28, 0, 40)
	dismissAlertBtn.Position = UDim2.fromOffset(14, 1, -54)
	dismissAlertBtn.BackgroundColor3 = THEME.Border
	dismissAlertBtn.Font = Enum.Font.GothamBold
	dismissAlertBtn.TextSize = 12
	dismissAlertBtn.TextColor3 = THEME.Text
	dismissAlertBtn.ZIndex = 46
	dismissAlertBtn.Text = "DISMISS & STOP SOUND"
	dismissAlertBtn.Parent = alertOverlay
	corner(dismissAlertBtn, 8)
	ui.dismissAlertBtn = dismissAlertBtn

	local raidDropdown = Instance.new("ScrollingFrame")
	raidDropdown.Name = "RaidBossDropdown"
	raidDropdown.Size = UDim2.fromOffset(236, 108)
	raidDropdown.BackgroundColor3 = THEME.Bg
	raidDropdown.BackgroundTransparency = 0.02
	raidDropdown.ScrollBarThickness = 4
	raidDropdown.ScrollBarImageColor3 = THEME.Border
	raidDropdown.CanvasSize = UDim2.fromOffset(0, 0)
	raidDropdown.AutomaticCanvasSize = Enum.AutomaticSize.Y
	raidDropdown.Visible = false
	raidDropdown.ZIndex = 55
	raidDropdown.Parent = screenGui
	corner(raidDropdown, 8)
	stroke(raidDropdown, 1.4, nil, THEME.Border)
	ui.raidDropdown = raidDropdown

	local ddLayout = Instance.new("UIListLayout")
	ddLayout.Padding = UDim.new(0, 4)
	ddLayout.Parent = raidDropdown

	local ddPad = Instance.new("UIPadding")
	ddPad.PaddingTop = UDim.new(0, 5)
	ddPad.PaddingBottom = UDim.new(0, 5)
	ddPad.PaddingLeft = UDim.new(0, 5)
	ddPad.PaddingRight = UDim.new(0, 5)
	ddPad.Parent = raidDropdown

	makeDraggable(header, main)
	makeDraggable(pill, pill)
	makeDraggable(alertBadge, alertOverlay)
	makeDraggable(confirmTitle, confirmOverlay)

	local sidebar = Instance.new("Frame")
	sidebar.Size = UDim2.new(0, 176, 1, -49)
	sidebar.Position = UDim2.fromOffset(0, 49)
	sidebar.BackgroundColor3 = THEME.Sidebar
	sidebar.BackgroundTransparency = 0.25
	sidebar.BorderSizePixel = 0
	sidebar.Parent = main

	local sideDivider = Instance.new("Frame")
	sideDivider.Size = UDim2.new(0, 1, 1, -49)
	sideDivider.Position = UDim2.fromOffset(176, 49)
	sideDivider.BackgroundColor3 = THEME.BorderDark
	sideDivider.BorderSizePixel = 0
	sideDivider.Parent = main

	local sideRail = Instance.new("Frame")
	sideRail.Name = "ActiveRail"
	sideRail.Size = UDim2.fromOffset(4, 30)
	sideRail.Position = UDim2.fromOffset(4, 20)
	sideRail.BackgroundColor3 = THEME.Border
	sideRail.BorderSizePixel = 0
	sideRail.ZIndex = 4
	sideRail.Parent = sidebar
	corner(sideRail, 2)
	ui.sideRail = sideRail

	local sideList = Instance.new("UIListLayout")
	sideList.Padding = UDim.new(0, 8)
	sideList.Parent = sidebar

	local sidePad = Instance.new("UIPadding")
	sidePad.PaddingTop = UDim.new(0, 14)
	sidePad.PaddingLeft = UDim.new(0, 12)
	sidePad.PaddingRight = UDim.new(0, 12)
	sidePad.Parent = sidebar

	local contentPane = Instance.new("Frame")
	contentPane.Size = UDim2.new(1, -177, 1, -49)
	contentPane.Position = UDim2.fromOffset(177, 49)
	contentPane.BackgroundTransparency = 1
	contentPane.Parent = main

	local sectionHeading = Instance.new("TextLabel")
	sectionHeading.Size = UDim2.new(1, -36, 0, 26)
	sectionHeading.Position = UDim2.fromOffset(18, 12)
	sectionHeading.BackgroundTransparency = 1
	sectionHeading.Font = Enum.Font.GothamBold
	sectionHeading.TextSize = 14
	sectionHeading.TextXAlignment = Enum.TextXAlignment.Left
	sectionHeading.TextColor3 = THEME.Text
	sectionHeading.Text = "BANNER — LIVE DASHBOARD"
	sectionHeading.Parent = contentPane
	ui.sectionHeading = sectionHeading

	local statusBar = Instance.new("TextLabel")
	statusBar.Size = UDim2.new(1, -36, 0, 24)
	statusBar.Position = UDim2.new(0, 18, 1, -30)
	statusBar.BackgroundTransparency = 1
	statusBar.Font = Enum.Font.GothamMedium
	statusBar.TextSize = 11
	statusBar.TextXAlignment = Enum.TextXAlignment.Left
	statusBar.TextColor3 = THEME.Muted
	statusBar.Text = "Auto-Roster | Play Grid v1.3.6.4 | Per-Game Workspace Ready"
	statusBar.Parent = contentPane
	ui.statusBar = statusBar

	local tabConfig = {
		{ name = "Banner", title = "BANNER — LIVE DASHBOARD" },
		{ name = "Watchlist", title = "WATCHLIST — PRIORITY CYCLE TARGETS" },
		{ name = "Summon", title = "SUMMON — AUTO-ROLL & TELEMETRY" },
		{ name = "Play", title = "PLAY — GAMEMODE GRID & CONTROLS" },
		{ name = "Events", title = "EVENTS — LIMITED & PATCH TIMERS" },
		{ name = "Settings", title = "SETTINGS — CONFIGS, ALERTS & HOTKEY" },
	}

	for i, cfg in ipairs(tabConfig) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 42)
		btn.BackgroundColor3 = (i == 1) and Color3.fromRGB(58, 14, 24) or THEME.Card
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.TextColor3 = (i == 1) and THEME.Text or THEME.Muted
		btn.Text = cfg.name
		btn.Parent = sidebar
		corner(btn, 10)
		stroke(btn, 1.2, nil, (i == 1) and THEME.Border or THEME.BorderDark)
		HUB.tables.navButtons[i] = btn

		local page = Instance.new("ScrollingFrame")
		page.Name = cfg.name
		page.Size = UDim2.new(1, -36, 1, -78)
		page.Position = UDim2.fromOffset(18, 44)
		page.BackgroundTransparency = 1
		page.ScrollBarThickness = 4
		page.ScrollBarImageColor3 = THEME.Border
		page.CanvasSize = UDim2.fromOffset(0, 0)
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.Visible = (i == 1)
		page.Parent = contentPane
		HUB.tables.pages[cfg.name] = page

		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 10)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = page

		local pad = Instance.new("UIPadding")
		pad.PaddingBottom = UDim.new(0, 8)
		pad.Parent = page

		trackConn(btn.MouseButton1Click:Connect(function()
			ui.raidDropdown.Visible = false
			sectionHeading.Text = cfg.title
			for k, p in pairs(HUB.tables.pages) do p.Visible = (k == cfg.name) end
			if HUB.fns.refreshNavStyles then HUB.fns.refreshNavStyles(i) end
			if cfg.name == "Play" and HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
		end))
	end

	-- Banner Tab
	do
		local p = HUB.tables.pages.Banner
		local heroRow = Instance.new("Frame")
		heroRow.Size = UDim2.new(1, -6, 0, 118)
		heroRow.LayoutOrder = 1
		heroRow.BackgroundTransparency = 1
		heroRow.Parent = p

		local liveCard = Instance.new("Frame")
		liveCard.Size = UDim2.new(0.52, -5, 1, 0)
		liveCard.BackgroundColor3 = THEME.Card
		liveCard.BackgroundTransparency = 0.14
		liveCard.Parent = heroRow
		corner(liveCard, 12)
		ui.liveStroke = stroke(liveCard, 1.35, nil, THEME.Border)

		local liveTag = Instance.new("TextLabel")
		liveTag.Size = UDim2.new(1, -24, 0, 18)
		liveTag.Position = UDim2.fromOffset(12, 10)
		liveTag.BackgroundTransparency = 1
		liveTag.Font = Enum.Font.GothamBold
		liveTag.TextSize = 10
		liveTag.TextXAlignment = Enum.TextXAlignment.Left
		liveTag.TextColor3 = THEME.Ok
		liveTag.Text = "LIVE NOW  •  STANDARD"
		liveTag.Parent = liveCard

		ui.featuredVal = Instance.new("TextLabel")
		ui.featuredVal.Size = UDim2.new(1, -24, 0, 34)
		ui.featuredVal.Position = UDim2.fromOffset(12, 30)
		ui.featuredVal.BackgroundTransparency = 1
		ui.featuredVal.Font = Enum.Font.GothamBold
		ui.featuredVal.TextSize = 17
		ui.featuredVal.TextXAlignment = Enum.TextXAlignment.Left
		ui.featuredVal.TextTruncate = Enum.TextTruncate.AtEnd
		ui.featuredVal.TextColor3 = THEME.Text
		ui.featuredVal.Text = "--"
		ui.featuredVal.Parent = liveCard

		ui.metaVal = Instance.new("TextLabel")
		ui.metaVal.Size = UDim2.new(1, -24, 0, 18)
		ui.metaVal.Position = UDim2.fromOffset(12, 66)
		ui.metaVal.BackgroundTransparency = 1
		ui.metaVal.Font = Enum.Font.GothamMedium
		ui.metaVal.TextSize = 11
		ui.metaVal.TextXAlignment = Enum.TextXAlignment.Left
		ui.metaVal.TextTruncate = Enum.TextTruncate.AtEnd
		ui.metaVal.TextColor3 = THEME.Muted
		ui.metaVal.Text = "Auto-Roster Synced"
		ui.metaVal.Parent = liveCard

		ui.watchPill = Instance.new("TextLabel")
		ui.watchPill.Size = UDim2.new(1, -24, 0, 20)
		ui.watchPill.Position = UDim2.fromOffset(12, 89)
		ui.watchPill.BackgroundTransparency = 1
		ui.watchPill.Font = Enum.Font.GothamBold
		ui.watchPill.TextSize = 10
		ui.watchPill.TextXAlignment = Enum.TextXAlignment.Left
		ui.watchPill.TextColor3 = THEME.Muted
		ui.watchPill.Text = "WATCH: UNTRACKED (CLICK TO JUMP)"
		ui.watchPill.Parent = liveCard

		local nextCard = Instance.new("Frame")
		nextCard.Size = UDim2.new(0.48, -5, 1, 0)
		nextCard.Position = UDim2.new(0.52, 5, 0, 0)
		nextCard.BackgroundColor3 = THEME.Card
		nextCard.BackgroundTransparency = 0.14
		nextCard.Parent = heroRow
		corner(nextCard, 12)
		ui.nextStroke = stroke(nextCard, 1.2, nil, THEME.BorderDark)

		local nextTag = Instance.new("TextLabel")
		nextTag.Size = UDim2.new(1, -24, 0, 18)
		nextTag.Position = UDim2.fromOffset(12, 10)
		nextTag.BackgroundTransparency = 1
		nextTag.Font = Enum.Font.GothamBold
		nextTag.TextSize = 10
		nextTag.TextXAlignment = Enum.TextXAlignment.Left
		nextTag.TextColor3 = THEME.Queue
		nextTag.Text = "NEXT UP  •  ROLLOVER"
		nextTag.Parent = nextCard

		ui.nextUpVal = Instance.new("TextLabel")
		ui.nextUpVal.Size = UDim2.new(1, -24, 0, 32)
		ui.nextUpVal.Position = UDim2.fromOffset(12, 30)
		ui.nextUpVal.BackgroundTransparency = 1
		ui.nextUpVal.Font = Enum.Font.GothamBold
		ui.nextUpVal.TextSize = 15
		ui.nextUpVal.TextXAlignment = Enum.TextXAlignment.Left
		ui.nextUpVal.TextTruncate = Enum.TextTruncate.AtEnd
		ui.nextUpVal.TextColor3 = THEME.Text
		ui.nextUpVal.Text = "--"
		ui.nextUpVal.Parent = nextCard

		ui.timerVal = Instance.new("TextLabel")
		ui.timerVal.Size = UDim2.new(1, -24, 0, 26)
		ui.timerVal.Position = UDim2.fromOffset(12, 64)
		ui.timerVal.BackgroundTransparency = 1
		ui.timerVal.Font = Enum.Font.GothamBold
		ui.timerVal.TextSize = 18
		ui.timerVal.TextXAlignment = Enum.TextXAlignment.Left
		ui.timerVal.TextColor3 = THEME.Ok
		ui.timerVal.Text = "--:--"
		ui.timerVal.Parent = nextCard

		local timerSub = Instance.new("TextLabel")
		timerSub.Size = UDim2.new(1, -24, 0, 16)
		timerSub.Position = UDim2.fromOffset(12, 92)
		timerSub.BackgroundTransparency = 1
		timerSub.Font = Enum.Font.GothamMedium
		timerSub.TextSize = 10
		timerSub.TextXAlignment = Enum.TextXAlignment.Left
		timerSub.TextColor3 = THEME.Muted
		timerSub.Text = "Standard timer only"
		timerSub.Parent = nextCard

		attachCardPhysics(liveCard, ui.liveStroke, 1.015, THEME.Card, THEME.CardHover, function()
			sectionHeading.Text = "WATCHLIST — PRIORITY CYCLE TARGETS"
			for k, pg in pairs(HUB.tables.pages) do pg.Visible = (k == "Watchlist") end
			if HUB.fns.refreshNavStyles then HUB.fns.refreshNavStyles(2) end
		end)

		attachCardPhysics(nextCard, ui.nextStroke, 1.015, THEME.Card, THEME.CardHover, function()
			sectionHeading.Text = "EVENTS — LIMITED & PATCH TIMERS"
			for k, pg in pairs(HUB.tables.pages) do pg.Visible = (k == "Events") end
			if HUB.fns.refreshNavStyles then HUB.fns.refreshNavStyles(5) end
		end)

		local gaugeCard = makeSectionCard(p, "Pity & Gem Telemetry", 104, 2)
		ui.pityVal = Instance.new("TextLabel")
		ui.pityVal.Size = UDim2.new(0.45, -12, 0, 20)
		ui.pityVal.Position = UDim2.new(0.55, 0, 0, 8)
		ui.pityVal.BackgroundTransparency = 1
		ui.pityVal.Font = Enum.Font.GothamBold
		ui.pityVal.TextSize = 11
		ui.pityVal.TextXAlignment = Enum.TextXAlignment.Right
		ui.pityVal.TextColor3 = THEME.Text
		ui.pityVal.Text = "160 / 5,000"
		ui.pityVal.Parent = gaugeCard

		local pityTrack = Instance.new("Frame")
		pityTrack.Size = UDim2.new(1, -24, 0, 10)
		pityTrack.Position = UDim2.fromOffset(12, 34)
		pityTrack.BackgroundColor3 = THEME.Surface
		pityTrack.ClipsDescendants = true
		pityTrack.Parent = gaugeCard
		corner(pityTrack, 5)

		ui.pityFill = Instance.new("Frame")
		ui.pityFill.Size = UDim2.fromScale(0, 1)
		ui.pityFill.BackgroundColor3 = THEME.Border
		ui.pityFill.Parent = pityTrack
		corner(ui.pityFill, 5)

		ui.pityShimmer = Instance.new("UIGradient")
		ui.pityShimmer.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 0.35),
		})
		ui.pityShimmer.Parent = ui.pityFill

		ui.tierBtn = Instance.new("TextButton")
		ui.tierBtn.Size = UDim2.fromOffset(146, 30)
		ui.tierBtn.Position = UDim2.fromOffset(12, 58)
		ui.tierBtn.BackgroundColor3 = THEME.Surface
		ui.tierBtn.Font = Enum.Font.GothamBold
		ui.tierBtn.TextSize = 11
		ui.tierBtn.TextColor3 = THEME.Text
		ui.tierBtn.Text = PITY_TIERS[HUB.state.selectedTierIdx].label
		ui.tierBtn.Parent = gaugeCard
		corner(ui.tierBtn, 8)
		stroke(ui.tierBtn, 1)
		attachCardPhysics(ui.tierBtn, ui.tierBtn:FindFirstChildOfClass("UIStroke"), 1.03, THEME.Surface, THEME.CardHover)

		ui.gemsEstVal = Instance.new("TextLabel")
		ui.gemsEstVal.Size = UDim2.new(1, -174, 0, 30)
		ui.gemsEstVal.Position = UDim2.fromOffset(166, 58)
		ui.gemsEstVal.BackgroundTransparency = 1
		ui.gemsEstVal.Font = Enum.Font.GothamBold
		ui.gemsEstVal.TextSize = 12
		ui.gemsEstVal.TextXAlignment = Enum.TextXAlignment.Right
		ui.gemsEstVal.TextTruncate = Enum.TextTruncate.AtEnd
		ui.gemsEstVal.TextColor3 = THEME.Text
		ui.gemsEstVal.Text = "Est. to pity: --"
		ui.gemsEstVal.Parent = gaugeCard

		local queueCard = makeSectionCard(p, "Upcoming Rotation Queue (Hover / Click to Watch)", 92, 3)
		local queueStrip = Instance.new("Frame")
		queueStrip.Size = UDim2.new(1, -24, 0, 34)
		queueStrip.Position = UDim2.fromOffset(12, 30)
		queueStrip.BackgroundTransparency = 1
		queueStrip.Parent = queueCard

		local qLayout = Instance.new("UIListLayout")
		qLayout.FillDirection = Enum.FillDirection.Horizontal
		qLayout.Padding = UDim.new(0, 7)
		qLayout.Parent = queueStrip

		ui.queueDetail = Instance.new("TextLabel")
		ui.queueDetail.Size = UDim2.new(1, -24, 0, 18)
		ui.queueDetail.Position = UDim2.fromOffset(12, 68)
		ui.queueDetail.BackgroundTransparency = 1
		ui.queueDetail.Font = Enum.Font.GothamMedium
		ui.queueDetail.TextSize = 10
		ui.queueDetail.TextXAlignment = Enum.TextXAlignment.Left
		ui.queueDetail.TextTruncate = Enum.TextTruncate.AtEnd
		ui.queueDetail.TextColor3 = THEME.Muted
		ui.queueDetail.Text = "Select a cycle chip to preview slug & toggle watchlist."
		ui.queueDetail.Parent = queueCard

		for i = 1, 4 do
			local chip = Instance.new("TextButton")
			chip.Size = UDim2.new(0.25, -6, 1, 0)
			chip.BackgroundColor3 = THEME.Surface
			chip.Font = Enum.Font.GothamBold
			chip.TextSize = 10
			chip.TextTruncate = Enum.TextTruncate.AtEnd
			chip.TextColor3 = THEME.Text
			chip.Text = "~" .. tostring(i) .. "C  --"
			chip.Parent = queueStrip
			corner(chip, 8)
			local cs = stroke(chip, 1, nil, THEME.BorderDark)
			attachCardPhysics(chip, cs, 1.03, THEME.Surface, THEME.CardHover)
			HUB.tables.queueChips[i] = { btn = chip, stroke = cs, slug = nil }
		end

		local liveChartCard = makeSectionCard(p, "Live Session Charts & Refund Telemetry", 148, 4)
		for _, sp in ipairs({
			{ key = "5★", color = THEME.Soft, y = 32 },
			{ key = "6★", color = THEME.Ok, y = 53 },
			{ key = "EVO", color = THEME.Queue, y = 74 },
			{ key = "REF", color = THEME.Mint, y = 95 },
		}) do
			local kl = Instance.new("TextLabel")
			kl.Size = UDim2.fromOffset(38, 16)
			kl.Position = UDim2.fromOffset(12, sp.y)
			kl.BackgroundTransparency = 1
			kl.Font = Enum.Font.GothamBold
			kl.TextSize = 10
			kl.TextXAlignment = Enum.TextXAlignment.Left
			kl.TextColor3 = THEME.Muted
			kl.Text = sp.key
			kl.Parent = liveChartCard

			local tr = Instance.new("Frame")
			tr.Size = UDim2.new(0.50, -44, 0, 10)
			tr.Position = UDim2.fromOffset(52, sp.y + 3)
			tr.BackgroundColor3 = THEME.Surface
			tr.ClipsDescendants = true
			tr.Parent = liveChartCard
			corner(tr, 5)

			local fl = Instance.new("Frame")
			fl.Size = UDim2.fromScale(0, 1)
			fl.BackgroundColor3 = sp.color
			fl.Parent = tr
			corner(fl, 5)

			local vl = Instance.new("TextLabel")
			vl.Size = UDim2.fromOffset(74, 16)
			vl.Position = UDim2.new(0.50, 4, 0, sp.y)
			vl.BackgroundTransparency = 1
			vl.Font = Enum.Font.GothamBold
			vl.TextSize = 10
			vl.TextXAlignment = Enum.TextXAlignment.Left
			vl.TextColor3 = THEME.Text
			vl.Text = "0"
			vl.Parent = liveChartCard

			HUB.tables.bannerBarFills[sp.key] = fl
			HUB.tables.bannerBarLabels[sp.key] = vl
		end

		local sparkBox = Instance.new("Frame")
		sparkBox.Size = UDim2.new(0.36, -16, 0, 82)
		sparkBox.Position = UDim2.new(0.64, 0, 0, 32)
		sparkBox.BackgroundColor3 = THEME.Surface
		sparkBox.Parent = liveChartCard
		corner(sparkBox, 8)
		stroke(sparkBox, 1, nil, THEME.BorderDark)

		for i = 1, 14 do
			local sb = Instance.new("Frame")
			sb.Size = UDim2.new(1 / 14, -2, 0.1, 0)
			sb.Position = UDim2.new((i - 1) / 14, 1, 0.9, 0)
			sb.BackgroundColor3 = THEME.Border
			sb.BorderSizePixel = 0
			sb.Parent = sparkBox
			corner(sb, 2)
			HUB.tables.bannerSparkBars[i] = sb
		end

		ui.bannerEffLbl = Instance.new("TextLabel")
		ui.bannerEffLbl.Size = UDim2.new(1, -24, 0, 18)
		ui.bannerEffLbl.Position = UDim2.fromOffset(12, 122)
		ui.bannerEffLbl.BackgroundTransparency = 1
		ui.bannerEffLbl.Font = Enum.Font.GothamBold
		ui.bannerEffLbl.TextSize = 10
		ui.bannerEffLbl.TextXAlignment = Enum.TextXAlignment.Left
		ui.bannerEffLbl.TextColor3 = THEME.Muted
		ui.bannerEffLbl.Text = "Refund Eff: 0%  •  Units: 0  •  RTT: --ms"
		ui.bannerEffLbl.Parent = liveChartCard

		local actionCard = makeSectionCard(p, "Quick Actions & Auto-Summon Status", 66, 5)
		ui.refreshBtn = Instance.new("TextButton")
		ui.refreshBtn.Size = UDim2.new(0.34, -12, 0, 28)
		ui.refreshBtn.Position = UDim2.fromOffset(12, 30)
		ui.refreshBtn.BackgroundColor3 = THEME.Surface
		ui.refreshBtn.Font = Enum.Font.GothamBold
		ui.refreshBtn.TextSize = 10
		ui.refreshBtn.TextColor3 = THEME.Text
		ui.refreshBtn.Text = "RESCAN & SYNC"
		ui.refreshBtn.Parent = actionCard
		corner(ui.refreshBtn, 7)
		stroke(ui.refreshBtn, 1)

		ui.copyBtn = Instance.new("TextButton")
		ui.copyBtn.Size = UDim2.new(0.32, -8, 0, 28)
		ui.copyBtn.Position = UDim2.new(0.34, 0, 0, 30)
		ui.copyBtn.BackgroundColor3 = THEME.Surface
		ui.copyBtn.Font = Enum.Font.GothamBold
		ui.copyBtn.TextSize = 10
		ui.copyBtn.TextColor3 = THEME.Text
		ui.copyBtn.Text = "COPY SUMMARY"
		ui.copyBtn.Parent = actionCard
		corner(ui.copyBtn, 7)
		stroke(ui.copyBtn, 1)

		ui.bannerSummonPill = Instance.new("TextLabel")
		ui.bannerSummonPill.Size = UDim2.new(0.34, -16, 0, 28)
		ui.bannerSummonPill.Position = UDim2.new(0.66, 4, 0, 30)
		ui.bannerSummonPill.BackgroundColor3 = THEME.Surface
		ui.bannerSummonPill.Font = Enum.Font.GothamBold
		ui.bannerSummonPill.TextSize = 10
		ui.bannerSummonPill.TextColor3 = THEME.Muted
		ui.bannerSummonPill.Text = "SUMMON: IDLE"
		ui.bannerSummonPill.Parent = actionCard
		corner(ui.bannerSummonPill, 7)
		stroke(ui.bannerSummonPill, 1, nil, THEME.BorderDark)
	end

	-- Watchlist Tab
	do
		local p = HUB.tables.pages.Watchlist
		local searchCard = makeSectionCard(p, "Search & Priority Auto-Discovery", 78, 1)
		ui.filterBox = Instance.new("TextBox")
		ui.filterBox.Size = UDim2.new(1, -24, 0, 32)
		ui.filterBox.Position = UDim2.fromOffset(12, 30)
		ui.filterBox.BackgroundColor3 = THEME.Surface
		ui.filterBox.Font = Enum.Font.GothamMedium
		ui.filterBox.TextSize = 12
		ui.filterBox.TextColor3 = THEME.Text
		ui.filterBox.PlaceholderText = "Search mythics by name or slug..."
		ui.filterBox.Text = ""
		ui.filterBox.ClearTextOnFocus = false
		ui.filterBox.Parent = searchCard
		corner(ui.filterBox, 7)
		stroke(ui.filterBox, 1)

		ui.rosterCountLbl = Instance.new("TextLabel")
		ui.rosterCountLbl.Size = UDim2.new(1, -6, 0, 18)
		ui.rosterCountLbl.LayoutOrder = 2
		ui.rosterCountLbl.BackgroundTransparency = 1
		ui.rosterCountLbl.Font = Enum.Font.GothamMedium
		ui.rosterCountLbl.TextSize = 11
		ui.rosterCountLbl.TextXAlignment = Enum.TextXAlignment.Left
		ui.rosterCountLbl.TextColor3 = THEME.Muted
		ui.rosterCountLbl.Text = "Auto-discovered: 0 mythics | Selected: 0 (Cycle-prioritized)"
		ui.rosterCountLbl.Parent = p

		local listCard = makeSectionCard(p, "Selectable Mythic Checklist", 184, 3)
		ui.checklistScroll = Instance.new("ScrollingFrame")
		ui.checklistScroll.Size = UDim2.new(1, -16, 1, -36)
		ui.checklistScroll.Position = UDim2.fromOffset(8, 30)
		ui.checklistScroll.BackgroundTransparency = 1
		ui.checklistScroll.ScrollBarThickness = 4
		ui.checklistScroll.ScrollBarImageColor3 = THEME.Border
		ui.checklistScroll.CanvasSize = UDim2.fromOffset(0, 0)
		ui.checklistScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		ui.checklistScroll.Parent = listCard

		local cLayout = Instance.new("UIListLayout")
		cLayout.Padding = UDim.new(0, 7)
		cLayout.SortOrder = Enum.SortOrder.LayoutOrder
		cLayout.Parent = ui.checklistScroll

		local histCard = makeSectionCard(p, "Session Rotation Log", 104, 4)
		ui.histBody = Instance.new("TextLabel")
		ui.histBody.Size = UDim2.new(1, -24, 1, -34)
		ui.histBody.Position = UDim2.fromOffset(12, 28)
		ui.histBody.BackgroundTransparency = 1
		ui.histBody.Font = Enum.Font.GothamMedium
		ui.histBody.TextSize = 11
		ui.histBody.TextXAlignment = Enum.TextXAlignment.Left
		ui.histBody.TextYAlignment = Enum.TextYAlignment.Top
		ui.histBody.TextWrapped = true
		ui.histBody.TextColor3 = THEME.Muted
		ui.histBody.Text = "Waiting for rotation change..."
		ui.histBody.Parent = histCard
	end

	-- Summon Tab
	do
		local p = HUB.tables.pages.Summon
		local gateCard = makeSectionCard(p, "Live Featured Gate & Controls", 122, 1)
		ui.gateStatusLbl = Instance.new("TextLabel")
		ui.gateStatusLbl.Size = UDim2.new(1, -24, 0, 22)
		ui.gateStatusLbl.Position = UDim2.fromOffset(12, 30)
		ui.gateStatusLbl.BackgroundTransparency = 1
		ui.gateStatusLbl.Font = Enum.Font.GothamBold
		ui.gateStatusLbl.TextSize = 12
		ui.gateStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
		ui.gateStatusLbl.TextColor3 = THEME.Muted
		ui.gateStatusLbl.Text = "GATE: WAITING FOR WATCHED LIVE MYTHIC"
		ui.gateStatusLbl.Parent = gateCard

		ui.toggleSummonBtn = Instance.new("TextButton")
		ui.toggleSummonBtn.Size = UDim2.new(0.62, -16, 0, 34)
		ui.toggleSummonBtn.Position = UDim2.fromOffset(12, 60)
		ui.toggleSummonBtn.BackgroundColor3 = THEME.Surface
		ui.toggleSummonBtn.Font = Enum.Font.GothamBold
		ui.toggleSummonBtn.TextSize = 11
		ui.toggleSummonBtn.TextColor3 = THEME.Text
		ui.toggleSummonBtn.Text = "AUTO-SUMMON: OFF"
		ui.toggleSummonBtn.Parent = gateCard
		corner(ui.toggleSummonBtn, 8)
		ui.toggleSummonStroke = stroke(ui.toggleSummonBtn, 1.2, nil, THEME.BorderDark)

		ui.stopSummonBtn = Instance.new("TextButton")
		ui.stopSummonBtn.Size = UDim2.new(0.38, -12, 0, 34)
		ui.stopSummonBtn.Position = UDim2.new(0.62, 0, 0, 60)
		ui.stopSummonBtn.BackgroundColor3 = Color3.fromRGB(58, 14, 24)
		ui.stopSummonBtn.Font = Enum.Font.GothamBold
		ui.stopSummonBtn.TextSize = 11
		ui.stopSummonBtn.TextColor3 = THEME.Ok
		ui.stopSummonBtn.Text = "STOP NOW"
		ui.stopSummonBtn.Parent = gateCard
		corner(ui.stopSummonBtn, 8)
		stroke(ui.stopSummonBtn, 1.2, nil, THEME.Border)

		local multCard = makeSectionCard(p, "Batch Multiplier, Gem Floor & Adaptive Pacing", 154, 2)
		for i, mult in ipairs(SUMMON_MULTIPLIERS) do
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0.333, -11, 0, 32)
			b.Position = UDim2.new((i - 1) * 0.333, (i == 1 and 12 or 8), 0, 30)
			b.BackgroundColor3 = (mult == HUB.state.selectedMultiplier) and Color3.fromRGB(58, 14, 24) or THEME.Surface
			b.Font = Enum.Font.GothamBold
			b.TextSize = 12
			b.TextColor3 = THEME.Text
			b.Text = tostring(mult) .. "x"
			b.Parent = multCard
			corner(b, 8)
			local bs = stroke(b, 1.2, nil, (mult == HUB.state.selectedMultiplier) and THEME.Border or THEME.BorderDark)
			HUB.tables.multButtons[mult] = { btn = b, stroke = bs }
			trackConn(b.MouseButton1Click:Connect(function()
				HUB.state.selectedMultiplier = mult
				if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end
			end))
		end

		ui.floorBox = Instance.new("TextBox")
		ui.floorBox.Size = UDim2.new(0.52, -16, 0, 30)
		ui.floorBox.Position = UDim2.fromOffset(12, 70)
		ui.floorBox.BackgroundColor3 = THEME.Surface
		ui.floorBox.Font = Enum.Font.GothamMedium
		ui.floorBox.TextSize = 11
		ui.floorBox.TextColor3 = THEME.Text
		ui.floorBox.PlaceholderText = "Gem reserve floor (e.g. 5000)"
		ui.floorBox.Text = tostring(HUB.state.gemReserveFloor)
		ui.floorBox.ClearTextOnFocus = false
		ui.floorBox.Parent = multCard
		corner(ui.floorBox, 7)
		stroke(ui.floorBox, 1, nil, THEME.BorderDark)

		ui.applyFloorBtn = Instance.new("TextButton")
		ui.applyFloorBtn.Size = UDim2.new(0.48, -12, 0, 30)
		ui.applyFloorBtn.Position = UDim2.new(0.52, 0, 0, 70)
		ui.applyFloorBtn.BackgroundColor3 = THEME.Surface
		ui.applyFloorBtn.Font = Enum.Font.GothamBold
		ui.applyFloorBtn.TextSize = 10
		ui.applyFloorBtn.TextColor3 = THEME.Text
		ui.applyFloorBtn.Text = "SET GEM FLOOR"
		ui.applyFloorBtn.Parent = multCard
		corner(ui.applyFloorBtn, 7)
		stroke(ui.applyFloorBtn, 1, nil, THEME.BorderDark)

		ui.pacingBtn = Instance.new("TextButton")
		ui.pacingBtn.Size = UDim2.new(0.62, -16, 0, 30)
		ui.pacingBtn.Position = UDim2.fromOffset(12, 110)
		ui.pacingBtn.BackgroundColor3 = THEME.Surface
		ui.pacingBtn.Font = Enum.Font.GothamBold
		ui.pacingBtn.TextSize = 10
		ui.pacingBtn.TextColor3 = THEME.Queue
		ui.pacingBtn.Text = "PACING: ADAPTIVE (0.55s)"
		ui.pacingBtn.Parent = multCard
		corner(ui.pacingBtn, 7)
		stroke(ui.pacingBtn, 1, nil, THEME.BorderDark)

		ui.latencyLbl = Instance.new("TextLabel")
		ui.latencyLbl.Size = UDim2.new(0.38, -12, 0, 30)
		ui.latencyLbl.Position = UDim2.new(0.62, 0, 0, 110)
		ui.latencyLbl.BackgroundTransparency = 1
		ui.latencyLbl.Font = Enum.Font.GothamBold
		ui.latencyLbl.TextSize = 10
		ui.latencyLbl.TextXAlignment = Enum.TextXAlignment.Right
		ui.latencyLbl.TextColor3 = THEME.Muted
		ui.latencyLbl.Text = "RTT: --ms"
		ui.latencyLbl.Parent = multCard

		local optsCard = makeSectionCard(p, "Preview Skip & Smart Stop Guards", 156, 3)
		ui.setAutoSkipVisual = makeToggleRow(optsCard, "FAST SKIP PREVIEWS (RollBrawl.HUD)", "Auto-clicks TAP TO CONTINUE cards during rolls", 28, HUB.state.autoSkipPreviews, function(v) HUB.state.autoSkipPreviews = v end)
		ui.setPauseOnHitVisual = makeToggleRow(optsCard, "PAUSE ON WATCHED TARGET HIT", "Stops auto-summon & pops animated banner when target drops", 68, HUB.state.pauseOnTargetHit, function(v) HUB.state.pauseOnTargetHit = v end)
		ui.setStopOnNewVisual = makeToggleRow(optsCard, "STOP ON NEW UNIT (new=true)", "Pauses on first-time unlocks so you can review", 108, HUB.state.stopOnNewUnit, function(v) HUB.state.stopOnNewUnit = v end)

		local statsCard = makeSectionCard(p, "Summon Telemetry & Session Feed", 184, 4)
		ui.pullsVal = makeRow(statsCard, "BATCHES SENT", 30)
		ui.skipsVal = makeRow(statsCard, "PREVIEWS SKIPPED", 52)
		ui.lastRollVal = makeRow(statsCard, "LAST ROLL", 74)

		local feedScroll = Instance.new("ScrollingFrame")
		feedScroll.Size = UDim2.new(1, -24, 0, 56)
		feedScroll.Position = UDim2.fromOffset(12, 98)
		feedScroll.BackgroundColor3 = THEME.Surface
		feedScroll.ScrollBarThickness = 3
		feedScroll.ScrollBarImageColor3 = THEME.Border
		feedScroll.CanvasSize = UDim2.fromOffset(0, 0)
		feedScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		feedScroll.Parent = statsCard
		corner(feedScroll, 7)

		ui.feedLbl = Instance.new("TextLabel")
		ui.feedLbl.Size = UDim2.new(1, -12, 0, 0)
		ui.feedLbl.Position = UDim2.fromOffset(6, 4)
		ui.feedLbl.AutomaticSize = Enum.AutomaticSize.Y
		ui.feedLbl.BackgroundTransparency = 1
		ui.feedLbl.Font = Enum.Font.Code
		ui.feedLbl.TextSize = 10
		ui.feedLbl.TextXAlignment = Enum.TextXAlignment.Left
		ui.feedLbl.TextYAlignment = Enum.TextYAlignment.Top
		ui.feedLbl.TextColor3 = THEME.Muted
		ui.feedLbl.Text = "No batches yet."
		ui.feedLbl.Parent = feedScroll

		ui.flushLogBtn = Instance.new("TextButton")
		ui.flushLogBtn.Size = UDim2.new(1, -24, 0, 22)
		ui.flushLogBtn.Position = UDim2.fromOffset(12, 158)
		ui.flushLogBtn.BackgroundColor3 = THEME.Surface
		ui.flushLogBtn.Font = Enum.Font.GothamBold
		ui.flushLogBtn.TextSize = 10
		ui.flushLogBtn.TextColor3 = THEME.Text
		ui.flushLogBtn.Text = "FLUSH LOG TO GAME FOLDER"
		ui.flushLogBtn.Parent = statsCard
		corner(ui.flushLogBtn, 6)
		stroke(ui.flushLogBtn, 1, nil, THEME.BorderDark)
	end

	-- Play Tab
	do
		local p = HUB.tables.pages.Play
		local st = HUB.state
		local t = HUB.tables

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(1, -6, 0, 56)
		topBar.LayoutOrder = 1
		topBar.BackgroundColor3 = THEME.Card
		topBar.BackgroundTransparency = 0.14
		topBar.Parent = p
		corner(topBar, 12)
		stroke(topBar, 1.2, nil, THEME.BorderDark)

		ui.playPowerSummary = Instance.new("TextLabel")
		ui.playPowerSummary.Size = UDim2.new(0.45, -14, 0, 20)
		ui.playPowerSummary.Position = UDim2.fromOffset(14, 8)
		ui.playPowerSummary.BackgroundTransparency = 1
		ui.playPowerSummary.Font = Enum.Font.GothamBold
		ui.playPowerSummary.TextSize = 12
		ui.playPowerSummary.TextXAlignment = Enum.TextXAlignment.Left
		ui.playPowerSummary.TextColor3 = THEME.Text
		ui.playPowerSummary.Text = "POWER: --"
		ui.playPowerSummary.Parent = topBar

		ui.playStatusSummary = Instance.new("TextLabel")
		ui.playStatusSummary.Size = UDim2.new(0.55, -14, 0, 20)
		ui.playStatusSummary.Position = UDim2.new(0.45, 0, 0, 8)
		ui.playStatusSummary.BackgroundTransparency = 1
		ui.playStatusSummary.Font = Enum.Font.GothamMedium
		ui.playStatusSummary.TextSize = 11
		ui.playStatusSummary.TextXAlignment = Enum.TextXAlignment.Right
		ui.playStatusSummary.TextTruncate = Enum.TextTruncate.AtEnd
		ui.playStatusSummary.TextColor3 = THEME.Muted
		ui.playStatusSummary.Text = st.lastPlayStatus
		ui.playStatusSummary.Parent = topBar

		local yieldBtn = Instance.new("TextButton")
		yieldBtn.Size = UDim2.fromOffset(172, 20)
		yieldBtn.Position = UDim2.fromOffset(14, 30)
		yieldBtn.BackgroundColor3 = THEME.Surface
		yieldBtn.Font = Enum.Font.GothamBold
		yieldBtn.TextSize = 10
		yieldBtn.TextColor3 = st.autoYieldStory and THEME.Ok or THEME.Muted
		yieldBtn.Text = "YIELD S/ST: " .. (st.autoYieldStory and "ON" or "OFF")
		yieldBtn.Parent = topBar
		corner(yieldBtn, 6)
		local yieldStroke = stroke(yieldBtn, 1, nil, st.autoYieldStory and THEME.Border or THEME.BorderDark)

		local raidFmtBtn = Instance.new("TextButton")
		raidFmtBtn.Size = UDim2.fromOffset(132, 20)
		raidFmtBtn.Position = UDim2.fromOffset(192, 30)
		raidFmtBtn.BackgroundColor3 = THEME.Surface
		raidFmtBtn.Font = Enum.Font.GothamBold
		raidFmtBtn.TextSize = 10
		raidFmtBtn.TextColor3 = THEME.Soft
		raidFmtBtn.Text = "RAID: HARDCODED"
		raidFmtBtn.Parent = topBar
		corner(raidFmtBtn, 6)
		stroke(raidFmtBtn, 1, nil, THEME.BorderDark)
		ui.raidFmtBtn = raidFmtBtn

		local eventModeBtn = Instance.new("TextButton")
		eventModeBtn.Size = UDim2.fromOffset(132, 20)
		eventModeBtn.Position = UDim2.new(1, -276, 0, 30)
		eventModeBtn.BackgroundColor3 = THEME.Surface
		eventModeBtn.Font = Enum.Font.GothamBold
		eventModeBtn.TextSize = 10
		eventModeBtn.TextColor3 = THEME.Mint
		eventModeBtn.Text = "EV: " .. st.eventReplayMode
		eventModeBtn.Parent = topBar
		corner(eventModeBtn, 6)
		stroke(eventModeBtn, 1, nil, THEME.BorderDark)
		ui.eventModeBtn = eventModeBtn

		local resetCacheBtn = Instance.new("TextButton")
		resetCacheBtn.Size = UDim2.fromOffset(130, 20)
		resetCacheBtn.Position = UDim2.new(1, -138, 0, 30)
		resetCacheBtn.BackgroundColor3 = THEME.Surface
		resetCacheBtn.Font = Enum.Font.GothamBold
		resetCacheBtn.TextSize = 10
		resetCacheBtn.TextColor3 = THEME.Queue
		resetCacheBtn.Text = "RESET CACHE"
		resetCacheBtn.Parent = topBar
		corner(resetCacheBtn, 6)
		stroke(resetCacheBtn, 1, nil, THEME.BorderDark)

		trackConn(eventModeBtn.MouseButton1Click:Connect(function()
			local cur = 1
			for i, m in ipairs(EVENT_REPLAY_MODES) do
				if m == st.eventReplayMode then cur = i; break end
			end
			st.eventReplayMode = EVENT_REPLAY_MODES[(cur % #EVENT_REPLAY_MODES) + 1]
			eventModeBtn.Text = "EV: " .. st.eventReplayMode
			savePlayCache()
		end))

		trackConn(resetCacheBtn.MouseButton1Click:Connect(function()
			if HUB.fns.resetPlayCache then HUB.fns.resetPlayCache() end
		end))

		trackConn(yieldBtn.MouseButton1Click:Connect(function()
			st.autoYieldStory = not st.autoYieldStory
			if st.autoYieldStory and t.playEnabled.AutoStory and t.playEnabled.AutoStage then
				t.playEnabled.AutoStage = false
				if t.playSwitchSetters.AutoStage then t.playSwitchSetters.AutoStage(false) end
			end
			yieldBtn.Text = "YIELD S/ST: " .. (st.autoYieldStory and "ON" or "OFF")
			yieldBtn.TextColor3 = st.autoYieldStory and THEME.Ok or THEME.Muted
			yieldStroke.Color = st.autoYieldStory and THEME.Border or THEME.BorderDark
			savePlayCache()
		end))

		local gridHolder = Instance.new("Frame")
		gridHolder.Size = UDim2.new(1, -6, 0, 0)
		gridHolder.AutomaticSize = Enum.AutomaticSize.Y
		gridHolder.LayoutOrder = 2
		gridHolder.BackgroundTransparency = 1
		gridHolder.Parent = p

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(0.5, -6, 0, 166)
		grid.CellPadding = UDim2.fromOffset(12, 12)
		grid.FillDirectionMaxCells = 2
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = gridHolder

		local function setModeState(modeId: PlayModeId, enabled: boolean)
			t.playEnabled[modeId] = enabled
			if enabled then
				t.playFailCounts[modeId] = 0
				t.playLastFire[modeId .. "_Start"] = 0
			end

			if modeId == "EventRaid" then
				st.eventStopToken += 1
				st.eventReplayAttempts = 0
				st.eventLastAction = "none"
				st.eventLastError = "none"
				st.eventRunStartedAt = 0
				if enabled then
					-- Mutual exclusion: Event Mode yields/pauses Raid Boss to prevent collisions
					if t.playEnabled.AutoRaid then
						t.playEnabled.AutoRaid = false
						if t.playSwitchSetters.AutoRaid then t.playSwitchSetters.AutoRaid(false) end
						st.lastPlayStatus = "Event Mode active -> yielded Raid Boss"
					end
					if st.raidModeOwner == "AutoRaid" and not st.raidRemoteBusy then
						st.raidModeOwner = nil
					end
					st.eventPhase = "IDLE"
					if HUB.fns.startEventRaidWorker then HUB.fns.startEventRaidWorker(st.eventStopToken) end
				else
					st.eventPhase = "IDLE"
					st.eventWorkerRunning = false
					if st.raidModeOwner == "EventRaid" and not st.raidRemoteBusy then
						st.raidModeOwner = nil
					end
				end
			elseif modeId == "AutoRaid" then
				if enabled then
					if t.playEnabled.EventRaid then
						-- Event Mode has priority; block enabling Raid Boss while Event Mode is active
						t.playEnabled.AutoRaid = false
						if t.playSwitchSetters.AutoRaid then t.playSwitchSetters.AutoRaid(false) end
						st.lastPlayStatus = "Blocked Raid Boss: Event Mode is active"
					else
						st.raidModeOwner = "AutoRaid"
					end
				else
					if st.raidModeOwner == "AutoRaid" and not st.raidRemoteBusy then
						st.raidModeOwner = nil
					end
				end
			end

			if enabled and st.autoYieldStory then
				if modeId == "AutoStory" and t.playEnabled.AutoStage then
					t.playEnabled.AutoStage = false
					if t.playSwitchSetters.AutoStage then t.playSwitchSetters.AutoStage(false) end
					st.lastPlayStatus = "Yielded Stage -> Story"
				elseif modeId == "AutoStage" and t.playEnabled.AutoStory then
					t.playEnabled.AutoStory = false
					if t.playSwitchSetters.AutoStory then t.playSwitchSetters.AutoStory(false) end
					st.lastPlayStatus = "Yielded Story -> Stage"
				end
			end

			if modeId == "Arena" and enabled then st.arenaAllowQueue = true end
			savePlayCache()
			if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
		end

		for idx, cfg in ipairs(PLAY_GRID_MODES) do
			local card = Instance.new("Frame")
			card.Name = "ModeCard_" .. cfg.id
			card.LayoutOrder = idx
			card.BackgroundColor3 = THEME.Card
			card.BackgroundTransparency = 0.14
			card.Parent = gridHolder
			corner(card, 12)
			local cStroke = stroke(card, 1.25, nil, THEME.BorderDark)

			local tagLbl = Instance.new("TextLabel")
			tagLbl.Size = UDim2.new(1, -24, 0, 15)
			tagLbl.Position = UDim2.fromOffset(12, 10)
			tagLbl.BackgroundTransparency = 1
			tagLbl.Font = Enum.Font.GothamBold
			tagLbl.TextSize = 9
			tagLbl.TextXAlignment = Enum.TextXAlignment.Left
			tagLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tagLbl.TextColor3 = cfg.isEvent and THEME.Queue or THEME.Border
			tagLbl.Text = cfg.tag
			tagLbl.Parent = card

			local cardTitleLbl = Instance.new("TextLabel")
			cardTitleLbl.Size = UDim2.new(1, -24, 0, 22)
			cardTitleLbl.Position = UDim2.fromOffset(12, 24)
			cardTitleLbl.BackgroundTransparency = 1
			cardTitleLbl.Font = Enum.Font.GothamBold
			cardTitleLbl.TextSize = 14
			cardTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
			cardTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
			cardTitleLbl.TextColor3 = THEME.Text
			cardTitleLbl.Text = cfg.title
			cardTitleLbl.Parent = card

			local qolLbl = Instance.new("TextLabel")
			qolLbl.Size = UDim2.new(1, -24, 0, 16)
			qolLbl.Position = UDim2.fromOffset(12, 47)
			qolLbl.BackgroundTransparency = 1
			qolLbl.Font = Enum.Font.GothamMedium
			qolLbl.TextSize = 10
			qolLbl.TextXAlignment = Enum.TextXAlignment.Left
			qolLbl.TextTruncate = Enum.TextTruncate.AtEnd
			qolLbl.TextColor3 = THEME.Muted
			qolLbl.Text = cfg.desc or "REC: --  |  PWR: --"
			qolLbl.Parent = card

			local pickerBtn: TextButton? = nil
			local raidBossBtn: TextButton? = nil
			local inputBox: TextBox? = nil

			if cfg.hasRaidBoss and cfg.diffs then
				pickerBtn = Instance.new("TextButton")
				pickerBtn.Size = UDim2.new(1, -24, 0, 24)
				pickerBtn.Position = UDim2.fromOffset(12, 66)
				pickerBtn.BackgroundColor3 = THEME.Surface
				pickerBtn.Font = Enum.Font.GothamBold
				pickerBtn.TextSize = 10
				pickerBtn.TextColor3 = THEME.Text
				pickerBtn.Parent = card
				corner(pickerBtn, 7)
				stroke(pickerBtn, 1, nil, THEME.BorderDark)

				local curIdx = math.clamp(st.raidDiffIdx, 1, #cfg.diffs)
				pickerBtn.Text = "DIFF: " .. cfg.diffs[curIdx]
				trackConn(pickerBtn.MouseButton1Click:Connect(function()
					curIdx = (curIdx % #cfg.diffs) + 1
					st.raidDiffIdx = curIdx
					pickerBtn.Text = "DIFF: " .. cfg.diffs[curIdx]
					savePlayCache()
					if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
				end))

				raidBossBtn = Instance.new("TextButton")
				raidBossBtn.Size = UDim2.new(1, -24, 0, 24)
				raidBossBtn.Position = UDim2.fromOffset(12, 94)
				raidBossBtn.BackgroundColor3 = THEME.Surface
				raidBossBtn.Font = Enum.Font.GothamBold
				raidBossBtn.TextSize = 10
				raidBossBtn.TextTruncate = Enum.TextTruncate.AtEnd
				raidBossBtn.TextColor3 = THEME.Soft
				raidBossBtn.Text = "BOSS: " .. prettifyRaidBossId(st.raidId) .. " ▾"
				raidBossBtn.Parent = card
				corner(raidBossBtn, 7)
				stroke(raidBossBtn, 1, nil, THEME.BorderDark)
				ui.raidBossBtn = raidBossBtn
			elseif cfg.hasDiff and cfg.diffs then
				pickerBtn = Instance.new("TextButton")
				pickerBtn.Size = UDim2.new(1, -24, 0, 30)
				pickerBtn.Position = UDim2.fromOffset(12, 70)
				pickerBtn.BackgroundColor3 = THEME.Surface
				pickerBtn.Font = Enum.Font.GothamBold
				pickerBtn.TextSize = 10
				pickerBtn.TextColor3 = cfg.isEvent and THEME.Mint or THEME.Text
				pickerBtn.Parent = card
				corner(pickerBtn, 8)
				stroke(pickerBtn, 1, nil, cfg.isEvent and THEME.Border or THEME.BorderDark)

				local curIdx = 1
				if cfg.id == "AutoStory" then
					for i, d in ipairs(cfg.diffs) do if d == st.storyDiff then curIdx = i end end
				elseif cfg.id == "EventRaid" then
					st.eventRaidDiff = normalizeEventDiff(st.eventRaidDiff)
					for i, d in ipairs(cfg.diffs) do if d == st.eventRaidDiff then curIdx = i end end
				end
				pickerBtn.Text = "DIFF: " .. cfg.diffs[curIdx]
				trackConn(pickerBtn.MouseButton1Click:Connect(function()
					curIdx = (curIdx % #cfg.diffs) + 1
					local chosen = cfg.diffs[curIdx]
					if cfg.id == "AutoStory" then
						st.storyDiff = chosen
					elseif cfg.id == "EventRaid" then
						st.eventRaidDiff = normalizeEventDiff(chosen)
						st.eventLastError = "none"
					end
					pickerBtn.Text = "DIFF: " .. chosen
					savePlayCache()
					if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
				end))
			elseif cfg.hasBoss and cfg.bosses then
				pickerBtn = Instance.new("TextButton")
				pickerBtn.Size = UDim2.new(1, -24, 0, 30)
				pickerBtn.Position = UDim2.fromOffset(12, 70)
				pickerBtn.BackgroundColor3 = THEME.Surface
				pickerBtn.Font = Enum.Font.GothamBold
				pickerBtn.TextSize = 10
				pickerBtn.TextColor3 = THEME.Soft
				pickerBtn.Text = "BOSS: " .. (cfg.bosses[st.elemBossIdx] or cfg.bosses[1])
				pickerBtn.Parent = card
				corner(pickerBtn, 8)
				stroke(pickerBtn, 1, nil, THEME.BorderDark)
				trackConn(pickerBtn.MouseButton1Click:Connect(function()
					st.elemBossIdx = (st.elemBossIdx % #cfg.bosses) + 1
					pickerBtn.Text = "BOSS: " .. cfg.bosses[st.elemBossIdx]
					savePlayCache()
					if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
				end))
			elseif cfg.hasStage then
				inputBox = Instance.new("TextBox")
				inputBox.Size = UDim2.new(1, -24, 0, 30)
				inputBox.Position = UDim2.fromOffset(12, 70)
				inputBox.BackgroundColor3 = THEME.Surface
				inputBox.Font = Enum.Font.GothamBold
				inputBox.TextSize = 11
				inputBox.TextColor3 = THEME.Text
				inputBox.ClearTextOnFocus = false
				inputBox.Text = string.format("%d-%d-%d", st.stageWorld, st.stageChapter, st.stageIndex)
				inputBox.Parent = card
				corner(inputBox, 8)
				stroke(inputBox, 1, nil, THEME.BorderDark)
				ui.stageBox = inputBox
				trackConn(inputBox.FocusLost:Connect(function()
					local w, c, s = string.match(trim(inputBox.Text), "(%d+)%D+(%d+)%D+(%d+)")
					if w and c and s then
						st.stageWorld = math.max(1, tonumber(w) or 1)
						st.stageChapter = math.max(1, tonumber(c) or 1)
						st.stageIndex = math.max(1, tonumber(s) or 1)
					end
					inputBox.Text = string.format("%d-%d-%d", st.stageWorld, st.stageChapter, st.stageIndex)
					savePlayCache()
				end))
			elseif cfg.hasWave then
				inputBox = Instance.new("TextBox")
				inputBox.Size = UDim2.new(1, -24, 0, 30)
				inputBox.Position = UDim2.fromOffset(12, 70)
				inputBox.BackgroundColor3 = THEME.Surface
				inputBox.Font = Enum.Font.GothamBold
				inputBox.TextSize = 11
				inputBox.TextColor3 = THEME.Text
				inputBox.ClearTextOnFocus = false
				inputBox.Text = "RESTART WAVE: " .. tostring(st.infiniteRestartWave)
				inputBox.Parent = card
				corner(inputBox, 8)
				stroke(inputBox, 1, nil, THEME.BorderDark)
				ui.waveBox = inputBox
				trackConn(inputBox.FocusLost:Connect(function()
					local n = parseFirstNumber(inputBox.Text)
					if n then st.infiniteRestartWave = math.max(0, math.floor(n)) end
					inputBox.Text = "RESTART WAVE: " .. tostring(st.infiniteRestartWave)
					savePlayCache()
				end))
			else
				local infoPill = Instance.new("TextLabel")
				infoPill.Size = UDim2.new(1, -24, 0, 30)
				infoPill.Position = UDim2.fromOffset(12, 70)
				infoPill.BackgroundColor3 = THEME.Surface
				infoPill.Font = Enum.Font.GothamMedium
				infoPill.TextSize = 10
				infoPill.TextColor3 = THEME.Muted
				infoPill.Text = cfg.desc or "Ready"
				infoPill.Parent = card
				corner(infoPill, 8)
			end

			local toggleBtn = Instance.new("TextButton")
			toggleBtn.Size = UDim2.new(1, -24, 0, 34)
			toggleBtn.Position = UDim2.fromOffset(12, 122)
			toggleBtn.BackgroundColor3 = THEME.Surface
			toggleBtn.Font = Enum.Font.GothamBold
			toggleBtn.TextSize = 11
			toggleBtn.TextColor3 = THEME.Muted
			toggleBtn.Text = "OFF"
			toggleBtn.Parent = card
			corner(toggleBtn, 8)
			local tStroke = stroke(toggleBtn, 1.1, nil, THEME.BorderDark)

			local function setVisual(active: boolean)
				tween(toggleBtn, TweenInfo.new(0.16), {
					BackgroundColor3 = active and Color3.fromRGB(58, 14, 24) or THEME.Surface,
					TextColor3 = active and THEME.Text or THEME.Muted,
				}, "ptBg")
				tStroke.Color = active and THEME.Border or THEME.BorderDark
				toggleBtn.Text = active and "ENABLED" or "OFF"
				cStroke.Color = active and THEME.Border or THEME.BorderDark
			end

			t.playSwitchSetters[cfg.id] = setVisual
			t.playCards[cfg.id] = {
				frame = card,
				stroke = cStroke,
				qol = qolLbl,
				tag = tagLbl,
				picker = pickerBtn,
				raidBossBtn = raidBossBtn,
				toggle = toggleBtn,
			}

			trackConn(toggleBtn.MouseButton1Click:Connect(function()
				local nextState = not (t.playEnabled[cfg.id] == true)
				setVisual(nextState)
				setModeState(cfg.id :: PlayModeId, nextState)
			end))
		end

		local noteLbl = Instance.new("TextLabel")
		noteLbl.Size = UDim2.new(1, -6, 0, 20)
		noteLbl.LayoutOrder = 3
		noteLbl.BackgroundTransparency = 1
		noteLbl.Font = Enum.Font.GothamMedium
		noteLbl.TextSize = 10
		noteLbl.TextXAlignment = Enum.TextXAlignment.Left
		noteLbl.TextColor3 = THEME.Muted
		noteLbl.Text = "v1.3.6.4: Hardcoded Raid Bosses (no auto-detect), Event Mode mutual exclusion, serialized Raid remote lock."
		noteLbl.Parent = p
	end

	-- Events Tab
	do
		local p = HUB.tables.pages.Events
		local eventCard = makeSectionCard(p, "Limited & Event Windows", 164, 1)
		ui.themedEndsVal = makeRow(eventCard, "THEMED BANNER", 34)
		ui.pixelmasVal = makeRow(eventCard, "PIXELMAS EVENT", 64)
		ui.patchAgeVal = makeRow(eventCard, "PATCH AGE", 94)
		ui.worldBossVal = makeRow(eventCard, "WORLD BOSS", 124)

		local pityCard = makeSectionCard(p, "Secondary Pity Trackers", 94, 2)
		ui.limPityVal = makeRow(pityCard, "LIMITED PITY", 34)
		ui.crestPityVal = makeRow(pityCard, "CREST PITY", 62)
	end

	-- Settings Tab
	do
		local p = HUB.tables.pages.Settings
		local cfgCard = makeSectionCard(p, "Config Profiles (" .. HUB.paths.gameDir .. ")", 268, 1)

		ui.cfgListScroll = Instance.new("ScrollingFrame")
		ui.cfgListScroll.Size = UDim2.new(1, -24, 0, 96)
		ui.cfgListScroll.Position = UDim2.fromOffset(12, 30)
		ui.cfgListScroll.BackgroundColor3 = THEME.Surface
		ui.cfgListScroll.BackgroundTransparency = 0.2
		ui.cfgListScroll.ScrollBarThickness = 4
		ui.cfgListScroll.ScrollBarImageColor3 = THEME.Border
		ui.cfgListScroll.CanvasSize = UDim2.fromOffset(0, 0)
		ui.cfgListScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		ui.cfgListScroll.Parent = cfgCard
		corner(ui.cfgListScroll, 8)
		stroke(ui.cfgListScroll, 1, nil, THEME.BorderDark)

		local lLayout = Instance.new("UIListLayout")
		lLayout.Padding = UDim.new(0, 5)
		lLayout.Parent = ui.cfgListScroll

		local lPad = Instance.new("UIPadding")
		lPad.PaddingTop = UDim.new(0, 6); lPad.PaddingBottom = UDim.new(0, 6); lPad.PaddingLeft = UDim.new(0, 6); lPad.PaddingRight = UDim.new(0, 6)
		lPad.Parent = ui.cfgListScroll

		ui.cfgNameBox = Instance.new("TextBox")
		ui.cfgNameBox.Size = UDim2.new(1, -24, 0, 30)
		ui.cfgNameBox.Position = UDim2.fromOffset(12, 134)
		ui.cfgNameBox.BackgroundColor3 = THEME.Surface
		ui.cfgNameBox.Font = Enum.Font.GothamMedium
		ui.cfgNameBox.TextSize = 11
		ui.cfgNameBox.TextColor3 = THEME.Text
		ui.cfgNameBox.PlaceholderText = "Type config name (e.g. pride_hunt)..."
		ui.cfgNameBox.Text = ""
		ui.cfgNameBox.ClearTextOnFocus = false
		ui.cfgNameBox.Parent = cfgCard
		corner(ui.cfgNameBox, 8)
		stroke(ui.cfgNameBox, 1, nil, THEME.BorderDark)

		local function makeGridBtn(text: string, pos: UDim2, size: UDim2, isPrimary: boolean): TextButton
			local b = Instance.new("TextButton")
			b.Size = size; b.Position = pos; b.BackgroundColor3 = isPrimary and Color3.fromRGB(58, 14, 24) or THEME.Surface
			b.Font = Enum.Font.GothamBold; b.TextSize = 11; b.TextColor3 = THEME.Text; b.Text = text; b.Parent = cfgCard
			corner(b, 8); local s = stroke(b, 1.1, nil, isPrimary and THEME.Border or THEME.BorderDark)
			attachCardPhysics(b, s, 1.025, b.BackgroundColor3, THEME.CardHover)
			return b
		end

		ui.saveCfgBtn = makeGridBtn("SAVE CONFIG", UDim2.fromOffset(12, 172), UDim2.new(0.5, -16, 0, 28), true)
		ui.loadCfgBtn = makeGridBtn("LOAD CONFIG", UDim2.new(0.5, 4, 0, 172), UDim2.new(0.5, -16, 0, 28), false)
		ui.setAutoBtn = makeGridBtn("SET AUTOLOAD", UDim2.fromOffset(12, 206), UDim2.new(0.5, -16, 0, 28), false)
		ui.delCfgBtn = makeGridBtn("DELETE CONFIG", UDim2.new(0.5, 4, 0, 206), UDim2.new(0.5, -16, 0, 28), false)
		ui.clearAutoBtn = makeGridBtn("CLEAR AUTOLOAD", UDim2.fromOffset(12, 238), UDim2.new(1, -24, 0, 22), false)
		ui.clearAutoBtn.TextSize = 10; ui.clearAutoBtn.TextColor3 = THEME.Muted

		local sCard = makeSectionCard(p, "Alerts, Auto-Execute & Sync Behavior", 256, 2)
		ui.setAutoExecVisual = makeToggleRow(sCard, "AUTO EXECUTE ON REJOIN", HUB.api.queueTeleportFn and ("Syncs & queues " .. HUB.paths.loaderFile) or "Executor missing queue_on_teleport API", 28, HUB.state.autoExecEnabled, function(v)
			HUB.state.autoExecEnabled = v
			if v then local lOk, lMsg = syncGameLoader(false); local qOk, qMsg = queueAutoExec(); statusBar.Text = qOk and ("Auto-Rejoin ON: " .. (lOk and lMsg or qMsg)) or ("Auto-Rejoin ON: " .. qMsg)
			else statusBar.Text = "Auto-execute on rejoin disabled" end
		end)
		ui.setAlertNextVisual = makeToggleRow(sCard, "ALERT: NEXT UP (UPCOMING)", "Persistent modal + looping sound when watched unit is next", 62, HUB.state.alertNextEnabled, function(v) HUB.state.alertNextEnabled = v end)
		ui.setAlertLiveVisual = makeToggleRow(sCard, "ALERT: LIVE NOW (URGENT)", "Persistent modal + looping sound when watched unit goes live", 96, HUB.state.alertLiveEnabled, function(v) HUB.state.alertLiveEnabled = v end)
		ui.setMuteVisual = makeToggleRow(sCard, "MUTE LOOPING SOUND", "Silences alarms & hit chimes while keeping banners visible", 130, HUB.state.soundMuted, function(v) HUB.state.soundMuted = v; if v and HUB.fns.stopAlertSound then HUB.fns.stopAlertSound() end end)
		ui.setPulseVisual = makeToggleRow(sCard, "CRIMSON BORDER PULSE", "Flashes the window stroke on Standard banner rotation", 164, HUB.state.pulseEnabled, function(v) HUB.state.pulseEnabled = v end)
		ui.setPreferAttrVisual = makeToggleRow(sCard, "PREFER ATTRIBUTES", "Uses ReplicatedStorage attributes first, PlayerGui as fallback", 198, HUB.state.preferAttributes, function(v) HUB.state.preferAttributes = v end)
		ui.setPauseMinVisual = makeToggleRow(sCard, "PAUSE WHILE MINIMIZED", "Saves CPU while docked in mini-pill", 224, HUB.state.pauseWhenMinimized, function(v) HUB.state.pauseWhenMinimized = v end)

		local soundCard = makeSectionCard(p, "Custom Alert Sound ID", 104, 3)
		ui.soundBox = Instance.new("TextBox")
		ui.soundBox.Size = UDim2.new(0.72, -16, 0, 30); ui.soundBox.Position = UDim2.fromOffset(12, 30); ui.soundBox.BackgroundColor3 = THEME.Surface
		ui.soundBox.Font = Enum.Font.GothamMedium; ui.soundBox.TextSize = 11; ui.soundBox.TextColor3 = THEME.Text; ui.soundBox.Text = HUB.state.alertSoundId; ui.soundBox.ClearTextOnFocus = false; ui.soundBox.Parent = soundCard
		corner(ui.soundBox, 7); stroke(ui.soundBox, 1)

		ui.testSoundBtn = Instance.new("TextButton")
		ui.testSoundBtn.Size = UDim2.new(0.28, -8, 0, 30); ui.testSoundBtn.Position = UDim2.new(0.72, -2, 0, 30); ui.testSoundBtn.BackgroundColor3 = THEME.Surface
		ui.testSoundBtn.Font = Enum.Font.GothamBold; ui.testSoundBtn.TextSize = 10; ui.testSoundBtn.TextColor3 = THEME.Text; ui.testSoundBtn.Text = "APPLY / TEST"; ui.testSoundBtn.Parent = soundCard
		corner(ui.testSoundBtn, 7); stroke(ui.testSoundBtn, 1)

		ui.volBtn = Instance.new("TextButton")
		ui.volBtn.Size = UDim2.new(1, -24, 0, 26); ui.volBtn.Position = UDim2.fromOffset(12, 68); ui.volBtn.BackgroundColor3 = THEME.Surface
		ui.volBtn.Font = Enum.Font.GothamBold; ui.volBtn.TextSize = 10; ui.volBtn.TextColor3 = THEME.Text; ui.volBtn.Text = "ALERT VOLUME: 65% (CLICK TO CYCLE)"; ui.volBtn.Parent = soundCard
		corner(ui.volBtn, 6); stroke(ui.volBtn, 1)

		local keyCard = makeSectionCard(p, "Minimize Hotkey & Diagnostics", 104, 4)
		local keyLbl = Instance.new("TextLabel")
		keyLbl.Size = UDim2.new(0.56, -12, 0, 30); keyLbl.Position = UDim2.fromOffset(12, 30); keyLbl.BackgroundTransparency = 1
		keyLbl.Font = Enum.Font.GothamMedium; keyLbl.TextSize = 12; keyLbl.TextXAlignment = Enum.TextXAlignment.Left; keyLbl.TextColor3 = THEME.Text; keyLbl.Text = "Toggle Minimize / Restore"; keyLbl.Parent = keyCard

		ui.keyBindBtn = Instance.new("TextButton")
		ui.keyBindBtn.Size = UDim2.new(0.44, -12, 0, 30); ui.keyBindBtn.Position = UDim2.new(0.56, 0, 0, 30); ui.keyBindBtn.BackgroundColor3 = THEME.Surface
		ui.keyBindBtn.Font = Enum.Font.GothamBold; ui.keyBindBtn.TextSize = 11; ui.keyBindBtn.TextColor3 = THEME.Text; ui.keyBindBtn.Text = HUB.state.toggleKey.Name; ui.keyBindBtn.Parent = keyCard
		corner(ui.keyBindBtn, 7); stroke(ui.keyBindBtn, 1)

		ui.diagBtn = Instance.new("TextButton")
		ui.diagBtn.Size = UDim2.new(1, -24, 0, 28); ui.diagBtn.Position = UDim2.fromOffset(12, 68); ui.diagBtn.BackgroundColor3 = THEME.Surface
		ui.diagBtn.Font = Enum.Font.GothamBold; ui.diagBtn.TextSize = 11; ui.diagBtn.TextColor3 = THEME.Text; ui.diagBtn.Text = "COPY ATTRIBUTE DIAGNOSTIC"; ui.diagBtn.Parent = keyCard
		corner(ui.diagBtn, 7); stroke(ui.diagBtn, 1)
	end
end

-- ==================== LOGIC, PLAY ENGINE (v1.3.6.4) & SYNC ====================
do
	local st = HUB.state
	local t = HUB.tables
	local ui = HUB.ui

	local indexPageWatched = false
	local indexSyncScheduled = false
	local raidDropdownOpen = false

	function HUB.fns.stopAlertSound() pcall(function() ui.alertSound:Stop() end) end
	function HUB.fns.setMinimized(state: boolean) st.isMinimized = state; ui.main.Visible = not state; ui.pill.Visible = state; if state then ui.raidDropdown.Visible = false; raidDropdownOpen = false end end

	function HUB.fns.refreshNavStyles(activeIdx: number)
		for idx, btn in ipairs(t.navButtons) do
			local active = (idx == activeIdx)
			tween(btn, TweenInfo.new(0.18, Enum.EasingStyle.Quint), { BackgroundColor3 = active and Color3.fromRGB(58, 14, 24) or THEME.Card, TextColor3 = active and THEME.Text or THEME.Muted }, "navBg")
			local strokeObj = btn:FindFirstChildOfClass("UIStroke")
			if strokeObj then tween(strokeObj, TweenInfo.new(0.18), { Color = active and THEME.Border or THEME.BorderDark }, "navStroke") end
			if active and ui.sideRail then tween(ui.sideRail, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(4, 14 + (idx - 1) * 50 + 6) }, "rail") end
		end
	end

	function HUB.fns.showConfirm(titleStr: string, bodyStr: string, yesLabel: string?, onConfirm: (() -> ())?)
		ui.confirmTitle.Text = titleStr; ui.confirmBody.Text = bodyStr; ui.confirmYesBtn.Text = yesLabel or "CONFIRM"; st.confirmCallback = onConfirm; ui.confirmOverlay.Visible = true
	end

	function HUB.fns.dismissHitBanner()
		tween(ui.hitBanner, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Position = UDim2.new(0.5, -228, 0, -124), BackgroundTransparency = 1 }, "hitPos")
		tween(ui.hitScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { Scale = 0.9 }, "hitScale")
		task.delay(0.26, function() if not st.unmounted and ui.hitBanner.Position.Y.Offset <= -100 then ui.hitBanner.Visible = false end end)
	end

	function HUB.fns.showTargetPullBanner(mythLabel: string, sourceNote: string?, tag: string?)
		if st.unmounted then return end
		ui.hitBadge.Text = "TARGET PULLED  //  " .. string.upper(tostring(tag or "WATCHED MYTHIC"))
		ui.hitTitle.Text = string.upper(tostring(mythLabel or "WATCHED MYTHIC"))
		ui.hitSub.Text = string.format("%s  •  Batches: %d  •  Skipped: %d  •  Ref: +%s", sourceNote or "Auto-Summon Hit", st.pullsSentCount, st.previewsDismissedCount, formatCommas(st.totalRefundGems))
		ui.hitBanner.BackgroundTransparency = 0.04; ui.hitBanner.Position = UDim2.new(0.5, -228, 0, -124); ui.hitScale.Scale = 0.86; ui.hitBanner.Visible = true
		tween(ui.hitBanner, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, -228, 0, 18) }, "hitPos")
		tween(ui.hitScale, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.03 }, "hitScale")
		task.delay(0.28, function() if not st.unmounted and ui.hitBanner.Visible then tween(ui.hitScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Scale = 1 }, "hitScale") end end)
		ui.hitStroke.Color = Color3.fromRGB(255, 190, 202); tween(ui.hitStroke, TweenInfo.new(0.75, Enum.EasingStyle.Quad), { Color = THEME.Ok }, "hitStroke")
		if not st.soundMuted then ui.hitChime.SoundId = st.alertSoundId; ui.hitChime.Volume = st.soundVolume; pcall(function() ui.hitChime:Play() end) end
	end

	function HUB.fns.triggerPersistentAlert(urgency: string, mythLabel: string, cycleKey: string)
		if st.unmounted then return end
		if urgency == "NEXT" and not st.alertNextEnabled then return end
		if urgency == "LIVE" and not st.alertLiveEnabled then return end
		local dedup = cycleKey .. ":" .. urgency
		if st.lastAlertCycleKey == dedup then return end
		st.lastAlertCycleKey = dedup
		if urgency == "LIVE" then
			ui.alertBadge.Text = "URGENT  //  WATCHED MYTHIC IS LIVE"; ui.alertBadge.TextColor3 = THEME.Ok; ui.alertStroke.Color = THEME.Border
			ui.alertMsg.Text = string.format("%s is LIVE on the Standard Featured Mythic banner. Close this alert manually to stop the alarm.", mythLabel)
		else
			ui.alertBadge.Text = "UPCOMING  //  WATCHED MYTHIC NEXT UP"; ui.alertBadge.TextColor3 = THEME.Queue; ui.alertStroke.Color = THEME.Queue
			ui.alertMsg.Text = string.format("%s is NEXT UP after the current Standard rotation ends. Close this alert manually to stop the alarm.", mythLabel)
		end
		ui.alertOverlay.Visible = true
		if not st.soundMuted then ui.alertSound.SoundId = st.alertSoundId; ui.alertSound.Volume = st.soundVolume; pcall(function() ui.alertSound:Play() end) end
	end

	local function safeRequireShared(name: string): { [any]: any }?
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local mod = shared and shared:FindFirstChild(name)
		if not (mod and mod:IsA("ModuleScript")) then return nil end
		local req = (getrenv and getrenv().require) or require
		local ok, data = pcall(req :: any, mod)
		return (ok and type(data) == "table") and data or nil
	end

	local function getHud(): Instance?
		local pg = HUB.lp:FindFirstChild("PlayerGui")
		local rb = pg and pg:FindFirstChild("RollBrawl")
		return rb and rb:FindFirstChild("HUD") or nil
	end

	local function isGuiChainVisible(obj: Instance?): boolean
		local pg = HUB.lp:FindFirstChild("PlayerGui")
		local cur = obj
		while cur and cur ~= pg do
			if cur:IsA("ScreenGui") then
				if not cur.Enabled then return false end
			elseif cur:IsA("GuiObject") then
				if not cur.Visible then return false end
				if cur:IsA("CanvasGroup") and cur.GroupTransparency >= 0.99 then return false end
			end
			cur = cur.Parent
		end
		return true
	end

	local function isHudVisible(name: string): boolean
		local hud = getHud()
		local inst = hud and hud:FindFirstChild(name)
		return inst and inst:IsA("GuiObject") and isGuiChainVisible(inst) or false
	end

	local function readHudText(path: { string }): string
		local cur: Instance? = getHud()
		for _, seg in ipairs(path) do
			if not cur then return "" end
			cur = cur:FindFirstChild(seg)
		end
		if cur and (cur:IsA("TextLabel") or cur:IsA("TextButton")) then return trim(cur.Text) end
		return ""
	end

	local function getTeamPower(): number
		local attr = HUB.lp:GetAttribute("Power")
		if type(attr) == "number" then return attr end
		return parseFirstNumber(readHudText({ "Raid", "panel", "Page", "PowerBar", "TeamPower" })) or 0
	end

	local function fireGuiButton(btn: GuiButton): boolean
		local fired = false
		if type(EXEC_ENV.firesignal) == "function" then
			for _, sigName in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down" }) do
				local ok, sig = pcall(function() return (btn :: any)[sigName] end)
				if ok and sig and pcall(EXEC_ENV.firesignal, sig) then
					fired = true
					break
				end
			end
		end
		if not fired and type(EXEC_ENV.getconnections) == "function" then
			for _, sigName in ipairs({ "Activated", "MouseButton1Click" }) do
				local ok, conns = pcall(function() return EXEC_ENV.getconnections((btn :: any)[sigName]) end)
				if ok and type(conns) == "table" then
					for _, c in ipairs(conns) do
						local fn = c.Function or c.function_
						if type(fn) == "function" then
							pcall(fn)
							fired = true
						end
					end
					if fired then break end
				end
			end
		end
		return fired
	end

	-- Hardcoded Raid Boss helpers (v1.3.6.4)
	local function getSelectedRaidBossId(): string
		st.raidId = normalizeHardcodedRaidId(st.raidId)
		return st.raidId
	end

	local function rebuildRaidDropdownRows()
		for _, child in ipairs(ui.raidDropdown:GetChildren()) do
			if child:IsA("TextButton") then child:Destroy() end
		end
		local currentId = getSelectedRaidBossId()
		for _, boss in ipairs(RAID_BOSS_REGISTRY) do
			local isSelected = (boss.id == currentId)
			local row = Instance.new("TextButton")
			row.Size = UDim2.new(1, 0, 0, 26)
			row.BackgroundColor3 = isSelected and Color3.fromRGB(58, 14, 24) or THEME.Card
			row.Font = Enum.Font.GothamBold
			row.TextSize = 10
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = isSelected and THEME.Text or THEME.Muted
			row.Text = (isSelected and "  [ON] " or "  ") .. boss.label
			row.ZIndex = 56
			row.Parent = ui.raidDropdown
			corner(row, 6)
			trackConn(row.MouseButton1Click:Connect(function()
				st.raidId = boss.id
				t.playLastFire.Raid_Start = 0
				t.playFailCounts.AutoRaid = 0
				raidDropdownOpen = false
				ui.raidDropdown.Visible = false
				savePlayCache()
				if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
			end))
		end
	end

	local function toggleRaidDropdown()
		if not ui.raidBossBtn or not ui.raidBossBtn.Parent then return end
		raidDropdownOpen = not raidDropdownOpen
		if raidDropdownOpen then
			rebuildRaidDropdownRows()
			local absPos = ui.raidBossBtn.AbsolutePosition
			local absSize = ui.raidBossBtn.AbsoluteSize
			ui.raidDropdown.Size = UDim2.fromOffset(math.max(180, absSize.X), 108)
			ui.raidDropdown.Position = UDim2.fromOffset(absPos.X, absPos.Y + absSize.Y + 4)
			ui.raidDropdown.Visible = true
		else
			ui.raidDropdown.Visible = false
		end
	end

	local function resolveRaidTierIndex(): number
		return math.clamp(st.raidDiffIdx or 1, 1, #RAID_DIFF_TIERS)
	end

	local function syncEventRaidState()
		local hud = getHud()
		local raidMod = safeRequireShared("Raid")
		local leftTxt = readHudText({ "Pixelmas", "Label" })
		if leftTxt == "" then leftTxt = readHudText({ "PixelmasWindow", "panel", "PixelmasContent", "Label" }) end
		local bossTxt = readHudText({ "PixelmasWindow", "panel", "BossWell", "Label" })
		if bossTxt == "" and raidMod and type(raidMod.Boss) == "string" then bossTxt = raidMod.Boss end

		local detectedTag = st.eventTag or "Winter"
		if hud and hud:FindFirstChild("PixelmasWindow") then
			detectedTag = "Winter"
		end
		local attrTag = ReplicatedStorage:GetAttribute("EventTag") or HUB.lp:GetAttribute("EventTag")
		if type(attrTag) == "string" and attrTag ~= "" then detectedTag = attrTag end

		local recPower = 158000
		local win = hud and hud:FindFirstChild("PixelmasWindow")
		if win then
			for _, d in ipairs(win:GetDescendants()) do
				if d:IsA("TextLabel") and string.find(string.upper(d.Text), "REC", 1, true) then recPower = parseFirstNumber(d.Text) or recPower; break end
			end
		end

		local hasPixelAnchor = (win ~= nil) or (hud and hud:FindFirstChild("Pixelmas") ~= nil) or false
		local newBoss = bossTxt ~= "" and string.lower(trim(bossTxt)) or string.lower(trim(st.eventBossId or "krampus"))
		local normDiff = normalizeEventDiff(st.eventRaidDiff)
		local sig = table.concat({ detectedTag, newBoss, normDiff, tostring(recPower), leftTxt }, "|")
		if sig ~= st.lastEventRaidSig then
			st.lastEventRaidSig = sig
			st.eventTag = detectedTag
			st.eventRaidBoss = string.upper(newBoss)
			st.eventBossId = newBoss
			st.eventRaidDiff = normDiff
			st.eventRaidRecPower = recPower
			st.eventRaidLeft = leftTxt ~= "" and leftTxt or (hasPixelAnchor and "ACTIVE" or "READY")
			st.eventRaidEnded = false
			savePlayCache()
		end
	end

	local function canFirePlay(key: string, cd: number): boolean
		local now = os.clock()
		if (now - (t.playLastFire[key] or 0)) < cd then return false end
		t.playLastFire[key] = now
		return true
	end

	local function invokePlayRemote(remoteName: string, ...: any): (boolean, any)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local r = remotes and remotes:FindFirstChild(remoteName)
		if not r then return false, "Remote missing" end
		local args = { ... }
		if r:IsA("RemoteFunction") then
			return pcall(function() return r:InvokeServer(unpackFn(args)) end)
		elseif r:IsA("RemoteEvent") then
			local ok, err = pcall(function() r:FireServer(unpackFn(args)) end)
			return ok == true, err
		end
		return false, "Unsupported remote class"
	end

	-- Serialized Raid remote invoker with mutual-exclusion guard (v1.3.6.4)
	local function invokeRaidRemoteLocked(owner: "EventRaid" | "AutoRaid", ...: any): (boolean, any)
		if owner == "AutoRaid" and (t.playEnabled.EventRaid == true or st.raidModeOwner == "EventRaid") then
			return false, "Yielded to Event Mode"
		end

		local waitDeadline = os.clock() + 3.0
		while st.raidRemoteBusy and os.clock() < waitDeadline do
			task.wait(0.05)
		end
		if st.raidRemoteBusy then
			return false, "Raid remote busy"
		end

		local gap = st.minRaidInvokeGap - (os.clock() - st.lastRaidInvokeAt)
		if gap > 0 then
			task.wait(gap)
		end

		st.raidRemoteBusy = true
		st.raidModeOwner = owner
		st.lastRaidInvokeAt = os.clock()
		local ok, res = invokePlayRemote("Raid", ...)
		st.lastRaidInvokeAt = os.clock()
		st.raidRemoteBusy = false
		return ok, res
	end

	local function isExplicitFailureResponse(res: any): boolean
		if type(res) == "table" then
			if res.ok == false or res.success == false or res.error ~= nil then
				return true
			end
		elseif type(res) == "boolean" and res == false then
			return true
		end
		return false
	end

	local function createHardcodedRaidLobby(bossId: string, tierIdx: number): boolean
		if t.playEnabled.EventRaid or st.raidModeOwner == "EventRaid" then
			return false
		end
		local hardcodedId = normalizeHardcodedRaidId(bossId)
		local tier = math.clamp(math.floor(tonumber(tierIdx) or 1), 1, 3)
		local ok, res = invokeRaidRemoteLocked("AutoRaid", "create", tier, hardcodedId)
		if ok and not isExplicitFailureResponse(res) then
			st.lastPlayStatus = string.format("Raid created: %s (tier %d)", prettifyRaidBossId(hardcodedId), tier)
			return true
		end
		return false
	end

	local function recordPlayFailure(mode: PlayModeId, label: string)
		local n = (t.playFailCounts[mode] or 0) + 1
		t.playFailCounts[mode] = n
		if n >= st.playFailThreshold then
			t.playEnabled[mode] = false
			if t.playSwitchSetters[mode] then t.playSwitchSetters[mode](false) end
			if mode == "AutoRaid" and st.raidModeOwner == "AutoRaid" then
				st.raidModeOwner = nil
			end
			st.lastPlayStatus = string.format("%s paused after %d errors", label, n)
		end
	end

	-- ==================== EVENT MODE LOOP (SIMULTANEOUS SOLO+START) ====================
	local function findEventResultRoot(): Instance?
		local pg = HUB.lp:FindFirstChild("PlayerGui")
		if not pg then return nil end

		local rollBrawl = pg:FindFirstChild("RollBrawl")
		local hud = rollBrawl and rollBrawl:FindFirstChild("HUD")
		local direct = hud and hud:FindFirstChild("RaidResult")
		if direct and isGuiChainVisible(direct) then
			return direct
		end

		for _, d in ipairs(pg:GetDescendants()) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and isGuiChainVisible(d) then
				local upper = string.upper(tostring(d.Text or ""))
				if string.find(upper, "RAID CLEARED", 1, true)
					or string.find(upper, "PLAY AGAIN", 1, true)
					or string.match(upper, "WAIT%s+%d+S")
				then
					local anc = d.Parent
					while anc and anc ~= hud and anc ~= pg do
						if anc.Name == "RaidResult" or anc.Name == "panel" then
							return anc
						end
						anc = anc.Parent
					end
					return d.Parent
				end
			end
		end
		return nil
	end

	local function getEventButtonText(btn: GuiButton): string
		if btn:IsA("TextButton") then
			return tostring(btn.Text or "")
		end
		for _, d in ipairs(btn:GetDescendants()) do
			if d:IsA("TextLabel") then
				local txt = tostring(d.Text or "")
				if txt ~= "" then return txt end
			end
		end
		return ""
	end

	local function parseEventWaitSeconds(text: string): number?
		local upper = string.upper(text)
		local secs = string.match(upper, "WAIT%s*(%d+)%s*S")
		if secs then return tonumber(secs) end
		local numOnly = string.match(upper, "^%s*(%d+)%s*S%s*$")
		if numOnly then return tonumber(numOnly) end
		return nil
	end

	local function findEventReplaySlotButton(root: Instance): (GuiButton?, string)
		local fallbackBtn: GuiButton? = nil
		local fallbackText = ""

		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("GuiButton") and isGuiChainVisible(d) then
				local txt = getEventButtonText(d)
				local up = string.upper(txt)
				local nameUp = string.upper(d.Name)

				if string.find(up, "AUTO RAID", 1, true) or string.find(up, "BACK", 1, true) then
					continue
				end

				if parseEventWaitSeconds(txt) ~= nil then
					return d, txt
				end

				if string.find(up, "PLAY AGAIN", 1, true) or string.find(nameUp, "PLAYAGAIN", 1, true) or string.find(nameUp, "REPLAY", 1, true) then
					return d, txt
				end

				if not fallbackBtn and (string.find(nameUp, "AGAIN", 1, true) or string.find(nameUp, "RETRY", 1, true)) then
					fallbackBtn = d
					fallbackText = txt
				end
			end
		end

		return fallbackBtn, fallbackText
	end

	local function isEventButtonCooldownLocked(btn: GuiButton, txt: string): (boolean, number?)
		local waitSec = parseEventWaitSeconds(txt)
		if waitSec then return true, waitSec end
		if not btn.Active then return true, nil end
		local okCol, col = pcall(function() return btn.ImageColor3 end)
		if okCol and typeof(col) == "Color3" then
			local maxC = math.max(col.R, col.G, col.B)
			local minC = math.min(col.R, col.G, col.B)
			if maxC > 0 and (maxC - minC) < 0.06 and maxC < 0.65 then
				return true, nil
			end
		end
		return false, nil
	end

	local function isEventRunning(runToken: number): boolean
		return (not st.unmounted) and (t.playEnabled.EventRaid == true) and (runToken == st.eventStopToken)
	end

	local function waitForEventReplayReady(resultRoot: Instance, runToken: number): GuiButton?
		local deadline = os.clock() + st.eventMaxCooldownWait
		while isEventRunning(runToken) and os.clock() < deadline do
			if not isGuiChainVisible(resultRoot) then return nil end
			local btn, txt = findEventReplaySlotButton(resultRoot)
			if btn then
				local locked, waitSec = isEventButtonCooldownLocked(btn, txt)
				if not locked then return btn end
				st.eventPhase = "COOLDOWN_WAIT"
				st.eventLastAction = waitSec and ("wait:" .. tostring(waitSec) .. "s") or "wait:locked"
				st.lastPlayStatus = "Event Mode " .. st.eventLastAction
				if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
				task.wait((waitSec or 0.5) + st.eventResultCooldownPad)
			else
				task.wait(0.25)
			end
		end
		return nil
	end

	local function invokeEventRaid(args: { any }): (boolean, any)
		local ok, res = invokeRaidRemoteLocked("EventRaid", table.unpack(args))
		if not ok then return false, res end
		if isExplicitFailureResponse(res) then return false, "server rejected" end
		return true, res
	end

	local function tryClickEventUiStart(): boolean
		local hud = getHud()
		if not hud then return false end
		for _, d in ipairs(hud:GetDescendants()) do
			if d:IsA("GuiButton") and isGuiChainVisible(d) then
				local up = string.upper(getEventButtonText(d))
				local nameUp = string.upper(d.Name)
				if string.find(up, "SOLO", 1, true) or string.find(nameUp, "SOLO", 1, true) or string.find(nameUp, "STARTWINTER", 1, true) then
					if fireGuiButton(d) then return true end
				end
			end
		end
		return false
	end

	local function enterEventSoloRun(runToken: number): boolean
		syncEventRaidState()
		local diffName = normalizeEventDiff(st.eventRaidDiff)
		local diffNum = EVENT_DIFF_MAP[diffName] or 1
		local tag = tostring(st.eventTag or "Winter")
		local bossSlug = string.lower(trim(tostring(st.eventBossId or "krampus")))

		local createVariants: { { label: string, args: { any } } } = {
			{ label = "solo" .. tag, args = { "solo" .. tag, diffNum, bossSlug } },
			{ label = "solo_" .. string.lower(tag), args = { "solo_" .. string.lower(tag), diffNum, bossSlug } },
			{ label = "solo" .. tag .. "_str", args = { "solo" .. tag, diffName, bossSlug } },
		}

		st.eventPhase = "CREATING"
		local createdOk = false
		local lastErr = "no solo verb matched"

		for _, v in ipairs(createVariants) do
			if not isEventRunning(runToken) then return false end
			st.eventLastAction = v.label .. "(" .. diffName .. ")"
			local okC, resC = invokeEventRaid(v.args)
			if okC then
				createdOk = true
				break
			end
			lastErr = tostring(resC)
		end

		if not createdOk and not tryClickEventUiStart() then
			st.eventLastError = "solo: " .. lastErr
			return false
		end

		task.wait(math.max(0.65, st.eventStartDelay))
		if not isEventRunning(runToken) then return false end

		if not findEventResultRoot() and not isHudVisible("LeaveRaid") then
			st.eventPhase = "STARTING"
			st.eventLastAction = "start(fallback)"
			local okStart, resStart = invokeEventRaid({ "start" })
			if not isEventRunning(runToken) then return false end
			if not okStart and not isHudVisible("LeaveRaid") then
				st.eventLastError = "start: " .. tostring(resStart)
				return false
			end
		end

		st.eventLastError = "none"
		st.eventReplayAttempts = 0
		st.eventRunStartedAt = os.clock()
		t.playFailCounts.EventRaid = 0
		st.eventPhase = "IN_RUN"
		st.lastPlayStatus = string.format("Event Mode started (%s %s)", string.upper(bossSlug), diffName)
		savePlayCache()
		return true
	end

	local function handleEventResultScreen(resultRoot: Instance, runToken: number): boolean
		st.eventPhase = "RESULT_SEEN"
		task.wait(st.eventPostResultWait)
		if not isEventRunning(runToken) then return false end

		if st.eventReplayMode == "UI_FIRST" then
			local readyBtn = waitForEventReplayReady(resultRoot, runToken)
			if not isEventRunning(runToken) then return false end
			if readyBtn and fireGuiButton(readyBtn) then
				st.eventLastAction = "ui:PLAY_AGAIN"
				st.eventLastError = "none"
				st.eventRunStartedAt = os.clock()
				st.eventPhase = "IN_RUN"
				st.lastPlayStatus = "Event Mode replayed (ui:PLAY_AGAIN)"
				savePlayCache()
				return true
			end
		end

		if st.eventReplayMode ~= "BACK_RESET" and type(st.eventReplayToken) == "number" and st.eventReplayToken >= 1000 then
			if st.eventReplayAttempts < st.eventMaxReplayAttempts then
				st.eventReplayAttempts += 1
				st.eventPhase = "REPLAYING"
				local replayVerb = "replay" .. tostring(st.eventTag or "Winter")
				st.eventLastAction = "remote:" .. replayVerb
				local okReplay, resReplay = invokeEventRaid({ replayVerb, st.eventReplayToken })
				if not isEventRunning(runToken) then return false end
				if okReplay then
					st.eventLastError = "none"
					st.eventRunStartedAt = os.clock()
					st.eventPhase = "IN_RUN"
					st.lastPlayStatus = "Event Mode replayed (" .. st.eventLastAction .. ")"
					savePlayCache()
					return true
				end
				st.eventLastError = "replay: " .. tostring(resReplay)
			end
		end

		local backBtn: GuiButton? = nil
		for _, d in ipairs(resultRoot:GetDescendants()) do
			if d:IsA("GuiButton") and isGuiChainVisible(d) and string.find(string.upper(getEventButtonText(d)), "BACK", 1, true) then
				backBtn = d
				break
			end
		end
		if backBtn and fireGuiButton(backBtn) then
			st.eventLastAction = "ui:BACK"
			st.eventPhase = "COOLDOWN"
			st.lastPlayStatus = "Event Mode returned to lobby (ui:BACK)"
			task.wait(st.eventRetryDelay)
			return false
		end

		st.eventLastAction = "fallback:cooldown"
		st.eventPhase = "COOLDOWN"
		st.lastPlayStatus = "Event Mode cooldown (err: " .. tostring(st.eventLastError) .. ")"
		task.wait(st.eventRetryDelay)
		return false
	end

	local function eventRaidLoopWorker(runToken: number)
		st.eventWorkerRunning = true
		st.raidModeOwner = "EventRaid"
		local handledResult = false

		while isEventRunning(runToken) do
			local resultRoot = findEventResultRoot()
			if resultRoot then
				if not handledResult then
					handledResult = true
					st.playRunsCount += 1
					if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
					handleEventResultScreen(resultRoot, runToken)
				end
			else
				handledResult = false
				if st.eventPhase == "IN_RUN" and st.eventRunStartedAt > 0 and (os.clock() - st.eventRunStartedAt) > st.eventRunTimeout then
					st.eventPhase = "COOLDOWN"
					st.eventLastError = "timeout->retry"
					st.lastPlayStatus = "Event Mode watchdog reset (retrying)"
				end

				if st.eventPhase == "IDLE" or st.eventPhase == "COOLDOWN" then
					if not enterEventSoloRun(runToken) then
						st.eventPhase = "COOLDOWN"
						st.lastPlayStatus = "Event Mode cooldown (" .. tostring(st.eventLastError) .. ")"
						if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
						task.wait(st.eventRetryDelay)
					end
				end
			end

			if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
			task.wait(st.eventPollInterval)
		end

		if runToken == st.eventStopToken then
			st.eventPhase = "IDLE"
			st.eventWorkerRunning = false
			if st.raidModeOwner == "EventRaid" and not st.raidRemoteBusy then
				st.raidModeOwner = nil
			end
			if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
		end
	end

	function HUB.fns.startEventRaidWorker(runToken: number)
		task.spawn(eventRaidLoopWorker, runToken)
	end

	function HUB.fns.resetPlayCache()
		if safeIsFile(HUB.paths.playCacheFile) and HUB.api.hasDelFile then pcall(EXEC_ENV.delfile, HUB.paths.playCacheFile) end
		st.storyStageNum = 1; st.storyDiff = "NORMAL"; st.raidDiffIdx = 1; st.raidId = "raid_gun"; st.raidCreateFormat = "HARDCODED"
		st.raidModeOwner = nil; st.raidRemoteBusy = false
		st.eventTag = "Winter"; st.eventBossId = "krampus"; st.eventRaidDiff = "NORMAL"; st.eventRaidEnded = false
		st.eventReplayToken = nil; st.eventReplayAttempts = 0; st.eventPhase = "IDLE"; st.eventLastAction = "none"; st.eventLastError = "none"
		st.eventRunStartedAt = 0; st.eventStopToken += 1
		st.bossRushId = "bijuu"; st.bossRushAllowAutoLeave = false
		savePlayCache()
		st.lastPlayStatus = "Learned cache reset"
		if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
	end

	function HUB.fns.refreshPlayUi()
		if not ui.playPowerSummary then return end
		syncEventRaidState()
		st.raidId = normalizeHardcodedRaidId(st.raidId)
		local pwr = getTeamPower()
		ui.playPowerSummary.Text = "POWER: " .. formatCommas(pwr)
		ui.playStatusSummary.Text = st.lastPlayStatus
		if ui.raidFmtBtn then ui.raidFmtBtn.Text = "RAID: HARDCODED" end
		if ui.eventModeBtn then ui.eventModeBtn.Text = "EV: " .. st.eventReplayMode end

		local storyMod = safeRequireShared("Story")
		local storyRec = (storyMod and parseFirstNumber(tostring(storyMod.RecPower))) or 80000
		local rushRec = parseFirstNumber(readHudText({ "BossRush", "panel", "well", "PowerBox", "Label" })) or 87500
		local elemRec = parseFirstNumber(readHudText({ "ElemRush", "panel", "ElemPage", "Rec" })) or 350000
		local raidRec = parseFirstNumber(readHudText({ "Raid", "panel", "Page", "Diff1", "V2" })) or 57000
		local raidTierIdx = resolveRaidTierIndex()
		local raidTierName = RAID_DIFF_TIERS[raidTierIdx] or "NORMAL"

		local recMap: { [string]: number } = { AutoStory = storyRec, AutoStage = storyRec, AutoRaid = raidRec, EventRaid = st.eventRaidRecPower or 158000, ElemRush = elemRec, BossRush = rushRec }

		for modeId, info in pairs(t.playCards) do
			local rec = recMap[modeId]
			if rec and rec > 0 then
				local ok = pwr >= rec
				info.qol.Text = string.format("REC %s [%s]  |  PWR %s", formatCommas(rec), ok and "OK" or "LOW", formatCommas(pwr))
				info.qol.TextColor3 = ok and THEME.Mint or THEME.Queue
			else
				info.qol.Text = "PWR: " .. formatCommas(pwr); info.qol.TextColor3 = THEME.Muted
			end

			if modeId == "EventRaid" then
				local diffName = normalizeEventDiff(st.eventRaidDiff)
				info.tag.Text = (st.eventRaidBoss or "KRAMPUS") .. " • " .. diffName .. " • " .. st.eventPhase
				info.tag.TextColor3 = THEME.Mint
				if info.picker then info.picker.Text = "DIFF: " .. diffName end
				info.toggle.Text = t.playEnabled.EventRaid and "ENABLED" or "OFF"
				info.toggle.TextColor3 = t.playEnabled.EventRaid and THEME.Text or THEME.Muted
			elseif modeId == "AutoRaid" then
				if info.picker then
					info.picker.Text = "DIFF: " .. raidTierName
				end
				if info.raidBossBtn then
					local arrow = raidDropdownOpen and "▴" or "▾"
					info.raidBossBtn.Text = "BOSS: " .. prettifyRaidBossId(st.raidId) .. " " .. arrow
				end
				if t.playEnabled.EventRaid then
					info.tag.Text = "YIELDED (EVENT)"
					info.tag.TextColor3 = THEME.Queue
				else
					info.tag.Text = "HARDCODED"
					info.tag.TextColor3 = THEME.Border
				end
			elseif modeId == "AutoStage" then
				info.tag.Text = "GUARDED"; info.tag.TextColor3 = THEME.Queue
			elseif modeId == "BossRush" then
				info.tag.Text = st.bossRushAllowAutoLeave and "AUTO-LEAVE ON" or "GUARDED"
			end
		end
	end

	function HUB.fns.tickPlayModes()
		if st.unmounted or (st.isMinimized and st.pauseWhenMinimized) then return end
		syncEventRaidState()

		local storyDone = isHudVisible("StoryResult")
		local raidDone = isHudVisible("RaidResult")
		local rushChoiceVis = isHudVisible("RushChoice")
		local rushDone = isHudVisible("RushResult")

		if t.playEnabled.AutoStory and not t.playEnabled.AutoStage then
			local diffNum = STORY_DIFF_MAP[string.upper(st.storyDiff)] or 1
			if storyDone then st.storyStageNum += 1; savePlayCache() end
			if (storyDone or not isHudVisible("LeaveStory")) and canFirePlay("Story_Start", 3.5) then
				local okStart = invokePlayRemote("Story", "start", st.storyStageNum, diffNum)
				if okStart then st.playRunsCount += 1 else recordPlayFailure("AutoStory", "Story") end
			end
		end

		if t.playEnabled.AutoStage then
			st.lastPlayStatus = "Stage Farm guarded (capture real stage remote)"
		end

		-- Event Mode owns mutual exclusion over Raid Boss
		if t.playEnabled.EventRaid then
			if t.playEnabled.AutoRaid then
				t.playEnabled.AutoRaid = false
				if t.playSwitchSetters.AutoRaid then t.playSwitchSetters.AutoRaid(false) end
			end
			if not st.eventWorkerRunning and HUB.fns.startEventRaidWorker then
				HUB.fns.startEventRaidWorker(st.eventStopToken)
			end
		elseif t.playEnabled.AutoRaid then
			local tierIdx = resolveRaidTierIndex()
			local chosenBossId = getSelectedRaidBossId()
			if raidDone and st.raidModeOwner == "AutoRaid" and canFirePlay("Raid_Back", 2.0) then
				invokeRaidRemoteLocked("AutoRaid", "back")
				st.raidModeOwner = nil
			elseif not isHudVisible("LeaveRaid") and canFirePlay("Raid_Start", 4.5) then
				local created = createHardcodedRaidLobby(chosenBossId, tierIdx)
				if created then
					local okStart, resStart = invokeRaidRemoteLocked("AutoRaid", "start")
					if okStart and not isExplicitFailureResponse(resStart) then
						st.playRunsCount += 1
						savePlayCache()
					else
						st.raidModeOwner = nil
						recordPlayFailure("AutoRaid", "Raid Boss")
					end
				else
					st.raidModeOwner = nil
					recordPlayFailure("AutoRaid", "Raid Boss")
				end
			end
		end

		if t.playEnabled.Infinite and st.infiniteRestartWave > 0 then
			local curWave = parseFirstNumber(readHudText({ "panel", "Label" }))
			if curWave and curWave >= st.infiniteRestartWave and canFirePlay("Inf_Restart", 6.0) then
				invokePlayRemote("Infinite", "Restart"); st.lastPlayStatus = "Infinite restarted at wave " .. tostring(curWave)
			end
		end

		if t.playEnabled.BossRush then
			if rushChoiceVis and canFirePlay("Rush_Continue", 1.5) then
				invokePlayRemote("Rush", "continue")
			elseif rushDone and st.bossRushAllowAutoLeave and canFirePlay("Rush_Leave", 2.0) then
				invokePlayRemote("Rush", "leave")
			else
				local cd = parseClockSeconds(readHudText({ "BossRush", "panel", "StartRush", "Label" }))
				if (cd == nil or cd <= 0) and (rushDone or not isHudVisible("GiveUpRush")) and canFirePlay("Rush_Start", 5.0) then
					local okStart = invokePlayRemote("Rush", "start", st.bossRushId)
					if okStart then st.playRunsCount += 1; savePlayCache() else recordPlayFailure("BossRush", "Boss Rush") end
				end
			end
		end

		if t.playEnabled.ElemRush then
			local winsTxt = readHudText({ "ElemRush", "panel", "ElemPage", "WinsLeft" })
			local leftWins = tonumber(string.match(winsTxt, "(%d+)%s*/"))
			local enterTxt = string.upper(readHudText({ "ElemRush", "panel", "ElemPage", "EnterState" }))
			local blocked = (leftWins ~= nil and leftWins <= 0) or (string.find(enterTxt, "ONLY ", 1, true) ~= nil and string.find(enterTxt, "MAY ENTER", 1, true) ~= nil)
			if not blocked and canFirePlay("Elem_Start", 5.0) then
				local okStart = invokePlayRemote("Elem", "Start", ELEM_BOSS_PRESETS[st.elemBossIdx] or "IFRIT")
				if okStart then st.playRunsCount += 1 else recordPlayFailure("ElemRush", "Elemental Rush") end
			end
		end

		if t.playEnabled.WorldBoss then
			if not isHudVisible("WorldBossTimer") and canFirePlay("WB_Join", 6.0) then
				local okJoin = invokePlayRemote("WorldBoss", "Join")
				if okJoin then st.playRunsCount += 1 else recordPlayFailure("WorldBoss", "World Boss") end
			end
		end

		if t.playEnabled.Arena and st.arenaAllowQueue then
			if not isHudVisible("GiveUpArena") and canFirePlay("Arena_Queue", 8.0) then
				local okQueue = invokePlayRemote("Arena", "Queue")
				if okQueue then st.playRunsCount += 1 else recordPlayFailure("Arena", "Arena") end
			end
		end

		if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
	end

	if ui.raidBossBtn then
		trackConn(ui.raidBossBtn.MouseButton1Click:Connect(toggleRaidDropdown))
	end

	-- Roster, Summon, Config & Tracker
	local function registerMythic(slug: any, patch: { [string]: any }?): string?
		local key = string.lower(trim(slug))
		if key == "" then return nil end
		local entry = t.rosterIndex[key]
		if not entry then entry = { label = prettifySlug(key), title = nil, awaken = nil, source = (patch and patch.source) or "Auto" }; t.rosterIndex[key] = entry end
		if type(patch) == "table" then
			if type(patch.label) == "string" and trim(patch.label) ~= "" then entry.label = string.upper(trim(patch.label)) end
			if type(patch.title) == "string" and trim(patch.title) ~= "" then entry.title = trim(patch.title) end
			if type(patch.awaken) == "string" and trim(patch.awaken) ~= "" then entry.awaken = trim(patch.awaken) end
			if patch.source then entry.source = patch.source end
		end
		return key
	end

	local function resolveSlug(slug: any): (string, string?)
		if not slug or trim(slug) == "" then return "--", nil end
		local key = registerMythic(slug, { source = "Runtime" })
		if not key then return "--", nil end
		local entry = t.rosterIndex[key]
		if entry then
			local meta = {}
			if entry.awaken then table.insert(meta, "Awakens: " .. tostring(entry.awaken)) end
			if entry.title then table.insert(meta, tostring(entry.title)) end
			return entry.label or prettifySlug(key), (#meta > 0 and table.concat(meta, " • ") or nil)
		end
		return prettifySlug(key), nil
	end

	local function isCurrencyName(name: any): boolean
		local n = string.lower(tostring(name or ""))
		return string.find(n, "gem", 1, true) ~= nil or string.find(n, "diamond", 1, true) ~= nil
	end

	local function detectGemSource(): any
		local ls = HUB.lp:FindFirstChild("leaderstats")
		if ls then for _, v in ipairs(ls:GetChildren()) do if (v:IsA("IntValue") or v:IsA("NumberValue")) and isCurrencyName(v.Name) then return { kind = "value", obj = v } end end end
		for k, v in pairs(HUB.lp:GetAttributes()) do if type(v) == "number" and isCurrencyName(k) then return { kind = "attr", obj = HUB.lp, attr = k } end end
		for _, desc in ipairs(HUB.lp:GetDescendants()) do if (desc:IsA("IntValue") or desc:IsA("NumberValue")) and isCurrencyName(desc.Name) then return { kind = "value", obj = desc } end end
		return nil
	end

	local function getPlayerGems(): number?
		if not st.cachedGemSource then st.cachedGemSource = detectGemSource() end
		local src = st.cachedGemSource
		if not src then return nil end
		if src.kind == "value" and src.obj.Parent then return src.obj.Value end
		if src.kind == "attr" then return src.obj:GetAttribute(src.attr) end
		st.cachedGemSource = nil; return nil
	end

	local function extractModuleRoster(mod: Instance, populateKeys: boolean)
		if not mod or not mod:IsA("ModuleScript") or type(require) ~= "function" then return end
		local ok, data = pcall(require, mod)
		if ok and type(data) == "table" then
			if populateKeys and type(data.Keys) == "table" and #data.Keys > 0 then
				table.clear(t.rosterKeys)
				for i, slug in ipairs(data.Keys) do if type(slug) == "string" then local k = registerMythic(slug, { source = mod.Name .. ".Keys" }); if k then t.rosterKeys[i] = k end end end
			end
			if type(data.Chars) == "table" then
				for slug, info in pairs(data.Chars) do
					local key = string.lower(tostring(slug)); t.rosterChars[key] = info
					local patch = { source = mod.Name .. ".Chars" }
					if type(info) == "table" then patch.label = info.DisplayName or info.Name or info.Title; patch.title = info.Tag or info.SubTitle or info.Role; patch.awaken = info.AwakensInto or info.EvoName or info.AwakenedName end
					registerMythic(key, patch)
				end
			end
		end
	end

	local function scheduleIndexResync()
		if indexSyncScheduled or st.unmounted then return end
		indexSyncScheduled = true
		task.delay(0.3, function() indexSyncScheduled = false; if not st.unmounted and HUB.fns.syncTracker then HUB.fns.syncTracker() end end)
	end

	local function discoverRoster(forceRebuild: boolean)
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		if shared then for i, modName in ipairs(SHARED_ROSTER_MODULES) do local mod = shared:FindFirstChild(modName); if mod then extractModuleRoster(mod, i == 1) end end end
		local pg = HUB.lp:FindFirstChild("PlayerGui"); local rb = pg and pg:FindFirstChild("RollBrawl"); local hud = rb and rb:FindFirstChild("HUD")
		local panel = hud and hud:FindFirstChild("Roll") and hud.Roll:FindFirstChild("panel"); local indexPage = panel and panel:FindFirstChild("IndexPage")
		local indexList = indexPage and indexPage:FindFirstChild("IndexBody") and indexPage.IndexBody:FindFirstChild("IndexList")
		if indexPage and indexPage:IsA("GuiObject") and not indexPageWatched then
			indexPageWatched = true
			trackConn(indexPage:GetPropertyChangedSignal("Visible"):Connect(function() if indexPage.Visible then scheduleIndexResync() end end))
		end
		if indexList then
			for _, card in ipairs(indexList:GetChildren()) do
				if card:IsA("GuiObject") then
					local slug = string.match(card.Name, "^IndexCard_(.+)$")
					if slug then local lbl = card:FindFirstChild("Label") or card:FindFirstChildWhichIsA("TextLabel", true); registerMythic(string.lower(slug), { label = (lbl and lbl:IsA("TextLabel") and lbl.Text ~= "" and lbl.Text or nil), source = "IndexList" }) end
				end
			end
		end
		local afterCount = 0; for _ in pairs(t.rosterIndex) do afterCount += 1 end
		if (forceRebuild or afterCount ~= st.lastRosterTotal) and HUB.fns.rebuildWatchlistRows then st.lastRosterTotal = afterCount; HUB.fns.rebuildWatchlistRows() end
	end

	local function getCycleOffset(currentSlug: string?, targetSlug: string?): number?
		local tgtKey = string.lower(trim(targetSlug)); if tgtKey == "" then return nil end
		local curKey = string.lower(trim(currentSlug))
		if #t.rosterKeys > 0 then
			local curIdx, tgtIdx = nil :: number?, nil :: number?
			for i, slug in ipairs(t.rosterKeys) do if curKey ~= "" and slug == curKey then curIdx = i end; if slug == tgtKey then tgtIdx = i end end
			if curIdx and tgtIdx then return tgtIdx > curIdx and (tgtIdx - curIdx) or math.max(1, (#t.rosterKeys - curIdx) + tgtIdx) end
			if tgtIdx then return math.max(1, tgtIdx) end
		end
		return nil
	end

	local function getCandidatePool(currentSlug: any, nextSlug: any, maxItems: number): { string }
		local out = {}; local curKey = currentSlug and string.lower(trim(currentSlug)) or ""; local nxtKey = nextSlug and string.lower(trim(nextSlug)) or ""
		if #t.rosterKeys > 0 then
			local startIdx = 1; for i, slug in ipairs(t.rosterKeys) do if slug == curKey then startIdx = (i % #t.rosterKeys) + 1; break end end
			for offset = 0, #t.rosterKeys - 1 do
				local slug = t.rosterKeys[((startIdx + offset - 1) % #t.rosterKeys) + 1]
				if slug ~= curKey and slug ~= nxtKey then table.insert(out, slug); if #out >= maxItems then return out end end
			end
		end
		if #out == 0 then
			local extras = {}; for k in pairs(t.rosterIndex) do if k ~= curKey and k ~= nxtKey then table.insert(extras, k) end end
			table.sort(extras); for i = 1, math.min(maxItems, #extras) do table.insert(out, extras[i]) end
		end
		return out
	end

	local function formatRemaining(endEpoch: any): (string, number)
		if type(endEpoch) ~= "number" or endEpoch <= 0 then return "--:--", 0 end
		local rem = endEpoch - nowEpoch(); if rem <= 0 then return "Rotating...", 0 end
		local d = math.floor(rem / 86400); local h = math.floor((rem % 86400) / 3600); local m = math.floor((rem % 3600) / 60); local s = math.floor(rem % 60)
		if d > 0 then return string.format("%dd %02dh %02dm", d, h, m), rem end
		if h > 0 then return string.format("%d:%02d:%02d", h, m, s), rem end
		return string.format("%02d:%02d", m, s), rem
	end

	local function formatAge(startEpoch: any): string
		if type(startEpoch) ~= "number" or startEpoch <= 0 then return "--" end
		local age = math.max(0, nowEpoch() - startEpoch); local d = math.floor(age / 86400); local h = math.floor((age % 86400) / 3600)
		return d > 0 and string.format("%dd %dh ago", d, h) or string.format("%dh ago", h)
	end

	function HUB.fns.rebuildWatchlistRows()
		if not ui.checklistScroll then return end
		for _, child in ipairs(ui.checklistScroll:GetChildren()) do if child:IsA("Frame") then child:Destroy() end end
		table.clear(t.watchlistRows)
		local seen, list = {}, {}
		for _, k in ipairs(t.rosterKeys) do if not seen[k] then seen[k] = true; table.insert(list, k) end end
		local extras = {}; for k in pairs(t.rosterIndex) do if not seen[k] then table.insert(extras, k) end end
		table.sort(extras); for _, k in ipairs(extras) do table.insert(list, k) end
		table.sort(list, function(a, b)
			local pa, pb = t.rowPriorityMap[a], t.rowPriorityMap[b]; local ra, rb = pa and pa.rank or 999, pb and pb.rank or 999
			if ra ~= rb then return ra < rb end
			local wa, wb = t.watchedSlugs[a] and 0 or 1, t.watchedSlugs[b] and 0 or 1
			if wa ~= wb then return wa < wb end
			return ((t.rosterIndex[a] and t.rosterIndex[a].label) or a) < ((t.rosterIndex[b] and t.rosterIndex[b].label) or b)
		end)
		local filterTerm = string.lower(trim(ui.filterBox.Text)); local selectedCount = 0
		for _, isOn in pairs(t.watchedSlugs) do if isOn then selectedCount += 1 end end
		ui.rosterCountLbl.Text = string.format("Auto-discovered: %d mythics | Selected: %d (Cycle-prioritized)", #list, selectedCount)
		local rowIdx = 0
		for _, slug in ipairs(list) do
			local entry = t.rosterIndex[slug]; local labelText = (entry and entry.label) or prettifySlug(slug); local srcText = (entry and entry.source) or "Auto"
			if filterTerm == "" or string.find(string.lower(labelText), filterTerm, 1, true) or string.find(slug, filterTerm, 1, true) then
				rowIdx += 1; local prio = t.rowPriorityMap[slug]; local isCyclePriority = prio and prio.rank < 999
				local row = Instance.new("Frame"); row.Size = UDim2.new(1, -8, 0, 42); row.LayoutOrder = rowIdx; row.BackgroundColor3 = isCyclePriority and Color3.fromRGB(40, 20, 28) or THEME.Surface; row.Parent = ui.checklistScroll; corner(row, 8); stroke(row, isCyclePriority and 1.1 or 0.9, nil, isCyclePriority and THEME.Border or THEME.BorderDark)
				local isWatched = t.watchedSlugs[slug] == true
				local checkBtn = Instance.new("TextButton"); checkBtn.Size = UDim2.new(0.72, -10, 0, 22); checkBtn.Position = UDim2.fromOffset(10, 3); checkBtn.BackgroundTransparency = 1; checkBtn.Font = Enum.Font.GothamBold; checkBtn.TextSize = 12; checkBtn.TextXAlignment = Enum.TextXAlignment.Left; checkBtn.TextColor3 = isWatched and THEME.Ok or THEME.Text; checkBtn.Text = (isWatched and "[ON]  " or "[OFF] ") .. labelText; checkBtn.ZIndex = 2; checkBtn.Parent = row
				local srcLbl = Instance.new("TextLabel"); srcLbl.Size = UDim2.new(0.72, -10, 0, 14); srcLbl.Position = UDim2.fromOffset(10, 24); srcLbl.BackgroundTransparency = 1; srcLbl.Font = Enum.Font.GothamMedium; srcLbl.TextSize = 9; srcLbl.TextXAlignment = Enum.TextXAlignment.Left; srcLbl.TextColor3 = THEME.Muted; srcLbl.Text = "Source: " .. srcText .. "  •  slug: " .. slug; srcLbl.ZIndex = 2; srcLbl.Parent = row
				local badge = Instance.new("TextLabel"); badge.Size = UDim2.new(0.28, -12, 1, 0); badge.Position = UDim2.new(0.72, 0, 0, 0); badge.BackgroundTransparency = 1; badge.Font = Enum.Font.GothamBold; badge.TextSize = 11; badge.TextXAlignment = Enum.TextXAlignment.Right; badge.TextColor3 = prio and prio.badgeColor or THEME.Muted; badge.Text = prio and prio.badgeText or "IDLE"; badge.ZIndex = 3; badge.Parent = row
				trackConn(checkBtn.MouseButton1Click:Connect(function() t.watchedSlugs[slug] = (not (t.watchedSlugs[slug] == true)) or nil; if HUB.fns.rebuildWatchlistRows then HUB.fns.rebuildWatchlistRows() end; if HUB.fns.syncTracker then HUB.fns.syncTracker() end end))
				t.watchlistRows[slug] = { frame = row, checkBtn = checkBtn, badge = badge }
			end
		end
	end

	function HUB.fns.refreshCharts()
		local r = t.rarityCounts; local maxR = math.max(1, r[5], r[6], r.evo, math.floor(st.totalRefundGems / 100))
		local ratios = { ["5★"] = r[5] / maxR, ["6★"] = r[6] / maxR, ["EVO"] = r.evo / maxR, ["REF"] = (st.totalRefundGems / 100) / maxR }
		local counts = { ["5★"] = r[5], ["6★"] = r[6], ["EVO"] = r.evo, ["REF"] = "+" .. formatCommas(st.totalRefundGems) }
		for k, fl in pairs(t.bannerBarFills) do tween(fl, TweenInfo.new(0.28, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(math.clamp(ratios[k] or 0, 0.03, 1), 1) }, "bar_" .. k); t.bannerBarLabels[k].Text = tostring(counts[k]) end
		local maxSpark = 1; for _, v in ipairs(t.batchSparkHistory) do if v > maxSpark then maxSpark = v end end
		for i = 1, 14 do local val = t.batchSparkHistory[#t.batchSparkHistory - 14 + i] or 0; local h = math.clamp(val / maxSpark, 0.08, 1); tween(t.bannerSparkBars[i], TweenInfo.new(0.22), { Size = UDim2.new(1 / 14, -2, h, 0), Position = UDim2.new((i - 1) / 14, 1, 1 - h, 0) }, "sp_" .. i) end
		local eff = st.grossCostEstimate > 0 and math.floor((st.totalRefundGems / st.grossCostEstimate) * 100) or 0
		local rttStr = st.avgLatencyMs > 0 and string.format("%dms", math.floor(st.avgLatencyMs)) or "--ms"
		ui.bannerEffLbl.Text = string.format("Refund Eff: %d%%  •  Units: %d  •  New: %d  •  RTT: %s", eff, st.unitsPulledCount, r.newUnits, rttStr)
	end

	function HUB.fns.refreshSummonUi()
		for mult, info in pairs(t.multButtons) do
			local active = (mult == st.selectedMultiplier)
			tween(info.btn, TweenInfo.new(0.16), { BackgroundColor3 = active and Color3.fromRGB(58, 14, 24) or THEME.Surface }, "multBg")
			tween(info.stroke, TweenInfo.new(0.16), { Color = active and THEME.Border or THEME.BorderDark }, "multSt")
		end
		local pm = PACING_MODES[st.pacingIdx]; ui.pacingBtn.Text = string.format("PACING: %s (%.2fs)", pm.name, st.effectiveDelay)
		ui.latencyLbl.Text = st.avgLatencyMs > 0 and string.format("RTT: %dms", math.floor(st.avgLatencyMs)) or "RTT: --ms"
		local isWatchedLive = st.currentLiveSlug and (t.watchedSlugs[st.currentLiveSlug] == true)
		if st.autoSummonPausedByHit then ui.gateStatusLbl.Text = "GATE: PAUSED — WATCHED TARGET PULLED (" .. st.currentLiveLabel .. ")"; ui.gateStatusLbl.TextColor3 = THEME.Ok; ui.bannerSummonPill.Text = "SUMMON: HIT PAUSED"; ui.bannerSummonPill.TextColor3 = THEME.Ok
		elseif st.autoSummonEnabled and isWatchedLive then ui.gateStatusLbl.Text = "GATE: ARMED & ROLLING — " .. st.currentLiveLabel .. " IS LIVE"; ui.gateStatusLbl.TextColor3 = THEME.Ok; ui.bannerSummonPill.Text = string.format("SUMMON: LIVE %dx", st.selectedMultiplier); ui.bannerSummonPill.TextColor3 = THEME.Ok
		elseif st.autoSummonEnabled then ui.gateStatusLbl.Text = "GATE: ARMED (WAITING FOR WATCHED LIVE MYTHIC)"; ui.gateStatusLbl.TextColor3 = THEME.Queue; ui.bannerSummonPill.Text = string.format("SUMMON: ARMED %dx", st.selectedMultiplier); ui.bannerSummonPill.TextColor3 = THEME.Queue
		else ui.gateStatusLbl.Text = "GATE: STANDBY (TOGGLE AUTO-SUMMON TO ARM)"; ui.gateStatusLbl.TextColor3 = THEME.Muted; ui.bannerSummonPill.Text = "SUMMON: IDLE"; ui.bannerSummonPill.TextColor3 = THEME.Muted end
		ui.toggleSummonBtn.Text = st.autoSummonEnabled and "AUTO-SUMMON: ON" or "AUTO-SUMMON: OFF"; ui.toggleSummonBtn.BackgroundColor3 = st.autoSummonEnabled and Color3.fromRGB(58, 14, 24) or THEME.Surface; ui.toggleSummonStroke.Color = st.autoSummonEnabled and THEME.Border or THEME.BorderDark
		ui.pullsVal.Text = tostring(st.pullsSentCount); ui.skipsVal.Text = tostring(st.previewsDismissedCount); ui.lastRollVal.Text = st.lastRollSummary
	end

	local function resolveConfigInput(): string return sanitizeConfigName((ui.cfgNameBox.Text ~= "" and ui.cfgNameBox.Text) or st.selectedConfigName or "") end
	local function getAutoloadName(): string?
		if not HUB.api.hasFileApi then return nil end
		local ok, data = pcall(function() return safeIsFile(HUB.paths.autoloadFile) and trim(EXEC_ENV.readfile(HUB.paths.autoloadFile)) or nil end)
		return (ok and data and data ~= "") and data or nil
	end
	local function listSavedConfigs(): { string }
		if not HUB.api.hasFileApi or not HUB.api.hasListFiles then return {} end
		ensureGameFolders(); local out = {}; local ok, files = pcall(EXEC_ENV.listfiles, HUB.paths.configsDir)
		if ok and type(files) == "table" then for _, path in ipairs(files) do local name = string.match(path, "([^/\\]+)%.json$"); if name then table.insert(out, name) end end end
		table.sort(out); return out
	end

	local function serializeState(): string
		local watched = {}; for slug, on in pairs(t.watchedSlugs) do if on then table.insert(watched, slug) end end; table.sort(watched)
		return HttpService:JSONEncode({
			game = GAME_NAME, version = "1.3.6.4", watched = watched,
			autoExecEnabled = st.autoExecEnabled, alertNextEnabled = st.alertNextEnabled, alertLiveEnabled = st.alertLiveEnabled,
			soundMuted = st.soundMuted, soundVolume = st.soundVolume, alertSoundId = st.alertSoundId, pulseEnabled = st.pulseEnabled,
			preferAttributes = st.preferAttributes, pauseWhenMinimized = st.pauseWhenMinimized, selectedTierIdx = st.selectedTierIdx,
			toggleKey = st.toggleKey.Name, autoSummonEnabled = st.autoSummonEnabled, selectedMultiplier = st.selectedMultiplier,
			gemReserveFloor = st.gemReserveFloor, pacingIdx = st.pacingIdx, autoSkipPreviews = st.autoSkipPreviews,
			pauseOnTargetHit = st.pauseOnTargetHit, stopOnNewUnit = st.stopOnNewUnit, autoYieldStory = st.autoYieldStory,
			storyDiff = st.storyDiff, storyStageNum = st.storyStageNum, raidDiffIdx = st.raidDiffIdx, raidId = normalizeHardcodedRaidId(st.raidId), raidCreateFormat = "HARDCODED",
			eventRaidDiff = normalizeEventDiff(st.eventRaidDiff), eventTag = st.eventTag, eventBossId = st.eventBossId, eventReplayMode = st.eventReplayMode,
			bossRushId = st.bossRushId, bossRushAllowAutoLeave = st.bossRushAllowAutoLeave, infiniteRestartWave = st.infiniteRestartWave,
			stageWorld = st.stageWorld, stageChapter = st.stageChapter, stageIndex = st.stageIndex, elemBossIdx = st.elemBossIdx, arenaAllowQueue = st.arenaAllowQueue,
		})
	end

	local function applyLoadedState(data: any)
		if type(data) ~= "table" then return end
		table.clear(t.watchedSlugs)
		if type(data.watched) == "table" then for _, slug in ipairs(data.watched) do if type(slug) == "string" then t.watchedSlugs[string.lower(slug)] = true end end end
		if type(data.autoExecEnabled) == "boolean" then st.autoExecEnabled = data.autoExecEnabled; ui.setAutoExecVisual(st.autoExecEnabled); if st.autoExecEnabled then syncGameLoader(false) end end
		if type(data.alertNextEnabled) == "boolean" then st.alertNextEnabled = data.alertNextEnabled; ui.setAlertNextVisual(st.alertNextEnabled) end
		if type(data.alertLiveEnabled) == "boolean" then st.alertLiveEnabled = data.alertLiveEnabled; ui.setAlertLiveVisual(st.alertLiveEnabled) end
		if type(data.soundMuted) == "boolean" then st.soundMuted = data.soundMuted; ui.setMuteVisual(st.soundMuted); if st.soundMuted and HUB.fns.stopAlertSound then HUB.fns.stopAlertSound() end end
		if type(data.soundVolume) == "number" then st.soundVolume = math.clamp(data.soundVolume, 0, 1); ui.alertSound.Volume = st.soundVolume; ui.hitChime.Volume = st.soundVolume; ui.volBtn.Text = string.format("ALERT VOLUME: %d%% (CLICK TO CYCLE)", math.floor(st.soundVolume * 100)) end
		if type(data.alertSoundId) == "string" then st.alertSoundId = normalizeSoundId(data.alertSoundId); ui.soundBox.Text = st.alertSoundId; ui.alertSound.SoundId = st.alertSoundId; ui.hitChime.SoundId = st.alertSoundId end
		if type(data.pulseEnabled) == "boolean" then st.pulseEnabled = data.pulseEnabled; ui.setPulseVisual(st.pulseEnabled) end
		if type(data.preferAttributes) == "boolean" then st.preferAttributes = data.preferAttributes; ui.setPreferAttrVisual(st.preferAttributes) end
		if type(data.pauseWhenMinimized) == "boolean" then st.pauseWhenMinimized = data.pauseWhenMinimized; ui.setPauseMinVisual(st.pauseWhenMinimized) end
		if type(data.selectedTierIdx) == "number" and PITY_TIERS[data.selectedTierIdx] then st.selectedTierIdx = data.selectedTierIdx; ui.tierBtn.Text = PITY_TIERS[st.selectedTierIdx].label end
		if type(data.toggleKey) == "string" and Enum.KeyCode[data.toggleKey] then st.toggleKey = Enum.KeyCode[data.toggleKey]; ui.keyBindBtn.Text = st.toggleKey.Name end
		if type(data.autoSummonEnabled) == "boolean" then st.autoSummonEnabled = data.autoSummonEnabled end
		if type(data.selectedMultiplier) == "number" then for _, m in ipairs(SUMMON_MULTIPLIERS) do if m == data.selectedMultiplier then st.selectedMultiplier = m; break end end end
		if type(data.gemReserveFloor) == "number" then st.gemReserveFloor = math.max(0, math.floor(data.gemReserveFloor)); ui.floorBox.Text = tostring(st.gemReserveFloor) end
		if type(data.pacingIdx) == "number" and PACING_MODES[data.pacingIdx] then st.pacingIdx = data.pacingIdx; st.summonCooldown = PACING_MODES[st.pacingIdx].base; st.effectiveDelay = st.summonCooldown end
		if type(data.autoSkipPreviews) == "boolean" then st.autoSkipPreviews = data.autoSkipPreviews; ui.setAutoSkipVisual(st.autoSkipPreviews) end
		if type(data.pauseOnTargetHit) == "boolean" then st.pauseOnTargetHit = data.pauseOnTargetHit; ui.setPauseOnHitVisual(st.pauseOnTargetHit) end
		if type(data.stopOnNewUnit) == "boolean" then st.stopOnNewUnit = data.stopOnNewUnit; ui.setStopOnNewVisual(st.stopOnNewUnit) end
		if type(data.autoYieldStory) == "boolean" then st.autoYieldStory = data.autoYieldStory end
		if type(data.storyDiff) == "string" then st.storyDiff = data.storyDiff end
		if type(data.storyStageNum) == "number" then st.storyStageNum = math.max(1, math.floor(data.storyStageNum)) end
		if type(data.raidDiffIdx) == "number" then st.raidDiffIdx = math.clamp(math.floor(data.raidDiffIdx), 1, #RAID_DIFF_TIERS) end
		if type(data.raidId) == "string" and data.raidId ~= "" then st.raidId = normalizeHardcodedRaidId(data.raidId) end
		st.raidCreateFormat = "HARDCODED"
		if type(data.eventRaidDiff) == "string" then st.eventRaidDiff = normalizeEventDiff(data.eventRaidDiff) end
		if type(data.eventTag) == "string" and data.eventTag ~= "" then st.eventTag = data.eventTag end
		if type(data.eventBossId) == "string" and data.eventBossId ~= "" then st.eventBossId = string.lower(trim(data.eventBossId)) end
		if type(data.eventReplayMode) == "string" then
			local rm = string.upper(trim(data.eventReplayMode))
			if rm == "UI_FIRST" or rm == "REMOTE_ONLY" or rm == "BACK_RESET" then
				st.eventReplayMode = rm
			end
		end
		st.eventRaidEnded = false
		if type(data.bossRushId) == "string" and data.bossRushId ~= "" then st.bossRushId = data.bossRushId end
		if type(data.bossRushAllowAutoLeave) == "boolean" then st.bossRushAllowAutoLeave = data.bossRushAllowAutoLeave end
		if type(data.infiniteRestartWave) == "number" then st.infiniteRestartWave = math.max(0, math.floor(data.infiniteRestartWave)) end
		if type(data.elemBossIdx) == "number" and ELEM_BOSS_PRESETS[data.elemBossIdx] then st.elemBossIdx = data.elemBossIdx end
		if type(data.stageWorld) == "number" then st.stageWorld = math.max(1, math.floor(data.stageWorld)) end
		if type(data.stageChapter) == "number" then st.stageChapter = math.max(1, math.floor(data.stageChapter)) end
		if type(data.stageIndex) == "number" then st.stageIndex = math.max(1, math.floor(data.stageIndex)) end
		if type(data.arenaAllowQueue) == "boolean" then st.arenaAllowQueue = data.arenaAllowQueue end

		if ui.stageBox then ui.stageBox.Text = string.format("%d-%d-%d", st.stageWorld, st.stageChapter, st.stageIndex) end
		if ui.waveBox then ui.waveBox.Text = "RESTART WAVE: " .. tostring(st.infiniteRestartWave) end
		if t.playCards.AutoStory and t.playCards.AutoStory.picker then t.playCards.AutoStory.picker.Text = "DIFF: " .. st.storyDiff end
		if t.playCards.EventRaid and t.playCards.EventRaid.picker then t.playCards.EventRaid.picker.Text = "DIFF: " .. st.eventRaidDiff end
		if t.playCards.ElemRush and t.playCards.ElemRush.picker then t.playCards.ElemRush.picker.Text = "BOSS: " .. (ELEM_BOSS_PRESETS[st.elemBossIdx] or "IFRIT") end

		savePlayCache()
		if HUB.fns.rebuildWatchlistRows then HUB.fns.rebuildWatchlistRows() end
		if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end
		if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
		if HUB.fns.syncTracker then HUB.fns.syncTracker() end
	end

	function HUB.fns.refreshConfigList()
		for _, c in ipairs(ui.cfgListScroll:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
		st.autoloadConfigName = getAutoloadName(); local names = listSavedConfigs()
		if #names == 0 then
			local empty = Instance.new("TextButton"); empty.Size = UDim2.new(1, -6, 0, 26); empty.BackgroundTransparency = 1; empty.Font = Enum.Font.GothamMedium; empty.TextSize = 11; empty.TextColor3 = THEME.Muted
			empty.Text = HUB.api.hasFileApi and "No saved configs in this game folder yet." or "Executor does not support file saving."; empty.AutoButtonColor = false; empty.Parent = ui.cfgListScroll; return
		end
		for _, name in ipairs(names) do
			local isSelected = (name == st.selectedConfigName); local isAuto = (name == st.autoloadConfigName)
			local row = Instance.new("TextButton"); row.Size = UDim2.new(1, -6, 0, 26); row.BackgroundColor3 = isSelected and Color3.fromRGB(58, 14, 24) or THEME.Card; row.Font = Enum.Font.GothamBold; row.TextSize = 11; row.TextXAlignment = Enum.TextXAlignment.Left; row.TextColor3 = isSelected and THEME.Text or THEME.Muted
			row.Text = string.format("  %s%s", name, isAuto and "   [AUTO]" or ""); row.Parent = ui.cfgListScroll; corner(row, 6); stroke(row, 1, nil, isAuto and THEME.Queue or (isSelected and THEME.Border or THEME.BorderDark))
			trackConn(row.MouseButton1Click:Connect(function() st.selectedConfigName = name; ui.cfgNameBox.Text = name; if HUB.fns.refreshConfigList then HUB.fns.refreshConfigList() end end))
		end
	end

	local function writeConfig(name: string)
		local ok = writeFileSafe(HUB.paths.configsDir .. "/" .. name .. ".json", serializeState())
		if ok then st.selectedConfigName = name; writeRuntimeMeta(); ui.statusBar.Text = "Saved config: " .. name; if HUB.fns.refreshConfigList then HUB.fns.refreshConfigList() end else ui.statusBar.Text = "Failed to write config file" end
	end

	local function isSummonPreviewButton(inst: Instance): boolean
		if not inst or not inst:IsA("TextButton") then return false end
		local hasTap = false; local hasCard = inst:FindFirstChild("card") ~= nil
		for _, desc in ipairs(inst:GetDescendants()) do
			if desc:IsA("TextLabel") then
				local up = string.upper(tostring(desc.Text or ""))
				if string.find(up, "TAP TO CONTINUE", 1, true) then hasTap = true end
				if st.currentLiveSlug and t.watchedSlugs[st.currentLiveSlug] then
					local lblU = string.upper(tostring(st.currentLiveLabel or "")); local slgU = string.upper(tostring(st.currentLiveSlug or ""))
					if (lblU ~= "" and string.find(up, lblU, 1, true)) or (slgU ~= "" and string.find(up, slgU, 1, true)) then
						local hitKey = tostring(st.currentLiveSlug) .. ":" .. tostring(st.pullsSentCount)
						if not t.alertedHitKeys[hitKey] then
							t.alertedHitKeys[hitKey] = true
							if HUB.fns.showTargetPullBanner then HUB.fns.showTargetPullBanner(st.currentLiveLabel, "Preview Match", "WATCHED MYTHIC") end
							if st.pauseOnTargetHit then st.autoSummonPausedByHit = true; st.autoSummonEnabled = false; if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end end
						end
					end
				end
			end
		end
		return hasTap or hasCard
	end

	local function tryDismissPreview(btn: TextButton)
		if not st.autoSkipPreviews or st.unmounted or not isSummonPreviewButton(btn) then return end
		local fired = false
		if type(EXEC_ENV.firesignal) == "function" then
			pcall(function() if btn.MouseButton1Click then EXEC_ENV.firesignal(btn.MouseButton1Click); fired = true end end)
			if not fired then pcall(function() if btn.Activated then EXEC_ENV.firesignal(btn.Activated); fired = true end end) end
		end
		if not fired then pcall(function() btn.Visible = false end) end
		st.previewsDismissedCount += 1; if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end
	end

	local function pushFeedLine(line: string)
		table.insert(t.sessionLogEntries, 1, line); while #t.sessionLogEntries > 25 do table.remove(t.sessionLogEntries) end; ui.feedLbl.Text = table.concat(t.sessionLogEntries, "\n")
	end

	function HUB.fns.runSummonBatch()
		if st.summonBusy or st.unmounted or not st.autoSummonEnabled or st.autoSummonPausedByHit then return end
		if not st.currentLiveSlug or not t.watchedSlugs[st.currentLiveSlug] then return end
		local gems = getPlayerGems()
		if type(gems) == "number" and gems < st.gemReserveFloor then st.autoSummonEnabled = false; flushSummonLog(); if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end; ui.statusBar.Text = "Auto-Summon paused: Gems below floor (" .. formatCommas(st.gemReserveFloor) .. ")"; return end
		local remotes = ReplicatedStorage:FindFirstChild("Remotes"); local rollRemote = remotes and remotes:FindFirstChild("Roll")
		if not rollRemote or not rollRemote:IsA("RemoteFunction") then return end
		st.summonBusy = true; local slugToRoll = st.currentLiveSlug; local amountToRoll = st.selectedMultiplier
		local args = { [1] = amountToRoll, [4] = slugToRoll, [5] = "normal" }
		local t0 = os.clock(); local ok, result = pcall(function() return rollRemote:InvokeServer(unpackFn(args, 1, 5)) end)
		local rttMs = (os.clock() - t0) * 1000; st.avgLatencyMs = (st.avgLatencyMs == 0) and rttMs or (st.avgLatencyMs * 0.7 + rttMs * 0.3)
		st.pullsSentCount += 1; local tierCost = (amountToRoll == 50 and 5000) or (amountToRoll == 10 and 1000) or 100; st.grossCostEstimate += tierCost
		if ok and (type(result) ~= "table" or result.ok ~= false) then
			st.consecutiveErrors = 0
			local entries = (type(result) == "table" and type(result.results) == "table") and result.results or (type(result) == "table" and result or {})
			local batchRefund, batchUnits = 0, 0; local hitTag, hitLabel = nil :: string?, nil :: string?
			for _, item in ipairs(entries) do
				local key = ""
				if type(item) == "table" then
					batchUnits += 1; st.unitsPulledCount += 1; key = string.lower(trim(tostring(item.key or item.Slug or item.Name or item.Id or "")))
					local refund = tonumber(item.refund) or 0; if refund > 0 then batchRefund += refund; st.totalRefundGems += refund end
					local stars = tonumber(item.stars) or 0; if stars >= 6 then t.rarityCounts[6] += 1 elseif stars == 5 then t.rarityCounts[5] += 1 end
					if item.evo == true then t.rarityCounts.evo += 1 end; if item.new == true then t.rarityCounts.newUnits += 1 end
					if key ~= "" and t.watchedSlugs[key] and not hitLabel then hitTag = "WATCHED"; hitLabel = resolveSlug(key)
					elseif item.new == true and st.stopOnNewUnit and not hitLabel then hitTag = "NEW UNIT"; hitLabel = resolveSlug(key ~= "" and key or slugToRoll)
					elseif stars >= st.minStarStop and not hitLabel then hitTag = tostring(stars) .. "★ HIT"; hitLabel = resolveSlug(key ~= "" and key or slugToRoll) end
				else
					key = string.lower(trim(tostring(item or ""))); if key ~= "" and t.watchedSlugs[key] and not hitLabel then hitTag = "WATCHED"; hitLabel = resolveSlug(key) end
				end
			end
			table.insert(t.batchSparkHistory, math.max(0, tierCost - batchRefund))
			st.lastRollSummary = batchRefund > 0 and string.format("%dx %s (-%d ref)", amountToRoll, string.upper(slugToRoll), batchRefund) or string.format("%dx %s (OK)", amountToRoll, string.upper(slugToRoll))
			pushFeedLine(string.format("[%s] %dx %s | u:%d | ref:+%d", os.date("%H:%M:%S"), amountToRoll, slugToRoll, batchUnits, batchRefund))
			if hitLabel then
				local hk = tostring(hitTag) .. ":" .. tostring(hitLabel) .. ":" .. tostring(st.pullsSentCount)
				if not t.alertedHitKeys[hk] then t.alertedHitKeys[hk] = true; if HUB.fns.showTargetPullBanner then HUB.fns.showTargetPullBanner(hitLabel, "Batch #" .. st.pullsSentCount, hitTag) end; if st.pauseOnTargetHit then st.autoSummonPausedByHit = true; st.autoSummonEnabled = false; flushSummonLog() end end
			end
			local pm = PACING_MODES[st.pacingIdx]; st.effectiveDelay = math.clamp(pm.base + math.clamp((st.avgLatencyMs - 250) / 1000, 0, 1.1) + ((math.random() * 2 - 1) * pm.jitter), 0.25, 2.6); st.summonCooldown = st.effectiveDelay
		else
			st.consecutiveErrors += 1; st.lastRollSummary = string.format("%dx %s (ERR %d)", amountToRoll, string.upper(slugToRoll), st.consecutiveErrors)
			pushFeedLine(string.format("[%s] ERR #%d on %dx %s", os.date("%H:%M:%S"), st.consecutiveErrors, amountToRoll, slugToRoll))
			st.effectiveDelay = math.min(3.0, st.effectiveDelay * 1.45); st.summonCooldown = st.effectiveDelay
			if st.consecutiveErrors >= st.maxErrorsBeforeTrip then st.autoSummonEnabled = false; st.autoSummonPausedByHit = true; flushSummonLog(); ui.statusBar.Text = "Circuit breaker tripped after " .. st.consecutiveErrors .. " RPC errors" end
		end
		if HUB.fns.refreshCharts then HUB.fns.refreshCharts() end; if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end; st.summonBusy = false
	end

	local function readUiFallback()
		local pg = HUB.lp:FindFirstChild("PlayerGui"); local rb = pg and pg:FindFirstChild("RollBrawl"); local hud = rb and rb:FindFirstChild("HUD")
		local panel = hud and hud:FindFirstChild("Roll") and hud.Roll:FindFirstChild("panel"); local page = panel and panel:FindFirstChild("FeaturedPage"); local limited = panel and panel:FindFirstChild("LimitedPage")
		local crest = hud and hud:FindFirstChild("Crests") and hud.Crests:FindFirstChild("panel") and hud.Crests.panel:FindFirstChild("PageLayout") and hud.Crests.panel.PageLayout:FindFirstChild("TabPage") and hud.Crests.panel.PageLayout.TabPage:FindFirstChild("card") and hud.Crests.panel.PageLayout.TabPage.card:FindFirstChild("CrestPity")
		local nameLbl = page and page:FindFirstChild("Cover") and page.Cover:FindFirstChild("MythicName"); local nextLbl = page and page:FindFirstChild("NextUp") and page.NextUp:FindFirstChild("NextName")
		local timerLbl = page and page:FindFirstChild("Timer") and page.Timer:FindFirstChild("Left"); local pityLbl = page and page:FindFirstChild("Pity") and page.Pity:FindFirstChild("bar") and page.Pity.bar:FindFirstChild("Label")
		local limPityLbl = limited and limited:FindFirstChild("Pity") and limited.Pity:FindFirstChild("bar") and limited.Pity.bar:FindFirstChild("Label"); local wbLbl = hud and hud:FindFirstChild("WorldBossTimer") and hud.WorldBossTimer:FindFirstChild("Label")
		return { featured = nameLbl and nameLbl.Text or nil, nextUp = nextLbl and nextLbl.Text or nil, timer = timerLbl and timerLbl.Text or nil, pity = pityLbl and pityLbl.Text or nil, limitedPity = limPityLbl and limPityLbl.Text or nil, crestPity = crest and crest.Text or nil, worldBoss = wbLbl and wbLbl.Text or nil }
	end

	local function pushHistory(labelText: string)
		if not ui.histBody then return end
		table.insert(t.rotationHistory, 1, string.format("[%s] %s", os.date("%H:%M:%S"), labelText)); while #t.rotationHistory > 5 do table.remove(t.rotationHistory) end; ui.histBody.Text = table.concat(t.rotationHistory, "\n")
	end

	function HUB.fns.syncTracker()
		if st.unmounted or (st.isMinimized and st.pauseWhenMinimized) then return end
		discoverRoster(false)
		local attrFeatured = ReplicatedStorage:GetAttribute("FeaturedMythic"); local attrNext = ReplicatedStorage:GetAttribute("FeaturedNext"); local attrEnds = ReplicatedStorage:GetAttribute("FeaturedEnds")
		local attrThemed = ReplicatedStorage:GetAttribute("ThemedEnds"); local attrUpdateStart = ReplicatedStorage:GetAttribute("UpdateStart"); local attrPixelmas = HUB.lp:GetAttribute("PixelmasEnd")
		local uiData = readUiFallback()
		local featuredKey = attrFeatured and registerMythic(attrFeatured, { source = "Attr.Featured" }) or nil
		local candidates = getCandidatePool(featuredKey, attrNext, 5)
		local nextKey = attrNext and registerMythic(attrNext, { source = "Attr.Next" }) or candidates[1]
		local usingAttrs = st.preferAttributes and (featuredKey ~= nil or attrEnds ~= nil)
		local featuredLabel, featuredMeta = resolveSlug(featuredKey)
		local featuredText = usingAttrs and featuredLabel or (uiData.featured or "--"); local nextText = usingAttrs and resolveSlug(nextKey) or (uiData.nextUp or "--")
		st.currentLiveSlug = featuredKey; st.currentLiveLabel = featuredText
		local timerText = usingAttrs and (formatRemaining(attrEnds)) or (uiData.timer or "--:--")
		if ui.featuredVal then ui.featuredVal.Text = featuredText end; if ui.metaVal then ui.metaVal.Text = featuredMeta or "Auto-Roster Synced" end
		if ui.nextUpVal then ui.nextUpVal.Text = nextText end; if ui.timerVal then ui.timerVal.Text = timerText end
		local isFeaturedWatched = featuredKey and (t.watchedSlugs[featuredKey] == true); local isNextWatched = nextKey and (t.watchedSlugs[nextKey] == true)
		if ui.watchPill then ui.watchPill.Text = isFeaturedWatched and "WATCH: TRACKED (ALERT ARMED)" or "WATCH: UNTRACKED (CLICK TO JUMP)"; ui.watchPill.TextColor3 = isFeaturedWatched and THEME.Ok or THEME.Muted end
		local glowState = tostring(isFeaturedWatched) .. ":" .. tostring(isNextWatched)
		if glowState ~= st.lastWatchedGlowState then st.lastWatchedGlowState = glowState; tween(ui.liveStroke, TweenInfo.new(0.3), { Color = isFeaturedWatched and THEME.Ok or THEME.Border }, "liveGlow"); tween(ui.nextStroke, TweenInfo.new(0.3), { Color = isNextWatched and THEME.Queue or THEME.BorderDark }, "nextGlow") end
		for i, chipInfo in ipairs(t.queueChips) do
			local cSlug = candidates[i]; chipInfo.slug = cSlug
			if cSlug then local offset = getCycleOffset(featuredKey, cSlug) or i; local isW = t.watchedSlugs[cSlug] == true; chipInfo.btn.Text = string.format("~%dC %s%s", offset, isW and "*" or "", resolveSlug(cSlug)); chipInfo.btn.TextColor3 = isW and THEME.Ok or THEME.Text; chipInfo.stroke.Color = isW and THEME.Ok or THEME.BorderDark
			else chipInfo.btn.Text = string.format("~%dC --", i); chipInfo.btn.TextColor3 = THEME.Muted; chipInfo.stroke.Color = THEME.BorderDark end
		end
		local pityText = uiData.pity or "160 / 5,000"
		if ui.pityVal then ui.pityVal.Text = pityText end; if ui.limPityVal then ui.limPityVal.Text = uiData.limitedPity or "--" end; if ui.crestPityVal then ui.crestPityVal.Text = uiData.crestPity or "--" end
		local cur, maxP = string.match(pityText, "([%d,]+)%s*/%s*([%d,]+)")
		if cur and maxP and ui.pityFill and ui.gemsEstVal then
			local nCur = tonumber((string.gsub(cur, ",", ""))) or 0; local nMax = math.max(1, tonumber((string.gsub(maxP, ",", ""))) or 5000)
			tween(ui.pityFill, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.fromScale(math.clamp(nCur / nMax, 0, 1), 1) }, "pityBar")
			local tier = PITY_TIERS[st.selectedTierIdx]; local pullsLeft = math.ceil(math.max(0, nMax - nCur) / tier.pityPerPull)
			ui.gemsEstVal.Text = string.format("%d pulls (~%s gems)", pullsLeft, formatCommas(pullsLeft * tier.gemsPerPull))
		elseif ui.gemsEstVal then ui.gemsEstVal.Text = "Est. to pity: --" end
		local themedStr = formatRemaining(attrThemed); local pixelStr = formatRemaining(attrPixelmas)
		if ui.themedEndsVal then ui.themedEndsVal.Text = attrThemed and (themedStr == "Rotating..." and "Ended" or themedStr) or "--" end
		if ui.pixelmasVal then ui.pixelmasVal.Text = attrPixelmas and (pixelStr == "Rotating..." and "Ended" or pixelStr) or "--" end
		if ui.patchAgeVal then ui.patchAgeVal.Text = formatAge(attrUpdateStart) end; if ui.worldBossVal then ui.worldBossVal.Text = uiData.worldBoss or "Check HUD" end
		local candSet = {}; for _, cSlug in ipairs(candidates) do candSet[cSlug] = true end
		table.clear(t.rowPriorityMap); local sigParts = {}; local cycleKey = tostring(featuredKey or featuredText) .. ":" .. tostring(attrEnds or 0)
		for slug in pairs(t.rosterIndex) do
			local isWatched = t.watchedSlugs[slug] == true
			if slug == featuredKey then t.rowPriorityMap[slug] = { rank = 1, badgeText = "LIVE", badgeColor = THEME.Ok }; if isWatched and HUB.fns.triggerPersistentAlert then HUB.fns.triggerPersistentAlert("LIVE", resolveSlug(slug), cycleKey) end
			elseif slug == nextKey then t.rowPriorityMap[slug] = { rank = 2, badgeText = "NEXT", badgeColor = THEME.Queue }; if isWatched and HUB.fns.triggerPersistentAlert then HUB.fns.triggerPersistentAlert("NEXT", resolveSlug(slug), cycleKey) end
			elseif candSet[slug] then local offset = getCycleOffset(featuredKey, slug); t.rowPriorityMap[slug] = { rank = 10 + (offset or 9), badgeText = offset and ("~" .. tostring(offset) .. "C") or "POOL", badgeColor = THEME.Text }
			else t.rowPriorityMap[slug] = { rank = 999, badgeText = "IDLE", badgeColor = THEME.Muted } end
			if t.rowPriorityMap[slug].rank < 999 then table.insert(sigParts, slug .. ":" .. tostring(t.rowPriorityMap[slug].rank)) end
		end
		table.sort(sigParts); local newSig = table.concat(sigParts, "|")
		if newSig ~= st.lastPrioritySignature then st.lastPrioritySignature = newSig; if HUB.fns.rebuildWatchlistRows then HUB.fns.rebuildWatchlistRows() end
		else for slug, rowInfo in pairs(t.watchlistRows) do local p = t.rowPriorityMap[slug]; if p then rowInfo.badge.Text = p.badgeText; rowInfo.badge.TextColor3 = p.badgeColor end end end
		if st.lastFeaturedKey and st.lastFeaturedKey ~= featuredText then
			if st.pulseEnabled then tween(ui.mainStroke, TweenInfo.new(0.25), { Color = THEME.Hover }, "mainPulse"); task.delay(0.3, function() if not st.unmounted then tween(ui.mainStroke, TweenInfo.new(0.45), { Color = THEME.Border }, "mainPulse") end end) end
			pushHistory(featuredText)
		elseif not st.lastFeaturedKey then pushHistory(featuredText .. " (Initial)") end
		st.lastFeaturedKey = featuredText
		if HUB.fns.refreshCharts then HUB.fns.refreshCharts() end; if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end; if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
		st.lastSummary = string.format("Featured: %s | Next: %s | In: %s | Pity: %s", featuredText, nextText, timerText, pityText)
		ui.pill.Text = string.format("%s • %s", featuredText, timerText)
		ui.statusBar.Text = string.format("Folder: %s | Raid: %s (HARDCODED) | PlayRuns: %d", HUB.paths.gameDir, prettifyRaidBossId(st.raidId), st.playRunsCount)
	end

	-- Core Events
	trackConn(HUB.lp.OnTeleport:Connect(function(state)
		if state == Enum.TeleportState.Started or state == Enum.TeleportState.RequestedFromServer then
			writeRuntimeMeta()
			flushSummonLog()
			if st.autoExecEnabled then
				queueAutoExec()
			end
		end
	end))
	trackConn(ui.hitDismissBtn.MouseButton1Click:Connect(function()
		if HUB.fns.dismissHitBanner then HUB.fns.dismissHitBanner() end
	end))
	trackConn(ui.dismissAlertBtn.MouseButton1Click:Connect(function()
		if HUB.fns.stopAlertSound then HUB.fns.stopAlertSound() end
		ui.alertOverlay.Visible = false
	end))
	trackConn(ui.confirmYesBtn.MouseButton1Click:Connect(function()
		ui.confirmOverlay.Visible = false
		if st.confirmCallback then
			local cb = st.confirmCallback
			st.confirmCallback = nil
			cb()
		end
	end))
	trackConn(ui.confirmNoBtn.MouseButton1Click:Connect(function()
		ui.confirmOverlay.Visible = false
		st.confirmCallback = nil
	end))
	trackConn(ui.filterBox:GetPropertyChangedSignal("Text"):Connect(function()
		if HUB.fns.rebuildWatchlistRows then HUB.fns.rebuildWatchlistRows() end
	end))
	trackConn(ui.toggleSummonBtn.MouseButton1Click:Connect(function()
		st.autoSummonPausedByHit = false
		st.consecutiveErrors = 0
		st.autoSummonEnabled = not st.autoSummonEnabled
		if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end
	end))
	trackConn(ui.stopSummonBtn.MouseButton1Click:Connect(function()
		st.autoSummonEnabled = false
		st.autoSummonPausedByHit = false
		flushSummonLog()
		if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end
		ui.statusBar.Text = "Auto-Summon stopped & log flushed"
	end))
	trackConn(ui.applyFloorBtn.MouseButton1Click:Connect(function()
		local n = tonumber(string.gsub(trim(ui.floorBox.Text), "[^%d]", ""))
		if n then
			st.gemReserveFloor = math.max(0, math.floor(n))
			ui.floorBox.Text = tostring(st.gemReserveFloor)
			ui.statusBar.Text = "Gem reserve floor set to " .. formatCommas(st.gemReserveFloor)
		end
	end))
	trackConn(ui.pacingBtn.MouseButton1Click:Connect(function()
		st.pacingIdx = (st.pacingIdx % #PACING_MODES) + 1
		st.summonCooldown = PACING_MODES[st.pacingIdx].base
		st.effectiveDelay = st.summonCooldown
		if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end
	end))
	trackConn(ui.flushLogBtn.MouseButton1Click:Connect(function()
		flushSummonLog()
		ui.statusBar.Text = "Flushed log -> " .. HUB.paths.logFile
	end))

	trackConn(ui.saveCfgBtn.MouseButton1Click:Connect(function()
		if not HUB.api.hasFileApi then ui.statusBar.Text = "Executor does not support writefile/readfile"; return end
		local name = resolveConfigInput(); if name == "" then ui.statusBar.Text = "Enter a valid config name first"; return end
		local path = HUB.paths.configsDir .. "/" .. name .. ".json"
		if safeIsFile(path) and HUB.fns.showConfirm then HUB.fns.showConfirm("OVERWRITE CONFIG?", string.format("'%s' already exists in %s. Overwrite it?", name, HUB.paths.configsDir), "OVERWRITE", function() writeConfig(name) end) else writeConfig(name) end
	end))
	trackConn(ui.loadCfgBtn.MouseButton1Click:Connect(function()
		if not HUB.api.hasFileApi then return end
		local name = resolveConfigInput(); if name == "" then ui.statusBar.Text = "Select or type a config name to load"; return end
		local path = HUB.paths.configsDir .. "/" .. name .. ".json"; if not safeIsFile(path) then ui.statusBar.Text = "Config not found: " .. name; return end
		local ok, decoded = pcall(function() return HttpService:JSONDecode(EXEC_ENV.readfile(path)) end)
		if ok and type(decoded) == "table" then st.selectedConfigName = name; applyLoadedState(decoded); ui.statusBar.Text = "Loaded config: " .. name; if HUB.fns.refreshConfigList then HUB.fns.refreshConfigList() end else ui.statusBar.Text = "Failed to decode config: " .. name end
	end))
	trackConn(ui.setAutoBtn.MouseButton1Click:Connect(function()
		if not HUB.api.hasFileApi then return end
		local name = resolveConfigInput(); if name == "" or not safeIsFile(HUB.paths.configsDir .. "/" .. name .. ".json") then ui.statusBar.Text = "Select a saved config first"; return end
		ensureGameFolders(); writeFileSafe(HUB.paths.autoloadFile, name); st.autoloadConfigName = name; writeRuntimeMeta(); ui.statusBar.Text = "Autoload set to: " .. name; if HUB.fns.refreshConfigList then HUB.fns.refreshConfigList() end
	end))
	trackConn(ui.clearAutoBtn.MouseButton1Click:Connect(function()
		if not HUB.api.hasFileApi then return end
		if safeIsFile(HUB.paths.autoloadFile) and HUB.api.hasDelFile then pcall(EXEC_ENV.delfile, HUB.paths.autoloadFile) else writeFileSafe(HUB.paths.autoloadFile, "") end
		st.autoloadConfigName = nil; writeRuntimeMeta(); ui.statusBar.Text = "Autoload cleared"; if HUB.fns.refreshConfigList then HUB.fns.refreshConfigList() end
	end))
	trackConn(ui.delCfgBtn.MouseButton1Click:Connect(function()
		if not HUB.api.hasFileApi or not HUB.api.hasDelFile then ui.statusBar.Text = "Executor does not support delfile"; return end
		local name = resolveConfigInput(); if name == "" or not safeIsFile(HUB.paths.configsDir .. "/" .. name .. ".json") then ui.statusBar.Text = "Select a saved config to delete"; return end
		if HUB.fns.showConfirm then HUB.fns.showConfirm("DELETE CONFIG?", string.format("Permanently delete '%s' from %s?", name, HUB.paths.configsDir), "DELETE", function()
			pcall(EXEC_ENV.delfile, HUB.paths.configsDir .. "/" .. name .. ".json")
			if st.autoloadConfigName == name then if safeIsFile(HUB.paths.autoloadFile) then pcall(EXEC_ENV.delfile, HUB.paths.autoloadFile) end; st.autoloadConfigName = nil end
			if st.selectedConfigName == name then st.selectedConfigName = nil end
			ui.cfgNameBox.Text = ""; writeRuntimeMeta(); ui.statusBar.Text = "Deleted config: " .. name; if HUB.fns.refreshConfigList then HUB.fns.refreshConfigList() end
		end) end
	end))

	for i, chipInfo in ipairs(t.queueChips) do
		trackConn(chipInfo.btn.MouseEnter:Connect(function() if chipInfo.slug then local lbl, meta = resolveSlug(chipInfo.slug); ui.queueDetail.Text = string.format("~%dC  %s (%s) — Click to toggle Watchlist", getCycleOffset(st.lastFeaturedKey, chipInfo.slug) or i, lbl, meta or chipInfo.slug) end end))
		trackConn(chipInfo.btn.MouseButton1Click:Connect(function() if not chipInfo.slug then return end; t.watchedSlugs[chipInfo.slug] = (not (t.watchedSlugs[chipInfo.slug] == true)) or nil; if HUB.fns.rebuildWatchlistRows then HUB.fns.rebuildWatchlistRows() end; if HUB.fns.syncTracker then HUB.fns.syncTracker() end end))
	end

	trackConn(ReplicatedStorage:GetAttributeChangedSignal("FeaturedMythic"):Connect(function() if HUB.fns.syncTracker then HUB.fns.syncTracker() end end))
	trackConn(ReplicatedStorage:GetAttributeChangedSignal("FeaturedNext"):Connect(function() if HUB.fns.syncTracker then HUB.fns.syncTracker() end end))
	trackConn(ReplicatedStorage:GetAttributeChangedSignal("FeaturedEnds"):Connect(function() if HUB.fns.syncTracker then HUB.fns.syncTracker() end end))
	trackConn(ReplicatedStorage:GetAttributeChangedSignal("ThemedEnds"):Connect(function() if HUB.fns.syncTracker then HUB.fns.syncTracker() end end))
	trackConn(HUB.lp:GetAttributeChangedSignal("PixelmasEnd"):Connect(function() if HUB.fns.syncTracker then HUB.fns.syncTracker() end end))

	trackConn(ui.tierBtn.MouseButton1Click:Connect(function() st.selectedTierIdx = (st.selectedTierIdx % #PITY_TIERS) + 1; ui.tierBtn.Text = PITY_TIERS[st.selectedTierIdx].label; ui.gemsEstVal.TextTransparency = 0.55; tween(ui.gemsEstVal, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { TextTransparency = 0 }, "gemFade"); if HUB.fns.syncTracker then HUB.fns.syncTracker() end end))
	trackConn(ui.refreshBtn.MouseButton1Click:Connect(function() st.cachedGemSource = nil; discoverRoster(true); if HUB.fns.rebuildWatchlistRows then HUB.fns.rebuildWatchlistRows() end; if HUB.fns.syncTracker then HUB.fns.syncTracker() end end))
	trackConn(ui.copyBtn.MouseButton1Click:Connect(function() if HUB.api.hasClipboard and st.lastSummary ~= "" then pcall(EXEC_ENV.setclipboard, st.lastSummary); ui.statusBar.Text = "Copied banner summary to clipboard" else ui.statusBar.Text = "Clipboard API unavailable" end end))
	trackConn(ui.testSoundBtn.MouseButton1Click:Connect(function() st.alertSoundId = normalizeSoundId(ui.soundBox.Text); ui.soundBox.Text = st.alertSoundId; ui.alertSound.SoundId = st.alertSoundId; ui.hitChime.SoundId = st.alertSoundId; ui.alertSound.Volume = st.soundVolume; ui.hitChime.Volume = st.soundVolume; if not st.soundMuted then pcall(function() ui.hitChime:Play() end) end; ui.statusBar.Text = "Applied custom alert sound ID" end))
	trackConn(ui.volBtn.MouseButton1Click:Connect(function() st.volIdx = (st.volIdx % #t.volSteps) + 1; st.soundVolume = t.volSteps[st.volIdx]; ui.alertSound.Volume = st.soundVolume; ui.hitChime.Volume = st.soundVolume; ui.volBtn.Text = string.format("ALERT VOLUME: %d%% (CLICK TO CYCLE)", math.floor(st.soundVolume * 100)) end))
	trackConn(ui.diagBtn.MouseButton1Click:Connect(function()
		if not HUB.api.hasClipboard then ui.statusBar.Text = "Clipboard API unavailable"; return end
		pcall(EXEC_ENV.setclipboard, string.format("Game=%s | Dir=%s | RaidId=%s (HARDCODED) | Owner=%s | Power=%d | EventMode=%s (%s/%s/%s, act=%s, err=%s) | BossRushLeave=%s | AutoSummon=%s (%dx) | PlayRuns=%d", GAME_NAME, HUB.paths.gameDir, normalizeHardcodedRaidId(st.raidId), tostring(st.raidModeOwner), getTeamPower(), st.eventRaidBoss, normalizeEventDiff(st.eventRaidDiff), st.eventPhase, st.eventReplayMode, st.eventLastAction, st.eventLastError, tostring(st.bossRushAllowAutoLeave), tostring(st.autoSummonEnabled), st.selectedMultiplier, st.playRunsCount))
		ui.statusBar.Text = "Copied diagnostic snapshot to clipboard"
	end))
	trackConn(ui.keyBindBtn.MouseButton1Click:Connect(function() if not st.isBindingKey then st.isBindingKey = true; ui.keyBindBtn.Text = "Press any key..."; ui.keyBindBtn.TextColor3 = THEME.Ok end end))
	trackConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if st.isBindingKey and input.UserInputType == Enum.UserInputType.Keyboard then
			if input.KeyCode ~= Enum.KeyCode.Escape then st.toggleKey = input.KeyCode end
			st.isBindingKey = false; ui.keyBindBtn.Text = st.toggleKey.Name; ui.keyBindBtn.TextColor3 = THEME.Text; ui.statusBar.Text = "Minimize hotkey set to: " .. st.toggleKey.Name; return
		end
		if gameProcessed or UserInputService:GetFocusedTextBox() then return end
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == st.toggleKey and HUB.fns.setMinimized then HUB.fns.setMinimized(not st.isMinimized) end
	end))
	trackConn(ui.miniBtn.MouseButton1Click:Connect(function() if HUB.fns.setMinimized then HUB.fns.setMinimized(true) end end))
	trackConn(ui.pill.MouseButton1Click:Connect(function() if HUB.fns.setMinimized then HUB.fns.setMinimized(false) end end))
	trackConn(ui.closeBtn.MouseButton1Click:Connect(function()
		if st.unmounted then return end
		st.unmounted = true; st.autoSummonEnabled = false; st.eventStopToken += 1; st.eventWorkerRunning = false; st.raidModeOwner = nil; ui.raidDropdown.Visible = false
		for k in pairs(t.playEnabled) do t.playEnabled[k] = false end
		if HUB.fns.stopAlertSound then HUB.fns.stopAlertSound() end; pcall(function() ui.hitChime:Stop() end)
		writeRuntimeMeta(); flushSummonLog()
		for _, c in ipairs(t.connections) do pcall(function() c:Disconnect() end) end
		for _, tw in ipairs(t.tweens) do pcall(function() tw:Cancel() end) end
		local out = TweenService:Create(ui.mainScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.85 })
		TweenService:Create(ui.main, TweenInfo.new(0.22), { BackgroundTransparency = 1 }):Play(); out:Play()
		task.delay(0.3, function() if ui.screenGui and ui.screenGui.Parent then pcall(function() ui.screenGui:Destroy() end) end end)
	end))

	-- Startup
	ensureGameFolders()
	loadPlayCache()
	st.raidId = normalizeHardcodedRaidId(st.raidId)
	local loaderOk, loaderMsg = syncGameLoader(false)
	st.cachedGemSource = detectGemSource()
	local hud = getHud()
	if hud then trackConn(hud.ChildAdded:Connect(function(child) if child:IsA("TextButton") then task.defer(function() tryDismissPreview(child) end) end end)) end
	discoverRoster(true)
	if HUB.fns.rebuildWatchlistRows then HUB.fns.rebuildWatchlistRows() end
	if HUB.fns.refreshConfigList then HUB.fns.refreshConfigList() end

	if HUB.api.hasFileApi then
		local autoName = getAutoloadName()
		if autoName and safeIsFile(HUB.paths.configsDir .. "/" .. autoName .. ".json") then
			local ok, decoded = pcall(function() return HttpService:JSONDecode(EXEC_ENV.readfile(HUB.paths.configsDir .. "/" .. autoName .. ".json")) end)
			if ok and type(decoded) == "table" then st.selectedConfigName = autoName; applyLoadedState(decoded); if HUB.fns.refreshConfigList then HUB.fns.refreshConfigList() end; ui.statusBar.Text = "Autoloaded config: " .. autoName end
		end
	end
	writeRuntimeMeta()
	if st.autoExecEnabled then local _, qMsg = queueAutoExec(); ui.statusBar.Text = loaderOk and qMsg or (loaderMsg .. " | " .. qMsg) end
	if HUB.fns.refreshCharts then HUB.fns.refreshCharts() end
	if HUB.fns.refreshSummonUi then HUB.fns.refreshSummonUi() end
	if HUB.fns.refreshPlayUi then HUB.fns.refreshPlayUi() end
	tween(ui.mainScale, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }, "entry")
	if HUB.fns.syncTracker then HUB.fns.syncTracker() end

	task.spawn(function()
		local hitPhase = 0
		while not st.unmounted do
			if not (st.isMinimized and st.pauseWhenMinimized) then ui.pityShimmer.Offset = Vector2.new(-1, 0); tween(ui.pityShimmer, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Offset = Vector2.new(1, 0) }, "shimmer") end
			if ui.hitBanner.Visible then hitPhase = (hitPhase + 0.35) % 1; ui.hitShimmerGrad.Offset = Vector2.new(hitPhase * 2 - 1, 0) end
			task.wait(0.6)
		end
	end)
	task.spawn(function() while not st.unmounted do task.wait(1); if not st.unmounted and HUB.fns.syncTracker then HUB.fns.syncTracker() end end end)
	task.spawn(function() while not st.unmounted do if st.autoSummonEnabled and not st.autoSummonPausedByHit and HUB.fns.runSummonBatch then HUB.fns.runSummonBatch(); task.wait(st.effectiveDelay) else task.wait(0.35) end end end)
	task.spawn(function() while not st.unmounted do task.wait(1.35); if not st.unmounted and HUB.fns.tickPlayModes then HUB.fns.tickPlayModes() end end end)
end
