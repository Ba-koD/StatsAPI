-- A fake game for the tests. It runs the mod's real files on the game's own enums.lua and json.lua.
-- FAKE_ISAAC = { game = <game folder>, mod = <mod folder>, rgon = <pretend REPENTOGON is there> }
local W = {}
local G, MOD = FAKE_ISAAC.game, FAKE_ISAAC.mod
pcall(require, "ffi")
local isJit = rawget(_G, "jit") ~= nil
W.isJit = isJit
W.rgon = isJit or FAKE_ISAAC.rgon == true
W.engine = isJit and "LuaJIT" or _VERSION
local SCRIPTS = G .. (isJit and "REPENTOGON/resources/scripts/" or "resources/scripts/")
local f32
if isJit then
  local ffi = require("ffi"); local b = ffi.new("float[1]")
  f32 = function(x) b[0] = x; return tonumber(b[0]) end
else
  f32 = function(x) return (string.unpack("f", string.pack("f", x))) end
end
W.f32 = f32
local realload, realrequire, realpackage = load, require, package

local function readfile(p)
  local h = io.open(p, "rb"); if not h then return nil end
  local s = h:read("*a"); h:close(); return s
end
local function runfile(p, name)
  local s = readfile(p); if not s then error("no file '" .. p .. "'") end
  s = s:gsub("^\239\187\191", "")
  local fn, err = realload(s, "@" .. name); if not fn then error(err) end
  return fn()
end

BitSet128 = function(l, h) return setmetatable({ l = l, h = h }, { __bor = function(a) return a end, __index = function() return nil end }) end
ModCallbacks = nil
Isaac = {}
-- The end of enums.lua adds names to the engine classes
local autostub = setmetatable({}, { __index = function(t, k) return nil end })
for _, nm in ipairs({ "ItemConfig", "RoomDescriptor", "RoomTransition", "EntityPlayer", "Entity", "LevelGeneratorRoom", "FontRenderSettings", "EntityNPC", "Game_0", "Level" }) do if rawget(_G, nm) == nil then _G[nm] = {} end end
runfile(SCRIPTS .. "enums.lua", "enums.lua")
local MC = ModCallbacks

-- Session state
W.disk = {}          -- slot -> string
W.slot = 1
W.log = {}
W.spawns = 0       -- entities made
W.draws = 0        -- numbers taken from the global random generator
W.disallowed = false
local cbs = {}
local players, frame, realFrame, challenge = {}, 0, 0, 0
local settingsDifficulty = 0

