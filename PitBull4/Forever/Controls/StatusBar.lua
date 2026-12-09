local StatusBar = {}
local function refresh_detached_background(control)
 local owner = control.PBDetachedBackgroundOwner
 local module = PitBull4.DetachedBackgroundModule
 if owner and module then module:RefreshDetached(owner) end
end

local function layout_icon(control)
	local icon = control.icon
	if not icon or not icon:IsShown() then return end

	if control.detached_icon then
		local side = control.detached_icon_side == "right" and "RIGHT" or "LEFT"
		local opposite = side == "LEFT" and "RIGHT" or "LEFT"
		icon:SetSize(control.detached_icon_size, control.detached_icon_size)
		icon:ClearAllPoints()
		icon:SetPoint(opposite, control, side, control.detached_icon_x, control.detached_icon_y)
		return
	end

	local vertical = control:GetOrientation() == "VERTICAL"
	local first = control.icon_position ~= control:GetReverseFill()
	local edge
	if vertical then
		edge = first and "BOTTOM" or "TOP"
	else
		edge = first and "LEFT" or "RIGHT"
	end

	local size = math.min(control:GetWidth(), control:GetHeight())
	icon:SetSize(size, size)
	icon:ClearAllPoints()
	icon:SetPoint(edge, control, edge)
end

function StatusBar:SetDetachedIcon(enabled, side, size, x, y)
	side, size, x, y = side or "left", size or 32, x or 0, y or 0
	if self.detached_icon == enabled and self.detached_icon_side == side and self.detached_icon_size == size
		and self.detached_icon_x == x and self.detached_icon_y == y then
		return
	end
	self.detached_icon = enabled
	self.detached_icon_side = side or "left"
	self.detached_icon_size = size or 32
	self.detached_icon_x = x or 0
	self.detached_icon_y = y or 0
	layout_icon(self)
 refresh_detached_background(self)
end

function StatusBar:SetIcon(value)
	local secret = issecretvalue(value)
	if not secret and not issecretvalue(self.icon_path) and value == self.icon_path then
		return
	end

	self.icon_path = value
	if not secret and value == nil then
		if self.icon then
			self.icon:Hide()
			self.icon:SetTexture(nil)
		end
 refresh_detached_background(self)
		return
	end

	if not self.icon then
		self.icon = self:CreateTexture(nil, "OVERLAY")
		self.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	end
	self.icon:SetTexture(value)
	self.icon:Show()
	layout_icon(self)
 refresh_detached_background(self)
end
function StatusBar:GetIcon()
	return self.icon_path
end

function StatusBar:SetIconPosition(value)
	if value == self.icon_position then
		return
	end

	self.icon_position = value
	layout_icon(self)
end
function StatusBar:GetIconPosition()
	return self.icon_position
end

function StatusBar:SetReverse(isReverseFill)
	if self.reverse == isReverseFill then
		return
	end

	self.reverse = isReverseFill
	self:SetReverseFill(isReverseFill)
	-- self:SetValue(self.value)
end
function StatusBar:GetReverse()
	return self:GetReverseFill()
end

function StatusBar:SetDeficit(deficit)
	if self.deficit == deficit then
		return
	end

	self.deficit = deficit
	-- self:SetValue(self.value)
end
function StatusBar:GetDeficit()
	return self.deficit
end

function StatusBar:SetBackgroundColor(r, g, b, a)
	if hasanysecretvalues(r, g, b, a) then
		self.bg:SetVertexColor(r, g, b, a)
	else
		self.bg:SetVertexColor(r or 0, g or 0, b or 0, a or 1)
	end
end
function StatusBar:GetBackgroundColor()
	return self.bg:GetVertexColor()
end

-- The value may be secret, so Lua can't size the background itself. Anchor it
-- to the native fill texture's leading edge instead: the client resizes the
-- fill, and the background covers only the remaining (empty) part.
local function anchor_bg(control)
	local bg = control.bg
	local fill = control:GetStatusBarTexture()
	local vertical = control:GetOrientation() == "VERTICAL"
	local reverse = control:GetReverseFill()
	-- SetStatusBarTexture can be called every cast/health update. The native
	-- fill region already moves the background via its existing anchors.
	if control.pb4_bg_anchored and control.pb4_bg_fill == fill
		and control.pb4_bg_vertical == vertical and control.pb4_bg_reverse == reverse then
		return
	end
	bg:ClearAllPoints()
	control.pb4_bg_anchored = true
	control.pb4_bg_fill, control.pb4_bg_vertical, control.pb4_bg_reverse = fill, vertical, reverse
	if not fill then
		bg:SetAllPoints(control)
		return
	end
	if vertical and not reverse then -- fills from the bottom
		bg:SetPoint("TOPLEFT", control, "TOPLEFT")
		bg:SetPoint("BOTTOMRIGHT", fill, "TOPRIGHT")
	elseif vertical then -- fills from the top
		bg:SetPoint("TOPLEFT", fill, "BOTTOMLEFT")
		bg:SetPoint("BOTTOMRIGHT", control, "BOTTOMRIGHT")
	elseif reverse then -- fills from the right
		bg:SetPoint("TOPLEFT", control, "TOPLEFT")
		bg:SetPoint("BOTTOMRIGHT", fill, "BOTTOMLEFT")
	else -- fills from the left
		bg:SetPoint("TOPLEFT", fill, "TOPRIGHT")
		bg:SetPoint("BOTTOMRIGHT", control, "BOTTOMRIGHT")
	end
end

PitBull4.Controls.MakeNewControlType("StatusBar", "StatusBar", function(control)
	-- onCreate
	control:EnableMouse(false)
	control:SetMinMaxValues(0, 1)

	local control_bg = PitBull4.Controls.MakeTexture(control, "BACKGROUND")
	control.bg = control_bg

	for k,v in pairs(StatusBar) do
		control[k] = v
	end

	anchor_bg(control)
	hooksecurefunc(control, "SetStatusBarTexture", anchor_bg)
	hooksecurefunc(control, "SetOrientation", anchor_bg)
	hooksecurefunc(control, "SetReverseFill", anchor_bg)
	hooksecurefunc(control, "SetOrientation", layout_icon)
	hooksecurefunc(control, "SetReverseFill", layout_icon)
	control:HookScript("OnSizeChanged", layout_icon)
end, function(control)
	-- onRetrieve
	control.pb4_bg_anchored = nil
	anchor_bg(control)
end, function(control)
 control.PBDetachedBackgroundOwner = nil
 if control.PBDetachedBackground then control.PBDetachedBackground:Hide() end
 if control.PBDetachedIconBackground then control.PBDetachedIconBackground:Hide() end
	control:SetIcon(nil)
	control:SetDetachedIcon(false)
end)
