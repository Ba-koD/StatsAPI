-- StatsAPI - Vanilla Damage / Fire Rate Multipliers
-- Values follow External Item Descriptions (EID) item data. EID layers its data
-- as ab+ -> rep -> rep+, where Rep+ only overrides entries that changed.
-- Base tables are adapted from Epiphany's collectible_damage_multipliers.lua.
--
-- A multiplier value can be:
--   number                        fixed multiplier
--   function(player) -> number    conditional multiplier (return 1 for "no effect")
--   { rep = v, ["rep+"] = v }     per game version, each v being a number or function.
--                                 Rep+ falls back to the rep value when omitted.

StatsAPI.VanillaMultipliers = StatsAPI.VanillaMultipliers or {}
local VM = StatsAPI.VanillaMultipliers

-- Same detection as EID: REPENTANCE_PLUS only exists since Rep+ v1.9.7.7,
-- while the FontRenderSettings class exists on every Rep+ build.
local IS_REPENTANCE_PLUS = (rawget(_G, "REPENTANCE_PLUS") or rawget(_G, "FontRenderSettings") ~= nil) and true or false
VM.GameVersion = IS_REPENTANCE_PLUS and "rep+" or "rep"

local function resolveMultiplier(value, player)
    if type(value) == "table" then
        local versioned = value[VM.GameVersion]
        if versioned == nil then
            versioned = value.rep
        end
        value = versioned
    end
    if type(value) == "function" then
        value = value(player)
    end
    if type(value) == "number" then
        return value
    end
    return nil
end

-- Damage multipliers for vanilla collectibles
VM.CollectibleDamage = {
    [CollectibleType.COLLECTIBLE_MEGA_MUSH] = function(player)
        if not player:GetEffects():HasCollectibleEffect(CollectibleType.COLLECTIBLE_MEGA_MUSH) then return 1 end
        return 4
    end,
    [CollectibleType.COLLECTIBLE_CRICKETS_HEAD] = 1.5,
    [CollectibleType.COLLECTIBLE_MAGIC_MUSHROOM] = function(player)
        -- Cricket's Head/Blood of the Martyr/Magic Mushroom don't stack with each other
        if player:HasCollectible(CollectibleType.COLLECTIBLE_CRICKETS_HEAD) then return 1 end
        return 1.5
    end,
    [CollectibleType.COLLECTIBLE_BLOOD_OF_THE_MARTYR] = function(player)
        if not player:GetEffects():HasCollectibleEffect(CollectibleType.COLLECTIBLE_BOOK_OF_BELIAL) then return 1 end
        if player:HasCollectible(CollectibleType.COLLECTIBLE_CRICKETS_HEAD)
            or player:GetEffects():HasCollectibleEffect(CollectibleType.COLLECTIBLE_MAGIC_MUSHROOM)
        then
            return 1
        end
        return 1.5
    end,
    [CollectibleType.COLLECTIBLE_POLYPHEMUS] = 2,
    [CollectibleType.COLLECTIBLE_SACRED_HEART] = 2.3,
    [CollectibleType.COLLECTIBLE_EVES_MASCARA] = 2,
    [CollectibleType.COLLECTIBLE_ODD_MUSHROOM_THIN] = 0.9,
    [CollectibleType.COLLECTIBLE_20_20] = 0.8,
    [CollectibleType.COLLECTIBLE_SOY_MILK] = function(player)
        -- Almond Milk overrides Soy Milk
        if player:HasCollectible(CollectibleType.COLLECTIBLE_ALMOND_MILK) then return 1 end
        return 0.2
    end,
    [CollectibleType.COLLECTIBLE_CROWN_OF_LIGHT] = function(player)
        if player:GetEffects():HasCollectibleEffect(CollectibleType.COLLECTIBLE_CROWN_OF_LIGHT) then return 2 end
        return 1
    end,
    [CollectibleType.COLLECTIBLE_ALMOND_MILK] = 0.3,
    [CollectibleType.COLLECTIBLE_IMMACULATE_HEART] = 1.2,
    [CollectibleType.COLLECTIBLE_HAEMOLACRIA] = 1.5,
}