local vmt = {}; vmt.__index = vmt
vmt.__add = function(a, b) return Vector(a.X + b.X, a.Y + b.Y) end
function vmt:Distance(o) return ((self.X - o.X) ^ 2 + (self.Y - o.Y) ^ 2) ^ 0.5 end
Vector = setmetatable({}, { __call = function(_, x, y) return setmetatable({ X = f32(x), Y = f32(y) }, vmt) end })
KColor = function(r, g, b, a) return { r, g, b, a } end
W.drawn = {}
Font = function()
  return { Load = function() end, GetLineHeight = function() return 10 end,
    GetCharacterWidth = function() return 5 end, GetStringWidth = function(_, s) return 5 * #s end,
    DrawString = function(_, t, x, y) W.drawn[#W.drawn + 1] = t .. "@" .. string.format("%.2f,%.2f", x, y) end,
    DrawStringScaledUTF8 = function() end }
end
Options = { HUDOffset = 1.0, FoundHUD = true }
Input = { IsActionPressed = function() return W.tab == true end }
GetPtrHash = function(p) return p._hash end

local function machine() local alive = not W.disallowed; return { Exists = function() return alive end, Remove = function() alive = false end } end
local gameObj
gameObj = {
  GetNumPlayers = function() return #players end,
  GetFrameCount = function() return frame end,
  IsPaused = function() return false end,
  GetLevel = function() return { GetCurrentRoomIndex = function() return 84 end } end,
  GetRoom = function() return { GetGridSize = function() return 0 end, GetType = function() return 1 end } end,
  GetSeeds = function() return { GetStartSeed = function() return W.startSeed end } end,
  Spawn = function(_, _, _, _, _, _, _, seed) W.spawns = W.spawns + 1; if type(seed) ~= "number" or seed <= 0 then error("seed") end return machine() end,
  Difficulty = 0, Challenge = 0, ScreenShakeOffset = Vector(0, 0),
}
if W.rgon then gameObj.AchievementUnlocksDisallowed = function() return W.disallowed end end
Game = function() return gameObj end
W.game = gameObj

Isaac = {
  DebugString = function(s) W.log[#W.log + 1] = s end,
  ConsoleOutput = function() end,
  GetFrameCount = function() return realFrame end,
  GetScreenHeight = function() return 270 end,
  GetPlayer = function(i) return players[(i or 0) + 1] or players[#players] end,
  GetChallenge = function() return gameObj.Challenge end,
  FindByType = function() return {} end,
  ExecuteCommand = function(c) W.executed = c end,
  Spawn = function() W.spawns, W.draws = W.spawns + 1, W.draws + 1; return machine() end,
  SaveModData = function(m, d) W.disk[W.slot] = d; W.writes = (W.writes or 0) + 1 end,
  LoadModData = function(m) W.reads = (W.reads or 0) + 1; return W.disk[W.slot] or "" end,
  HasModData = function(m) return W.disk[W.slot] ~= nil end,
  RemoveModData = function(m) W.disk[W.slot] = nil end,
}
function RegisterMod(name)
  local m = { Name = name }
  function m:AddCallback(id, fn, param) cbs[#cbs + 1] = { mod = self, id = id, fn = fn, param = param } end
  function m:SaveData(d) Isaac.SaveModData(self, d) end
  function m:LoadData() return Isaac.LoadModData(self) end
  function m:HasData() return Isaac.HasModData(self) end
  return m
end
function W.run(id, ...)
  local snap = {}
  for _, c in ipairs(cbs) do if c.id == id then snap[#snap + 1] = c end end
  for _, c in ipairs(snap) do local r = c.fn(c.mod, ...); if r ~= nil then return r end end
end
function W.count(id, mod)
  local n = 0
  for _, c in ipairs(cbs) do if c.id == id and c.mod == mod then n = n + 1 end end
  return n
end

-- include runs a file every time, require caches it. noPackage hides package (the game without --luadebug).
W.loaded = {}
local function path(m) return MOD .. (m:gsub("%.", "/")) .. ".lua" end
function include(m)
  local p = path(m); if not readfile(p) then error("no file '" .. m .. "'") end
  return runfile(p, m)
end
function W.install(noPackage)
  W.loaded = {}
  package = nil
  if not noPackage then package = { loaded = W.loaded } end
  require = function(m)
    if m == "json" then
      if not W.json then W.json = runfile(SCRIPTS .. "json.lua", "json.lua") end
      return W.json
    end
    if m == "math" or m == "string" or m == "table" then return _G[m] end
    if W.loaded[m] ~= nil then return W.loaded[m] end
    local r = include(m); if r == nil then r = true end
    W.loaded[m] = r; return r
  end
end
function W.loadMain()
  runfile(MOD .. "main.lua", "main.lua")
end
-- luamod drops the callbacks of the old mod object and runs main.lua again
function W.luamod()
  local old = StatsAPI.mod
  for i = #cbs, 1, -1 do if cbs[i].mod == old then table.remove(cbs, i) end end
  W.loadMain()
end
-- Quit the game and open it again
function W.boot(noPackage)
  StatsAPI = nil; cbs = {}; players = {}; frame = 0
  W.install(noPackage); W.loadMain()
end

local FLAGS = { 1, 2, 4, 8, 16, 1024 }
function W.player(t)
  local p = { InitSeed = t.seed, _hash = t.hash or t.seed % 100000, _type = t.type or 0, _flags = 0, _items = t.items or {},
    base = t.base or { Damage = 3.5, MaxFireDelay = 10, ShotSpeed = 1, TearRange = 260, MoveSpeed = 1, Luck = 0 },
    ControllerIndex = 0, Position = Vector(0, 0), _data = {}, Index = t.index or 0, _poison = 3.5 }
  local real = {}
  for k, v in pairs(p.base) do real[k] = f32(v) end
  local m = {}
  function m:GetPlayerType() return self._type end
  function m:GetData() return self._data end
  function m:GetEffects() return { HasCollectibleEffect = function() return false end, HasNullEffect = function() return false end } end
  function m:HasCollectible(i) return (self._items[i] or 0) > 0 end
  function m:GetCollectibleNum(i) return self._items[i] or 0 end
  function m:HasWeaponType() return false end
  function m:GetTearPoisonDamage() return self._poison end
  function m:GetSubPlayer() return self._sub end
  if W.rgon then
    function m:GetFlippedForm() return self._flip end
    function m:SetTearPoisonDamage(v) self._poison = f32(v) end
    function m:GetHallowedGroundCountdown() return 0 end
  end
  function m:AddCacheFlags(f)
    if isJit then self._flags = bit.bor(self._flags, bit.tobit(f % 4294967296)) else
      self._flags = realload("local a,b=... return (a|b)&0xffffffff")(self._flags, f) end
  end
  function m:EvaluateItems()
    local fl = self._flags; self._flags = 0
    W.evals = (W.evals or 0) + 1
    for _, f in ipairs(FLAGS) do
      if math.floor(fl / f) % 2 == 1 then
        W.evalLog = (W.evalLog or "") .. f .. " "
        if f == 1 then self.Damage = self.base.Damage; self._poison = f32(self.base.Damage)
        elseif f == 2 then self.MaxFireDelay = self.base.MaxFireDelay
        elseif f == 4 then self.ShotSpeed = self.base.ShotSpeed
        elseif f == 8 then self.TearRange = self.base.TearRange
        elseif f == 16 then self.MoveSpeed = self.base.MoveSpeed
        elseif f == 1024 then self.Luck = self.base.Luck end
        W.run(MC.MC_EVALUATE_CACHE, self, f)
      end
    end
  end
  return setmetatable(p, {
    __index = function(_, k) if real[k] ~= nil then return real[k] end return m[k] end,
    __newindex = function(t2, k, v)
      if real[k] ~= nil then real[k] = f32(v) else rawset(t2, k, v) end
    end })
end
function W.setPlayers(...) players = { ... } end
function W.tick(n)
  for _ = 1, n or 1 do
    frame = frame + 1; realFrame = realFrame + 2
    for _, p in ipairs(players) do W.run(MC.MC_POST_PEFFECT_UPDATE, p) end
    W.run(MC.MC_POST_UPDATE)
    W.drawn = {}
    W.run(MC.MC_POST_RENDER)
  end
end
-- Order measured in the game: PLAYER_INIT, a full evaluation, NEW_LEVEL, GAME_STARTED
function W.start(continued, ...)
  players = { ... }; if not continued then frame = 0 end
  W.startSeed = W.startSeed or players[1].InitSeed
  if not W.noInitEvent then for _, p in ipairs(players) do W.run(MC.MC_POST_PLAYER_INIT, p) end end
  for _, p in ipairs(players) do p:AddCacheFlags(0xFFFF); p:EvaluateItems() end
  W.run(MC.MC_POST_NEW_LEVEL)
  if W.beforeStart then W.beforeStart() end
  W.run(MC.MC_POST_GAME_STARTED, continued)
end
-- The players that are leaving are evaluated again after the exit event
function W.exit(save)
  W.run(MC.MC_PRE_GAME_EXIT, save); W.startSeed = nil
  for _, p in ipairs(players) do p:AddCacheFlags(0xFFFF); p:EvaluateItems() end
end
W.MC = MC
return W
