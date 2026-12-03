local PB = _G.PitBull4
local M = PB:NewModule("AncientDruidBorder")
M:SetModuleType("custom")
M:SetName("Art Border")
M:SetDescription("A continuous decorative border around the entire unit frame.")
local bars = {{"HealthBar","Health bar"},{"PowerBar","Power bar"},{"DruidManaBar","Druid mana bar"},{"AltPowerBar","Alternate power bar"},{"CastBar","Cast bar"},{"SwingTimer","Main-hand swing timer"},{"SwingTimerOffHand","Off-hand swing timer"},{"ThreatBar","Threat bar"},{"ExperienceBar","Experience bar"},{"ReputationBar","Reputation bar"},{"Portrait","Portrait"}}
local defaults = { all_elements = false, all_style = "ancient", style = "ancient", thickness = 10, padding_x = 2, padding_y = 2, color = {1,1,1,1}, unified = true }
for _, entry in ipairs(bars) do
 defaults[entry[1]] = {style="ancient", enabled=false, clip_corners=false, corner_size=3, thickness=4, padding_x=0, padding_y=0, color={1,1,1,1}}
end
defaults.CastIcon = {style="ancient", enabled=false, thickness=4, padding_x=0, padding_y=0, color={1,1,1,1}}
M:SetDefaults(defaults, { enabled = false })
local path = [[Interface\AddOns\PitBull4\Forever\Modules\AncientDruidBorder\Border.tga]]
local celestial = [[Interface\AddOns\PitBull4\Forever\Modules\AncientDruidBorder\Celestial.tga]]
local pieces = {
 {"TOPLEFT",0,0.125,0,0.125}, {"TOPRIGHT",0.875,1,0,0.125},
 {"BOTTOMLEFT",0,0.125,0.875,1}, {"BOTTOMRIGHT",0.875,1,0.875,1},
 {"TOP",0.125,0.875,0,0.125}, {"BOTTOM",0.125,0.875,0.875,1},
 {"LEFT",0,0.125,0.125,0.875}, {"RIGHT",0.875,1,0.125,0.875},
}
local render_cache = setmetatable({}, {__mode="k"})
local function render(border, target, db, parent, style)
 if not border then
  border = PB.Controls.MakeFrame(parent)
  for i,p in ipairs(pieces) do
   local t = PB.Controls.MakeTexture(border,"OVERLAY")
   border[i] = t
   t:SetTexture(path)
   t:SetTexCoord(p[2],p[3],p[4],p[5])
  end
 end
 local s,x,y = db.thickness,db.padding_x,db.padding_y
 local strata,level = parent:GetFrameStrata(),parent:GetFrameLevel()+2
 local texture = (style or db.style) == "celestial" and celestial or path
 local r,g,b,a = unpack(db.color)
 local c = render_cache[border]
 if c and c.target == target and c.parent == parent and c.s == s and c.x == x and c.y == y
  and c.strata == strata and c.level == level and c.texture == texture
  and c.r == r and c.g == g and c.b == b and c.a == a then
  if not border:IsShown() then border:Show() end
  return border
 end
 render_cache[border] = {target=target,parent=parent,s=s,x=x,y=y,strata=strata,level=level,texture=texture,r=r,g=g,b=b,a=a}
 border:SetFrameStrata(strata)
 border:SetFrameLevel(level)
 border:ClearAllPoints()
 border:SetPoint("TOPLEFT",target,"TOPLEFT",-x,y)
 border:SetPoint("BOTTOMRIGHT",target,"BOTTOMRIGHT",x,-y)
 for i,p in ipairs(pieces) do
  local t = border[i]
  t:ClearAllPoints()
  t:SetTexture(texture)
  t:SetTexCoord(p[2],p[3],p[4],p[5])
  t:SetVertexColor(unpack(db.color))
  if i <= 4 then
   t:SetSize(s,s)
   t:SetPoint(p[1],border,p[1])
  elseif i <= 6 then
   t:SetHeight(s)
   local side = p[1]
   t:SetPoint(side.."LEFT",border,side.."LEFT",s,0)
   t:SetPoint(side.."RIGHT",border,side.."RIGHT",-s,0)
  else
   t:SetWidth(s)
   local side = p[1]
   t:SetPoint("TOP"..side,border,"TOP"..side,0,-s)
   t:SetPoint("BOTTOM"..side,border,"BOTTOM"..side,0,s)
  end
  t:Show()
 end
 border:Show()
 return border
end
local function release(border)
 if border then
  render_cache[border] = nil
  for i,t in ipairs(border) do border[i] = t:Delete() end
  border:Delete()
 end
end
-- Masks are anchored to the full bar, never to the changing fill region.
local maskPath = [[Interface\AddOns\PitBull4\Forever\Modules\AncientDruidBorder\Masks\]]
local prediction_keys = {"incoming","player","hot","absorb","over_absorb","heal_absorb"}
local function unclip(state)
 if not state or not state.mask then return end
 for texture in pairs(state.masked or {}) do
  pcall(texture.RemoveMaskTexture,texture,state.mask)
 end
 state.mask:Hide()
 state.masked = nil
 state.addTexture = nil
 state.maskX,state.maskY = nil,nil
