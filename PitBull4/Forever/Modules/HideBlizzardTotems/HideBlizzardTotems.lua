local PitBull4 = _G.PitBull4
local module = PitBull4:NewModule("HideBlizzardTotems")

module:SetModuleType("custom")
module:SetName("Hide Blizzard Totem Bar")
module:SetDescription("Hide Blizzard's native totem action bar and summoned-totem tracker without changing PitBull's Totems indicator.")
module:SetDefaults({}, {
    enabled = false,
    action_bar = true,
    tracker = true,
})

-- Only native Blizzard frames are targeted. Do not touch Bartender's own
-- TotemBar, or unregister Blizzard events / change secure attributes.
local targets = {
    action_bar = "MultiCastActionBarFrame",
    tracker = "TotemFrame",
}
local hiddenParent = CreateFrame("Frame", nil, UIParent)
hiddenParent:Hide()
local events = CreateFrame("Frame")
local saved = {}

local function secret(value)
    return issecretvalue and issecretvalue(value)
end

local function getParent(frame)
    if not frame or secret(frame) or not frame.GetParent or not frame.SetParent then
        return false
    end
    if frame.IsForbidden and frame:IsForbidden() then return false end
    local ok, parent = pcall(frame.GetParent, frame)
    if not ok or secret(parent) then return false end
    return true, parent
end

local function setParent(frame, parent)
    local ok = pcall(frame.SetParent, frame, parent)
    if not ok then return false end
    local readable, actual = getParent(frame)
    return readable and actual == parent
end

local function ownedByBartender(parent)
    local bt = _G.Bartender4
    return bt and bt.UIHider and parent == bt.UIHider
end

function module:RefreshNativeTotems()
    -- The action bar may be protected. Defer both hiding and restoration
    -- until PLAYER_REGEN_ENABLED rather than changing secure frames in combat.
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end

    local wanted = {}
    if self:IsEnabled() then
        for key, name in pairs(targets) do
            local frame = _G[name]
            if self.db.profile.global[key] and frame and not secret(frame) then
                wanted[frame] = true
            end
        end
    end

    for frame, state in pairs(saved) do
        if not wanted[frame] then
            local ok, parent = getParent(frame)
            if ok then
                -- Restore only frames still owned by us. If another addon
                -- has reparented a frame, leave its new owner alone.
                if parent ~= hiddenParent or setParent(frame, state.parent) then
                    saved[frame] = nil
                end
            end
        end
    end

    for frame in pairs(wanted) do
        local ok, parent = getParent(frame)
        if ok and parent ~= hiddenParent then
            if ownedByBartender(parent) then
                -- Bartender already hides this Blizzard frame. Don't steal it.
                saved[frame] = nil
            elseif setParent(frame, hiddenParent) then
                saved[frame] = { parent = parent }
            end
        end
    end

    if not self:IsEnabled() and not next(saved) then
        events:UnregisterAllEvents()
    end
end

events:SetScript("OnEvent", function()
    module:RefreshNativeTotems()
end)

function module:OnEnable()
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("ADDON_LOADED")
    events:RegisterEvent("PLAYER_TOTEM_UPDATE")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    self:RefreshNativeTotems()
end

function module:OnDisable()
    events:UnregisterAllEvents()
    -- Keep the retry event until any pending restoration is complete.
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    self:RefreshNativeTotems()
end

function module:OnProfileChanged()
    self:RefreshNativeTotems()
end

module:SetGlobalOptionsFunction(function(self)
    local function get(info)
        return self.db.profile.global[info[#info]]
    end
    local function set(info, value)
        self.db.profile.global[info[#info]] = value
        self:RefreshNativeTotems()
    end
    local function disabled()
        return not self:IsEnabled()
    end
    return 'action_bar', {
        type = 'toggle',
        name = 'Hide Blizzard totem action bar',
        desc = 'Hide the native clickable totem action bar (summon, recall and totem slots). Does not hide Bartender’s replacement bar.',
        get = get, set = set, disabled = disabled,
        order = 10,
        width = 'full',
    }, 'tracker', {
        type = 'toggle',
        name = 'Hide Blizzard active totem tracker',
        desc = 'Hide Blizzard’s summoned-totem icons and timers. PitBull’s Totems indicator remains available.',
        get = get, set = set, disabled = disabled,
        order = 20,
        width = 'full',
    }, 'combat_notice', {
        type = 'description',
        name = 'Changes made during combat take effect after combat ends. Disable this module to restore the original Blizzard frames unless another addon is hiding them.',
        order = 30,
        width = 'full',
    }
end)
