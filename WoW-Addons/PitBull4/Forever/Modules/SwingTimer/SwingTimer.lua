local PitBull4 = _G.PitBull4
local function readable(v) return not (issecretvalue and issecretvalue(v)) end
local function speed(hand)
 if not UnitAttackSpeed then return end
 local a,b = UnitAttackSpeed("player")
 local v
 if hand == 1 then v = a else v = b end
 if readable(v) and type(v) == "number" and v > 0 then return v end
end
local function make(id, name, hand, color)
 local m = PitBull4:NewModule(id)
 m:SetModuleType("bar")
 m:SetName(name)
 m:SetDescription("Player melee swing countdown; uses the native PLAYER_SWING event.")
 m:SetDefaults({enabled=false, size=1, position=10+hand, custom_color=color, detached_swing=false})
 local started, duration
 local ticker = CreateFrame("Frame")
 ticker:Hide()
 local function clear()
  started, duration = nil, nil
  ticker:Hide()
  m:UpdateForUnitID("player")
 end
 local elapsed = 0
 ticker:SetScript("OnUpdate", function(_, dt)
  elapsed = elapsed + dt
  if elapsed < 0.025 then return end
  elapsed = 0
  if not started then ticker:Hide(); return end
  local passed = GetTime() - started
  if passed >= duration then clear(); return end
  local value = math.max(0, 1-passed/duration)
  -- The ordinary module update handles creation, settings and removal.
  -- During a swing only the changing value needs to be rendered.
  for frame in PitBull4:IterateFramesForUnitID("player") do
   local bar = frame[id]
   if frame.unit == "player" and bar and bar:IsShown() then
    bar:SetValue(value)
   elseif frame.unit == "player" and m:GetLayoutDB(frame).enabled then
    m:Update(frame)
   end
  end
 end)
 function m:GetValue(frame)
  if frame.unit ~= "player" or not started then return end
  return math.max(0, 1-(GetTime()-started)/duration)
 end
 function m:GetExampleValue(frame)
  if frame.unit == "player" then return hand == 1 and 0.65 or 0.35 end
 end
 function m:SwingEvent(_, swingDuration, swingType)
  if not readable(swingDuration) or not readable(swingType) then return end
  local types = Enum and Enum.PlayerSwingType
  local expected = hand == 1 and (types and types.MainHand or 0) or (types and types.OffHand or 1)
  if swingType ~= expected or type(swingDuration) ~= "number" or swingDuration <= 0 then return end
  duration = swingDuration
  started = GetTime()
  ticker:Show()
  m:UpdateForUnitID("player")
 end
 function m:SpeedChanged(_, unit)
  if unit ~= "player" or not started then return end
  local new = speed(hand)
  if not new then return end
  local now = GetTime()
  started = now - math.min(1, (now-started)/duration)*new
  duration = new
 end
 function m:StopSwing() clear() end
 function m:OnEnable()
  self:RegisterEvent("PLAYER_SWING", "SwingEvent")
  self:RegisterEvent("UNIT_ATTACK_SPEED", "SpeedChanged")
  self:RegisterEvent("PLAYER_LEAVE_COMBAT", "StopSwing")
  self:RegisterEvent("PLAYER_DEAD", "StopSwing")
  self:RegisterEvent("PLAYER_ENTERING_WORLD", "StopSwing")
  self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", "StopSwing")
 end
 function m:OnDisable()
  self:UnregisterAllEvents()
  started, duration = nil, nil
  ticker:Hide()
 end
end
make("SwingTimer", "Main-hand swing timer", 1, {0.85,0.65,0.25})
make("SwingTimerOffHand", "Off-hand swing timer", 2, {0.3,0.65,0.9})

-- Independent, non-secure drag overlays for PitBull configuration mode.
local movers = {}
local function number(v)
 return readable(v) and type(v) == "number"