-- Character-specific damage multipliers
VM.CharacterDamage = {
    [PlayerType.PLAYER_ISAAC] = 1,
    [PlayerType.PLAYER_MAGDALENE] = 1,
    [PlayerType.PLAYER_CAIN] = 1.2,
    [PlayerType.PLAYER_JUDAS] = 1.35,
    [PlayerType.PLAYER_BLUEBABY] = 1.05,
    [PlayerType.PLAYER_EVE] = function(player)
        if player:GetEffects():HasCollectibleEffect(CollectibleType.COLLECTIBLE_WHORE_OF_BABYLON) then return 1 end
        return 0.75
    end,
    [PlayerType.PLAYER_SAMSON] = 1,
    [PlayerType.PLAYER_AZAZEL] = 1.5,
    [PlayerType.PLAYER_LAZARUS] = 1,
    [PlayerType.PLAYER_EDEN] = 1,
    [PlayerType.PLAYER_THELOST] = 1,
    [PlayerType.PLAYER_LAZARUS2] = 1.4,
    [PlayerType.PLAYER_BLACKJUDAS] = 2,
    [PlayerType.PLAYER_LILITH] = 1,
    [PlayerType.PLAYER_KEEPER] = 1.2,
    [PlayerType.PLAYER_APOLLYON] = 1,
    [PlayerType.PLAYER_THEFORGOTTEN] = 1.5,
    [PlayerType.PLAYER_THESOUL] = 1,
    [PlayerType.PLAYER_BETHANY] = 1,
    [PlayerType.PLAYER_JACOB] = 1,
    [PlayerType.PLAYER_ESAU] = 1,
    [PlayerType.PLAYER_ISAAC_B] = 1,
    [PlayerType.PLAYER_MAGDALENE_B] = 0.75,
    [PlayerType.PLAYER_CAIN_B] = 1.2,
    [PlayerType.PLAYER_JUDAS_B] = 1,
    [PlayerType.PLAYER_BLUEBABY_B] = 1,
    [PlayerType.PLAYER_EVE_B] = 1.2,
    [PlayerType.PLAYER_SAMSON_B] = 1,
    [PlayerType.PLAYER_AZAZEL_B] = 1.5,
    [PlayerType.PLAYER_LAZARUS_B] = 1,
    [PlayerType.PLAYER_EDEN_B] = 1,
    [PlayerType.PLAYER_THELOST_B] = 1.3,
    [PlayerType.PLAYER_LILITH_B] = 1,
    [PlayerType.PLAYER_KEEPER_B] = 1,
    [PlayerType.PLAYER_APOLLYON_B] = 1,
    [PlayerType.PLAYER_THEFORGOTTEN_B] = 1.5,
    [PlayerType.PLAYER_BETHANY_B] = 1,
    [PlayerType.PLAYER_JACOB_B] = 1,
    [PlayerType.PLAYER_LAZARUS2_B] = 1.5,
}

-- Fire rate multipliers for vanilla collectibles
VM.CollectibleFireRate = {
    [CollectibleType.COLLECTIBLE_INNER_EYE] = function(player)
        -- 20/20 removes the penalty, Mutant Spider/Polyphemus replace it
        if player:HasCollectible(CollectibleType.COLLECTIBLE_20_20)
            or player:HasCollectible(CollectibleType.COLLECTIBLE_MUTANT_SPIDER)
            or player:HasCollectible(CollectibleType.COLLECTIBLE_POLYPHEMUS)
        then
            return 1
        end
        return 0.51
    end,
    [CollectibleType.COLLECTIBLE_MUTANT_SPIDER] = function(player)
        if player:HasCollectible(CollectibleType.COLLECTIBLE_20_20) then return 1 end
        return 0.42
    end,
    [CollectibleType.COLLECTIBLE_POLYPHEMUS] = function(player)
        -- Shares the Mutant Spider penalty instead of stacking with it
        if player:HasCollectible(CollectibleType.COLLECTIBLE_20_20)
            or player:HasCollectible(CollectibleType.COLLECTIBLE_MUTANT_SPIDER)
        then
            return 1
        end
        return 0.42
    end,
    -- Brimstone, Dr. Fetus and Ipecac only apply with the matching weapon
    [CollectibleType.COLLECTIBLE_BRIMSTONE] = function(player)
        if not player:HasWeaponType(WeaponType.WEAPON_BRIMSTONE) then return 1 end
        return 0.33
    end,
    [CollectibleType.COLLECTIBLE_DR_FETUS] = function(player)
        if player:HasWeaponType(WeaponType.WEAPON_BRIMSTONE) or not player:HasWeaponType(WeaponType.WEAPON_BOMBS) then return 1 end
        return 0.4
    end,
    [CollectibleType.COLLECTIBLE_IPECAC] = function(player)
        if player:HasWeaponType(WeaponType.WEAPON_TEARS)
            or player:HasWeaponType(WeaponType.WEAPON_LASER)
            or player:HasWeaponType(WeaponType.WEAPON_MONSTROS_LUNGS)
        then
            return 0.33
        end
        return 1
    end,
    [CollectibleType.COLLECTIBLE_TECHNOLOGY_2] = 0.67,
    [CollectibleType.COLLECTIBLE_MONSTROS_LUNG] = 0.23,
    -- Haemolacria really uses "tear delay x2 + 11"; EID approximates it as x0.33
    [CollectibleType.COLLECTIBLE_HAEMOLACRIA] = 0.33,
    [CollectibleType.COLLECTIBLE_EVES_MASCARA] = 0.66,
    [CollectibleType.COLLECTIBLE_SOY_MILK] = function(player)
        -- Almond Milk overrides Soy Milk
        if player:HasCollectible(CollectibleType.COLLECTIBLE_ALMOND_MILK) then return 1 end
        return 5.5
    end,
    [CollectibleType.COLLECTIBLE_ALMOND_MILK] = 4,
    [CollectibleType.COLLECTIBLE_BERSERK] = function(player)
        if not player:GetEffects():HasCollectibleEffect(CollectibleType.COLLECTIBLE_BERSERK) then return 1 end
        return 0.5
    end,
}