end
local function clip(state,target,settings,predictions)
 if not settings.clip_corners or not target.CreateMaskTexture then
  if state.masked then unclip(state) end
  return
 end
 local w,h = target:GetWidth(),target:GetHeight()
 if (issecretvalue and (issecretvalue(w) or issecretvalue(h))) or not w or not h or w<=0 or h<=0 then
  if state.masked then unclip(state) end
  return
 end
 local x=math.max(1,math.min(16,math.floor(settings.corner_size/w*64+0.5)))
 local y=math.max(1,math.min(16,math.floor(settings.corner_size/h*64+0.5)))
 if not state.masked or state.maskX ~= x or state.maskY ~= y then
  local ok=pcall(function()
   if not state.mask then
    target.AncientDruidCornerMask=target.AncientDruidCornerMask or target:CreateMaskTexture(nil,"ARTWORK")
    state.mask=target.AncientDruidCornerMask
   end
   state.mask:SetTexture(maskPath..x.."_"..y..".tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
   state.mask:SetAllPoints(target)
   state.mask:Show()
   state.maskX,state.maskY=x,y
  end)
  if not ok then unclip(state); return end
 end
 if not state.masked then
  state.masked={}
  state.addTexture = function(texture)
   local kind = type(texture)
   if (issecretvalue and issecretvalue(texture)) or (kind ~= "table" and kind ~= "userdata") then return end
   if state.masked[texture] or not texture.AddMaskTexture or not texture.RemoveMaskTexture then return end
   if pcall(texture.AddMaskTexture,texture,state.mask) then state.masked[texture]=true end
  end
 end
 -- Reconcile by texture identity, not fill width. Existing masks follow anchors.
 local wanted=state.wanted or {}
 state.wanted=wanted
 wipe(wanted)
 local function want(texture)
  local kind=type(texture)
  if (issecretvalue and issecretvalue(texture)) or (kind ~= "table" and kind ~= "userdata") then return end
  wanted[texture]=true
  state.addTexture(texture)
 end
 -- BetterStatusBar:GetStatusBarTexture returns a path, unlike native StatusBar.
 want(target.fg or (target.GetStatusBarTexture and target:GetStatusBarTexture()) or target.texture)
 want(target.bg)
 want(target.extra)
 want(target.extra2)
 if predictions then
  for _,key in ipairs(prediction_keys) do
   local bar=predictions[key]
   if bar and bar:GetParent()==target then want(bar:GetStatusBarTexture()) end
  end
 end
 for texture in pairs(state.masked) do
  if not wanted[texture] then
   pcall(texture.RemoveMaskTexture,texture,state.mask)
   state.masked[texture]=nil
  end
 end
end
local function updateCastIcon(frame, db)
 local active = frame.AncientDruidBarBorders
 if not active then return end
 local bar = frame.CastBar
 local target = bar and bar.icon
 local settings = db.CastIcon
 local state = active.CastIcon
 local enabled = db.all_elements or settings.enabled
 if state and (state.target ~= target or not enabled or not target:IsShown()) then
  release(state.border)
  active.CastIcon = nil
  state = nil
 end
 if target and enabled and target:IsShown() then
  local border = render(state and state.border,target,settings,bar,db.all_elements and db.all_style or nil)
  if not state then active.CastIcon = {target=target,border=border} end
 end
end
function M:UpdateFrame(frame)
 if not frame.force_show and (not frame.populated or not frame:IsVisible() or (not issecretvalue(frame.guid) and frame.guid == nil)) then
  return self:ClearFrame(frame)
 end
 local db = self:GetLayoutDB(frame)
 if db.unified then
  frame.AncientDruidBorder = render(frame.AncientDruidBorder,frame,db,frame.overlay or frame)
 else
  release(frame.AncientDruidBorder)
  frame.AncientDruidBorder = nil
 end
 local active = frame.AncientDruidBarBorders or {}
 frame.AncientDruidBarBorders = active
 for _,entry in ipairs(bars) do
  local id = entry[1]
  local target = frame[id]
  local settings = db[id]
  local state = active[id]
  local enabled = db.all_elements or settings.enabled
  if state and (state.target ~= target or not enabled) then
   unclip(state)
   release(state.border)
   active[id] = nil
   state = nil
  end
  if target and enabled then
   -- Parent to the full bar, so visibility and detached positioning follow it.
   local border = render(state and state.border,target,settings,target,db.all_elements and db.all_style or nil)
   if not state then state = {target=target,border=border}; active[id] = state end
   clip(state,target,settings,id == "HealthBar" and frame.VisualHealMidnight or nil)
  end
 end
 local bar = frame.CastBar
 if bar then
  bar.ArtBorderOwner = frame
  if not bar.ArtBorderIconHook and bar.SetIcon then
   hooksecurefunc(bar,"SetIcon",function(control)
    local owner = control.ArtBorderOwner
    if owner and owner.CastBar == control and owner.AncientDruidBarBorders and M:IsEnabled() then
     updateCastIcon(owner,M:GetLayoutDB(owner))
    end
   end)
   bar.ArtBorderIconHook = true
  end
 end
 updateCastIcon(frame,db)
 return false
end
function M:ReleaseBarBorder(frame, id)
 local active = frame.AncientDruidBarBorders
 if not active then return end
 local state = active[id]
 if state then
  unclip(state)
  release(state.border)
  active[id] = nil
 end
 if id == "CastBar" then
  local icon = active.CastIcon
  if icon then release(icon.border); active.CastIcon = nil end
  if frame.CastBar then frame.CastBar.ArtBorderOwner = nil end
 end
end
function M:ReleasePortraitBorder(frame)
 local active = frame.AncientDruidBarBorders
 if active and active.Portrait then
  unclip(active.Portrait)
  release(active.Portrait.border)
  active.Portrait = nil
 end
end
-- UnitFrame also invokes OnHide for logical unit disappearance.
function M:OnHide(frame)
 if not frame.force_show then self:ClearFrame(frame) end
end
function M:ClearFrame(frame)
 if frame.CastBar then frame.CastBar.ArtBorderOwner = nil end
 release(frame.AncientDruidBorder)
 frame.AncientDruidBorder = nil
 if frame.AncientDruidBarBorders then
  for _,state in pairs(frame.AncientDruidBarBorders) do unclip(state); release(state.border) end
  frame.AncientDruidBarBorders = nil
 end
 return false
end
M:SetLayoutOptionsFunction(function(self)
 local function db() return PB.Options.GetLayoutDB(self) end
 local function refresh()
  for frame in PB:IterateFramesForLayout(PB.Options.GetCurrentLayout()) do
   self:RefreshBarBorders(frame)
  end
 end
 local function options(getdb, toggle, label)
  local function range(key,name,lo,hi,order)
   return {type="range",name=name,min=lo,max=hi,step=1,order=order,
    get=function() return getdb()[key] end,
    set=function(info,v) getdb()[key]=v; refresh() end}
  end
  return {
   enabled={type="toggle",name=label,order=0,get=function() return getdb()[toggle] end,
    set=function(info,v) getdb()[toggle]=v; refresh() end},
   style={type="select",name="Border style",order=0.5,values={ancient="Ancient Druid",celestial="Celestial Balance"},get=function() return getdb().style or "ancient" end,set=function(_,v) getdb().style=v; refresh() end},
   thickness=range("thickness","Border size",2,32,1),
   padding_x=range("padding_x","Horizontal padding",-12,32,2),
   padding_y=range("padding_y","Vertical padding",-12,32,3),
   color={type="color",name="Color and opacity",hasAlpha=true,order=4,
    get=function() return unpack(getdb().color) end,
    set=function(info,r,g,b,a) getdb().color={r,g,b,a}; refresh() end}
  }
 end
 local result={"all_elements_group",{type="group",name="All individual elements",inline=true,order=0,args={
  enabled={type="toggle",name="Apply border to all elements",desc="Temporarily enables individual borders and uses the shared style. Does not change the entire frame border or individual saved settings.",order=0,get=function() return db().all_elements end,set=function(_,v) db().all_elements=v; refresh() end},
  style={type="select",name="Shared border style",order=1,values={ancient="Ancient Druid",celestial="Celestial Balance"},get=function() return db().all_style end,set=function(_,v) db().all_style=v; refresh() end}
 }},"unified_group",{type="group",name="Entire frame",inline=true,order=1,args=options(db,"unified","Enable entire frame border")}}
 for i,entry in ipairs(bars) do
  local id,label=entry[1],entry[2]
  result[#result+1]=id.."_group"
  local args=options(function() return db()[id] end,"enabled","Enable border")
  do
   args.clip_corners={type="toggle",name="Clipped corners",desc=id == "Portrait" and "Clips 2D and class portrait textures and the background. 3D models cannot be texture-masked." or nil,order=5,get=function() return db()[id].clip_corners end,set=function(_,v) db()[id].clip_corners=v; refresh() end}
   args.corner_size={type="range",name="Corner size",min=1,max=12,step=1,order=6,get=function() return db()[id].corner_size end,set=function(_,v) db()[id].corner_size=v; refresh() end}
  end
  result[#result+1]={type="group",name=label,inline=true,order=i+1,args=args}
 end
 result[#result+1]="cast_icon_group"
 result[#result+1]={type="group",name="Cast icon",inline=true,order=#bars+2,args=options(function() return db().CastIcon end,"enabled","Enable border")}
 return unpack(result)
end)
-- Layout changes include bars created or removed by their own event handlers.
function M:RefreshBarBorders(frame)
 if self:IsEnabled() and self:GetLayoutDB(frame).enabled and frame.populated then
  self:UpdateFrame(frame)
 else
  self:ClearFrame(frame)
 end
end
PB.AncientDruidBorderModule = M