end
local function create_mover(id, name)
 local f = CreateFrame("Frame", nil, UIParent)
 f:SetFrameStrata("DIALOG")
 f:SetMovable(true)
 f:EnableMouse(true)
 f:RegisterForDrag("LeftButton")
 local bg = f:CreateTexture(nil, "BACKGROUND")
 bg:SetAllPoints()
 bg:SetColorTexture(0.15, 0.45, 0.8, 0.45)
 local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
 label:SetPoint("CENTER")
 label:SetText(name .. " (drag)")
 f:SetScript("OnDragStart", function(self)
  if InCombatLockdown() or not PitBull4.config_mode or not self.owner then return end
  local x,y = self:GetCenter()
  if not number(x) or not number(y) then return end
  self.startX, self.startY = x,y
  self.dragging = true
  self:StartMoving()
 end)
 f:SetScript("OnDragStop", function(self)
  if not self.dragging then return end
  self:StopMovingOrSizing()
  self.dragging = nil
  local owner, db = self.owner, self.db
  local x,y = self:GetCenter()
  if InCombatLockdown() or not PitBull4.config_mode or not owner or not db or not number(x) or not number(y) then return end
  local bar = owner[id]
  if not bar then return end
  local scale = self:GetEffectiveScale() / bar:GetEffectiveScale()
  db.detached_swing_x = (db.detached_swing_x or 0) + (x-self.startX)*scale
  db.detached_swing_y = (db.detached_swing_y or (id == "SwingTimer" and -220 or -244)) + (y-self.startY)*scale
  for frame in PitBull4:IterateSingletonFrames(true) do
   if frame.layout == owner.layout and frame[id] then frame:UpdateLayout(true) end
  end
  local registry = LibStub("AceConfigRegistry-3.0", true)
  if registry then registry:NotifyChange("PitBull4") end
 end)
 f:Hide()
 return f
end
local watcher = CreateFrame("Frame")
watcher:Hide()
local swing_ids = {"SwingTimer", "SwingTimerOffHand"}
local seen = {}
local elapsed = 0
local function update_movers()
 local active = PitBull4.config_mode and not InCombatLockdown()
 wipe(seen)
 if active then
  for owner in PitBull4:IterateSingletonFrames(true) do
   if owner.unit == "player" and owner.force_show and owner.layout and owner:IsShown() then
    for _, id in ipairs(swing_ids) do
     local module, bar = PitBull4[id], owner[id]
     local db = module and module:GetLayoutDB(owner.layout)
     if db and db.enabled and db.detached_swing and bar and bar:IsShown() then
      local f = movers[id]
      if not f then
       f = create_mover(id, id == "SwingTimer" and "Main-hand swing" or "Off-hand swing")
       movers[id] = f
      end
      seen[id] = true
      if not f.dragging then
       local x,y = bar:GetCenter()
       local w,h = bar:GetSize()
       local scale = bar:GetEffectiveScale()/UIParent:GetEffectiveScale()
       if number(x) and number(y) and number(w) and number(h) and number(scale) then
        f.owner, f.db = owner, db
        f:ClearAllPoints()
        f:SetSize(w*scale,h*scale)
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x*scale,y*scale)
        f:Show()
       else f:Hide() end
      end
     end
    end
   end
  end
 end
 for id,f in pairs(movers) do
  if not seen[id] then
   if f.dragging then f:StopMovingOrSizing(); f.dragging = nil end
   f:Hide()
   f.owner, f.db = nil,nil
  end
 end
end
watcher:SetScript("OnUpdate", function(_, dt)
 elapsed = elapsed + dt
 if elapsed < 0.1 then return end
 elapsed = 0
 update_movers()
end)
local function sync_watcher()
 if PitBull4.config_mode and not InCombatLockdown() then
  elapsed = 0
  watcher:Show()
 else
  watcher:Hide()
 end
 update_movers()
end
-- RecheckConfigMode is also used on profile changes; combat disables config mode.
hooksecurefunc(PitBull4, "RecheckConfigMode", sync_watcher)
watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:SetScript("OnEvent", sync_watcher)