-- Character-specific fire rate multipliers
VM.CharacterFireRate = {
    [PlayerType.PLAYER_THEFORGOTTEN] = 0.5,
    [PlayerType.PLAYER_THEFORGOTTEN_B] = 0.5,
}

-- Fire rate multipliers from null item effects (cards, pills, ...)
VM.NullEffectFireRate = {
    [NullItemID.ID_REVERSE_CHARIOT] = 4,
}

-- Hallowed auras: Hallowed Ground/Holy Poop/holy Dip, and Star of Bethlehem.
-- Star of Bethlehem changed in Rep+ (Rep: x1.8 damage, Rep+: x1.2 damage).
VM.AuraDamage = {
    hallowed = 1.2,
    starOfBethlehem = { rep = 1.8, ["rep+"] = 1.2 },
}
VM.AuraFireRate = {
    hallowed = 2.5,
    starOfBethlehem = 2.5,
}

-- Aura radii/variants match CustomHealthAPI's reimplementation of the game checks
local AURA_RADIUS = 80
local HOLY_DIP_RADIUS = 33.33
local AURA_GRACE_FRAMES = 4
local HOLY_POOP_GRID_VARIANT = 6
local HOLY_POOP_SPELL_VARIANT = 16
local HOLY_DIP_SUBTYPE = 6
local GRID_DESTROYED_STATE = 1000

local holyPoopCache = { frame = nil, room = nil, positions = {} }

