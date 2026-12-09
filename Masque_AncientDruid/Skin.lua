local MSQ = LibStub("Masque", true)
if not MSQ then return end
local texture = [[Interface\AddOns\Masque_AncientDruid\Border.tga]]
local function frame()
 return {Texture = texture, Width = 36, Height = 36,
  TexCoords = {0,1,0,1}, Color = {1,1,1,1},
  BlendMode = "BLEND", DrawLayer = "OVERLAY", DrawLevel = 0,
  UseStates = false, EmptyTexture = texture, EmptyColor = {1,1,1,1}}
end
local normal = frame()
normal.Pet = frame()
normal.Item = frame()
normal.Aura = frame()
MSQ:AddSkin("Ancient Druid", {
 Shape = "Square", Template = "Blizzard Classic", Authors = {"CustomDruidIcons"}, Version = "1.2",
 Icon = {Width = 34, Height = 34, TexCoords = {0.05,0.95,0.05,0.95}},
 Normal = normal,
 Backdrop = {Hide = true},
 Gloss = frame(),
})

-- Separate diagnostic skin: render the frame through Masque's Gloss region.
local gloss = frame()
gloss.DrawLevel = 5
MSQ:AddSkin("Ancient Druid - Gloss Test", {
 Shape = "Square", Template = "Blizzard Classic", Authors = {"CustomDruidIcons"}, Version = "1.2",
 Icon = {Width = 34, Height = 34, TexCoords = {0.05,0.95,0.05,0.95}},
 Normal = {Hide = true}, Backdrop = {Hide = true}, Gloss = gloss,
})


local function celestialFrame()
 local t = frame()
 t.Texture = [[Interface\AddOns\Masque_AncientDruid\Celestial.tga]]
 t.EmptyTexture = t.Texture
 return t
end
local cg = celestialFrame()
cg.DrawLevel = 5
local cn = celestialFrame()
cn.Pet = celestialFrame()
cn.Item = celestialFrame()
cn.Aura = celestialFrame()
MSQ:AddSkin("Celestial Balance", {
 Shape = "Square", Template = "Blizzard Classic", Authors = {"CustomDruidIcons"}, Version = "1.1",
 Icon = {Width = 34, Height = 34, TexCoords = {0.05,0.95,0.05,0.95}},
 Normal = cn, Backdrop = {Hide = true}, Gloss = cg,
})
local cg2 = celestialFrame()
cg2.DrawLevel = 5
MSQ:AddSkin("Celestial Balance - Gloss", {
 Shape = "Square", Template = "Blizzard Classic", Authors = {"CustomDruidIcons"}, Version = "1.1",
 Icon = {Width = 34, Height = 34, TexCoords = {0.05,0.95,0.05,0.95}},
 Normal = {Hide = true}, Backdrop = {Hide = true}, Gloss = cg2,
})