local function getHolyPoopPositions()
    local game = Game()
    local frame = game:GetFrameCount()
    local roomIndex = game:GetLevel():GetCurrentRoomIndex()
    if holyPoopCache.frame == frame and holyPoopCache.room == roomIndex then
        return holyPoopCache.positions
    end

    local positions = {}
    local room = game:GetRoom()
    for i = 0, room:GetGridSize() - 1 do
        local grid = room:GetGridEntity(i)
        if grid and grid:GetType() == GridEntityType.GRID_POOP
            and grid:GetVariant() == HOLY_POOP_GRID_VARIANT
            and grid.State ~= GRID_DESTROYED_STATE
        then
            positions[#positions + 1] = room:GetGridPosition(i)
        end
    end
    holyPoopCache.frame = frame
    holyPoopCache.room = roomIndex
    holyPoopCache.positions = positions
    return positions
end

local function isNearEntity(player, entityType, variant, subType, radius)
    for _, entity in ipairs(Isaac.FindByType(entityType, variant, subType, true)) do
        if player.Position:Distance(entity.Position) <= radius then
            return true
        end
    end
    return false
end

local function isNearHallowedSource(player)
    for _, position in ipairs(getHolyPoopPositions()) do
        if player.Position:Distance(position) <= AURA_RADIUS then
            return true
        end
    end
    return isNearEntity(player, EntityType.ENTITY_POOP, HOLY_POOP_SPELL_VARIANT, -1, AURA_RADIUS)
        or isNearEntity(player, EntityType.ENTITY_FAMILIAR, FamiliarVariant.DIP, HOLY_DIP_SUBTYPE, HOLY_DIP_RADIUS)
end

-- Returns the active aura key ("starOfBethlehem", "hallowed") or nil.
-- Cached per game frame; a short grace period mirrors the game's own countdown.
local function getActiveAura(player)
    local data = player:GetData()
    local state = data.StatsAPI_vanillaAura
    if type(state) ~= "table" then
        state = {}
        data.StatsAPI_vanillaAura = state
    end

    local frame = Game():GetFrameCount()
    if state.frame == frame then
        return state.aura
    end
    state.frame = frame

    local nearStar = isNearEntity(player, EntityType.ENTITY_FAMILIAR, FamiliarVariant.STAR_OF_BETHLEHEM, -1, AURA_RADIUS)
    if nearStar then
        state.starUntil = frame + AURA_GRACE_FRAMES
    end

    local inAura
    if type(player.GetHallowedGroundCountdown) == "function" then
        -- REPENTOGON exposes the engine's own aura state
        inAura = player:GetHallowedGroundCountdown() > 0
    else
        if nearStar or isNearHallowedSource(player) then
            state.auraUntil = frame + AURA_GRACE_FRAMES
        end
        inAura = (state.auraUntil or -1) >= frame
    end

    if not inAura then
        state.aura = nil
    elseif (state.starUntil or -1) >= frame then
        state.aura = "starOfBethlehem"
    else
        state.aura = "hallowed"
    end
    return state.aura
end

-- D8 rerolls (REPENTOGON only). The fire delay modifier multiplies fire rate.
local D8_GETTERS = {
    Damage = "GetD8DamageModifier",
    Tears = "GetD8FireDelayModifier",
    Range = "GetD8RangeModifier",
    Speed = "GetD8SpeedModifier",
}

local function getD8Multiplier(player, statType)
    local getter = D8_GETTERS[statType]
    if not getter or type(player[getter]) ~= "function" then
        return nil
    end
    local value = player[getter](player)
    if type(value) ~= "number" or value <= 0 then
        return nil
    end
    return value
end

local SOURCE_EPSILON = 0.00001

-- Sources equal to x1 are skipped: they don't change the stat
local function addSource(sources, key, value)
    if type(value) == "number" and math.abs(value - 1.0) > SOURCE_EPSILON then
        sources[#sources + 1] = { key = key, value = value }
    end
end

local function addCollectibleSources(sources, source, player)
    local effects = player:GetEffects()
    local itemIDs = {}
    for itemID in pairs(source) do
        if player:HasCollectible(itemID) or effects:HasCollectibleEffect(itemID) then
            itemIDs[#itemIDs + 1] = itemID
        end
    end
    table.sort(itemIDs)
    for _, itemID in ipairs(itemIDs) do
        addSource(sources, "item:" .. tostring(itemID), resolveMultiplier(source[itemID], player))
    end
end

local function addNullEffectSources(sources, source, player)
    local effects = player:GetEffects()
    local nullIDs = {}
    for nullID in pairs(source) do
        if effects:HasNullEffect(nullID) then
            nullIDs[#nullIDs + 1] = nullID
        end
    end
    table.sort(nullIDs)
    for _, nullID in ipairs(nullIDs) do
        addSource(sources, "null:" .. tostring(nullID), resolveMultiplier(source[nullID], player))
    end
end

local function getSourceProduct(sources)
    local total = 1.0
    for _, source in ipairs(sources) do
        total = total * source.value
    end
    return total
end

---@return string version "rep" or "rep+"
function VM:GetGameVersion()
    return self.GameVersion
end

---@return boolean
function VM:IsRepentancePlus()
    return self.GameVersion == "rep+"
end

-- Resolve a multiplier value (number, function or per-version table) for the current game version
---@param value any
---@param player EntityPlayer
---@return number|nil
function VM:ResolveMultiplier(value, player)
    return resolveMultiplier(value, player)
end

-- Every vanilla source currently affecting a stat, as { key = string, value = number }.
-- Keys: "character", "item:<CollectibleType>", "null:<NullItemID>", "aura:<name>", "d8".
-- Order is stable: character, items, null effects, aura, D8.
---@param player EntityPlayer
---@param statType string "Damage", "Tears", "Range" or "Speed"
---@return table sources
function VM:GetPlayerMultiplierSources(player, statType)
    local sources = {}
    if not player then return sources end

    if statType == "Damage" then
        addSource(sources, "character", resolveMultiplier(self.CharacterDamage[player:GetPlayerType()], player))
        addCollectibleSources(sources, self.CollectibleDamage, player)
        local aura = getActiveAura(player)
        if aura then
            addSource(sources, "aura:" .. aura, resolveMultiplier(self.AuraDamage[aura], player))
        end
    elseif statType == "Tears" then
        addSource(sources, "character", resolveMultiplier(self.CharacterFireRate[player:GetPlayerType()], player))
        addCollectibleSources(sources, self.CollectibleFireRate, player)
        addNullEffectSources(sources, self.NullEffectFireRate, player)
        local aura = getActiveAura(player)
        if aura then
            addSource(sources, "aura:" .. aura, resolveMultiplier(self.AuraFireRate[aura], player))
        end
    end

    addSource(sources, "d8", getD8Multiplier(player, statType))
    return sources
end

-- Get total damage multiplier from vanilla characters, items, auras and D8 for a player
---@param player EntityPlayer
---@return number totalMultiplier
function VM:GetPlayerDamageMultiplier(player)
    if not player then return 1.0 end
    return getSourceProduct(self:GetPlayerMultiplierSources(player, "Damage"))
end

-- Get total fire rate multiplier from vanilla characters, items, effects, auras and D8 for a player
---@param player EntityPlayer
---@return number totalMultiplier
function VM:GetPlayerFireRateMultiplier(player)
    if not player then return 1.0 end
    return getSourceProduct(self:GetPlayerMultiplierSources(player, "Tears"))
end

-- Get total range multiplier from vanilla sources (currently D8 only)
---@param player EntityPlayer
---@return number totalMultiplier
function VM:GetPlayerRangeMultiplier(player)
    if not player then return 1.0 end
    return getSourceProduct(self:GetPlayerMultiplierSources(player, "Range"))
end

-- Get total speed multiplier from vanilla sources (currently D8 only)
---@param player EntityPlayer
---@return number totalMultiplier
function VM:GetPlayerSpeedMultiplier(player)
    if not player then return 1.0 end
    return getSourceProduct(self:GetPlayerMultiplierSources(player, "Speed"))
end

-- Apply bonus damage with vanilla multiplier consideration
---@param player EntityPlayer
---@param bonusDamage number
---@return number actualBonus
function VM:ApplyBonusDamage(player, bonusDamage)
    if not player or type(bonusDamage) ~= "number" then return 0 end

    local multiplier = self:GetPlayerDamageMultiplier(player)
    local actualBonus = bonusDamage * multiplier

    player.Damage = player.Damage + actualBonus
    if StatsAPI.stats and StatsAPI.stats.damage and StatsAPI.stats.damage.applyPoisonDamageAddition then
        StatsAPI.stats.damage.applyPoisonDamageAddition(player, actualBonus)
    end

    StatsAPI.printDebug(string.format("[VanillaMultipliers] Applied bonus damage: %.2f * %.2fx = %.2f",
        bonusDamage, multiplier, actualBonus))

    return actualBonus
end

-- Check if a specific item affects damage multiplier
---@param itemID CollectibleType
---@return boolean
function VM:HasDamageMultiplier(itemID)
    return self.CollectibleDamage[itemID] ~= nil
end

-- Get the damage multiplier for a specific item
---@param player EntityPlayer
---@param itemID CollectibleType
---@return number
function VM:GetItemDamageMultiplier(player, itemID)
    return resolveMultiplier(self.CollectibleDamage[itemID], player) or 1.0
end

-- Get the fire rate multiplier for a specific item
---@param player EntityPlayer
---@param itemID CollectibleType
---@return number
function VM:GetItemFireRateMultiplier(player, itemID)
    return resolveMultiplier(self.CollectibleFireRate[itemID], player) or 1.0
end

StatsAPI.printDebug("Vanilla Multipliers table loaded successfully! (EID-based, game version: " .. VM.GameVersion .. ")")
