-- ollie tag lock (Delta Executor) v10 - TEMA ANO NOVO + TAGS + MODO BATATA + VARAR
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local rgb = Color3.fromRGB

-- cor <-> hex sem depender de Color3:ToHex / Color3.fromHex (alguns executores de celular falham)
local function colorToHex(c)
	return string.format("%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end
local function hexToColor(h)
	if type(h) ~= "string" or not h:match("^%x%x%x%x%x%x$") then return nil end
	return rgb(tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16))
end

-- ===================== CONFIG SALVA =====================
local CONFIG_FILE = "OllieConfig.json"
local cfg = {}
if isfile and readfile and isfile(CONFIG_FILE) then
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CONFIG_FILE)) end)
	if ok and type(data) == "table" then cfg = data end
end
local pendingSkin = type(cfg.skin) == "string" and cfg.skin or nil

local SMALL_SCALE = 0.6
local smallName = cfg.small == true

-- limpa a execução anterior (primeiro desconecta tudo, depois restaura)
local env = getgenv()
for _, c in ipairs(env.OllieConns or {}) do pcall(function() c:Disconnect() end) end
local conns = {}
env.OllieConns = conns
local token = {}
env.OllieTagLockToken = token
for _, n in ipairs({"OllieCleanSync", "OllieCleanSkin", "OllieCleanDance", "OllieCleanVisuals", "OllieCleanOthers",
	"OllieCleanTrail", "OllieCleanGems", "OllieCleanPunch", "OllieCleanAutoPunch", "OllieCleanTheme", "OllieCleanName",
	"OllieCleanVarar", "OllieCleanAutoVarar"}) do
	if env[n] then pcall(env[n]) end
end

local function destroyOld(parent)
	if not parent then return end
	for _, n in ipairs({"OllieNameMenu", "OllieSecondPunchGui", "BlockDashPassGui", "OllieAutoVararUI", "OllieVararPicker"}) do
		local o = parent:FindFirstChild(n)
		if o then o:Destroy() end
	end
end
destroyOld(CoreGui)
destroyOld(PlayerGui)
pcall(function() if gethui then destroyOld(gethui()) end end)

local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(conns, c)
	return c
end

local V = {}        -- getters de estado (cada seção registra o seu)
local CLOSERS = {}  -- funções de limpeza ao fechar o menu
local active = {}   -- efeitos ligados (modo batata)

-- ===================== TAGS =====================
local TAG_W = {
	{"Sem", "none", rgb(180, 180, 180), "", 0.9},
	{"[W]", "W1", rgb(200, 160, 255), ' <font color="#c8a0ff" size="%d"><b>[ W ]</b></font>', 0.9},
	{"[W W]", "W2", rgb(200, 160, 255), ' <font color="#c8a0ff" size="%d"><b>[ W W ]</b></font>', 0.9},
	{"[W]x3", "W3", rgb(200, 160, 255), ' <font color="#c8a0ff" size="%d"><b>[ W W W ]</b></font>', 0.9},
	{"[W]x4", "W4", rgb(200, 160, 255), ' <font color="#c8a0ff" size="%d"><b>[ W W W W ]</b></font>', 0.9},
}
local TAG_O = {
	{"Sem", "none", rgb(180, 180, 180), "", 0.5},
	{"[PRO]", "PRO", rgb(255, 220, 0), ' <font color="#ffdc00" size="%d"><b>[PRO]</b></font>', 0.5},
	{"[Owner]", "Owner", rgb(255, 60, 60), ' <font color="#ff3232" size="%d"><b>[Owner]</b></font>', 0.5},
	{"[GOAT]", "GOAT", rgb(255, 60, 60), ' <font color="#ff3232" size="%d"><b>[GOAT]</b></font>', 0.5},
}
local tagById = {}
for _, group in ipairs({TAG_W, TAG_O}) do
	for _, t in ipairs(group) do tagById[t[2]] = t end
end
local function isW(id) return type(id) == "string" and id:match("^W%d$") ~= nil end

local wMode = (isW(cfg.wTag) and tagById[cfg.wTag]) and cfg.wTag or "none"
local oMode = (type(cfg.otherTag) == "string" and tagById[cfg.otherTag] and not isW(cfg.otherTag)) and cfg.otherTag or "none"
if cfg.wTag == nil and cfg.otherTag == nil and type(cfg.tagMode) == "string" then -- migra config antiga
	if isW(cfg.tagMode) and tagById[cfg.tagMode] then wMode = cfg.tagMode
	elseif tagById[cfg.tagMode] then oMode = cfg.tagMode end
end

local function tagMarkup(id, size)
	local t = tagById[id]
	if not t or t[4] == "" then return "" end
	return t[4]:format(math.max(1, math.floor(size * t[5])))
end
local function tagsText(size)
	return tagMarkup(wMode, size) .. tagMarkup(oMode, size)
end

local colors = {
	rgb(255, 255, 255), rgb(0, 255, 255), rgb(0, 200, 255), rgb(0, 140, 255), rgb(40, 60, 255),
	rgb(170, 0, 255), rgb(200, 150, 255), rgb(255, 0, 255), rgb(255, 80, 180),
	rgb(255, 40, 40), rgb(140, 0, 0), rgb(255, 140, 0), rgb(255, 190, 80), rgb(255, 230, 0),
	rgb(0, 255, 100), rgb(0, 150, 60), rgb(150, 150, 160), rgb(20, 20, 20),
}
local currentColor = hexToColor(cfg.color) or rgb(255, 255, 255)
local rainbow = cfg.rainbow == true
local function rainbowColor() return Color3.fromHSV((os.clock() * 0.25) % 1, 0.8, 1) end
local customName = type(cfg.name) == "string" and cfg.name or nil

-- ===================== SISTEMA DE NOMES =====================
local function set(obj, prop, value)
	if obj[prop] ~= value then obj[prop] = value end
end
local function setAttr(o, n, v)
	if o:GetAttribute(n) ~= v then o:SetAttribute(n, v) end
end
local function clean(t) return (tostring(t):gsub("<[^>]*>", "")) end
local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function baseName(raw)
	local t = clean(raw)
	t = t:gsub("%s*%[ [W ]+ %]", ""):gsub("%s*%[PRO%]", ""):gsub("%s*%[Owner%]", ""):gsub("%s*%[GOAT%]", "")
	return (t:gsub("^%s+", ""):gsub("%s+$", ""))
end

local weak = {__mode = "k"}
local billLabels = setmetatable({}, weak)
local known = setmetatable({}, weak)
local hooked = setmetatable({}, weak)
local noobParts = setmetatable({}, weak)
local selfSaved = {}
local considerSkin -- definida na seção de skins

local function track(d, fromGui)
	if d:IsA("TextLabel") then
		if d:FindFirstAncestorOfClass("BillboardGui") then billLabels[d] = true end
	elseif d:IsA("MeshPart") then
		if d.Name == "BonecoNoob" then noobParts[d] = true end
		if not fromGui and considerSkin then considerSkin(d) end
	end
end
for _, root in ipairs({workspace, PlayerGui, ReplicatedStorage}) do
	local fromGui = root == PlayerGui
	connect(root.DescendantAdded, function(d) track(d, fromGui) end)
	connect(root.DescendantRemoving, function(d) billLabels[d] = nil noobParts[d] = nil end)
end

local function labelPlayer(label)
	local board = label:FindFirstAncestorOfClass("BillboardGui")
	if not board then return nil end
	local m = board.Adornee or board.Parent
	while m and m ~= game do
		if m:IsA("Model") then
			local p = Players:GetPlayerFromCharacter(m)
			if p then return p end
		end
		m = m.Parent
	end
	return nil
end

local groupCache, groupTime = {}, 0
local function groupsNow()
	local now = os.clock()
	if now - groupTime < 0.6 then return groupCache end
	groupTime = now
	local by = {}
	for label in pairs(billLabels) do
		if label.Parent and not label:FindFirstAncestor("OllieSyncInfo") then
			local p = labelPlayer(label)
			if p then
				local t = by[p]
				if not t then t = {} by[p] = t end
				t[#t + 1] = label
			end
		end
	end
	groupCache = by
	return by
end
local function labelsOf(p) return groupsNow()[p] or {} end

local function resolveName(p)
	local labels = labelsOf(p)
	local pool, hide = {}, true
	local dn, un = p.DisplayName, p.Name
	for _, v in ipairs(labels) do
		if known[v] then
			pool[#pool + 1] = v
		else
			local txt = clean(v.Text)
			if txt:find(dn, 1, true) or txt:find(un, 1, true) then pool[#pool + 1] = v end
		end
	end
	local keeper
	if #pool == 0 then
		hide = false
		for _, v in ipairs(labels) do
			local txt = clean(v.Text)
			if txt:match("%S") and not txt:match("^[%d%s%p]*$") then
				if not keeper or v.AbsoluteSize.Y > keeper.AbsoluteSize.Y then keeper = v end
			end
		end
		if keeper then pool = {keeper} end
	else
		for _, v in ipairs(pool) do
			if v:GetAttribute("OllieKeeper") then keeper = v break end
		end
		if not keeper then
			for _, v in ipairs(pool) do
				if not keeper or v.AbsoluteSize.Y > keeper.AbsoluteSize.Y then keeper = v end
			end
		end
	end
	for _, v in ipairs(pool) do setAttr(v, "OllieKeeper", v == keeper) end
	return pool, keeper, hide
end

local function claim(v)
	known[v] = true
	if v:GetAttribute("OllieOrig") == nil then
		local b = baseName(v.Text)
		if b ~= "" then v:SetAttribute("OllieOrig", b) end
	end
end

local function gameNameOf(p)
	local _, keeper = resolveName(p)
	if keeper then
		local o = keeper:GetAttribute("OllieOrig")
		if o and o ~= "" then return o end
		local t = baseName(keeper.Text)
		if t ~= "" then return t end
	end
	return p.DisplayName
end

local function wantedText(label, size)
	local name = customName or label:GetAttribute("OllieOrig") or LocalPlayer.DisplayName
	return esc(name) .. tagsText(size)
end

local function enforce(label)
	if label:GetAttribute("OllieHidden") then
		set(label, "Visible", false)
		return
	end
	local size = label:GetAttribute("OllieSize")
	if not size then
		size = label.TextScaled and math.floor(label.TextBounds.Y) or label.TextSize
		if size <= 0 then size = 14 end
		label:SetAttribute("OllieSize", size)
	end
	local shown = smallName and math.max(1, math.floor(size * SMALL_SCALE)) or size
	set(label, "RichText", true)
	set(label, "TextScaled", false)
	set(label, "TextSize", shown)
	set(label, "Visible", true)
	set(label, "TextTransparency", 0)
	set(label, "TextStrokeTransparency", 0.35)
	set(label, "TextColor3", currentColor)
	set(label, "Text", wantedText(label, shown))
end

local function hook(label)
	if hooked[label] then return end
	hooked[label] = true
	for _, prop in ipairs({"Text", "TextColor3", "TextSize", "TextScaled", "Visible"}) do
		connect(label:GetPropertyChangedSignal(prop), function() enforce(label) end)
	end
end

local function applyName()
	local pool, keeper, hide = resolveName(LocalPlayer)
	for _, label in ipairs(pool) do
		claim(label)
		if not selfSaved[label] then
			selfSaved[label] = {
				Text = label.Text, RichText = label.RichText, TextScaled = label.TextScaled, TextSize = label.TextSize,
				TextColor3 = label.TextColor3, Visible = label.Visible,
				TextStrokeTransparency = label.TextStrokeTransparency, TextTransparency = label.TextTransparency,
			}
		end
		setAttr(label, "OllieHidden", hide and label ~= keeper)
		hook(label)
		enforce(label)
	end
end

local function restoreSelfLabels()
	for label, o in pairs(selfSaved) do
		pcall(function() for k, v in pairs(o) do label[k] = v end end)
		pcall(function() label:SetAttribute("OllieHidden", nil) label:SetAttribute("OllieSize", nil) end)
	end
	selfSaved = {}
end
env.OllieCleanName = restoreSelfLabels

local shrunk = false
local function shrinkOthers()
	if not smallName and not shrunk then return end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer then
			local _, v = resolveName(p)
			if v then
				local base = v:GetAttribute("OllieBase")
				if not base and smallName then
					base = v.TextScaled and math.floor(v.TextBounds.Y) or v.TextSize
					if base and base > 0 then
						v:SetAttribute("OllieBase", base)
						v:SetAttribute("OllieScaled", v.TextScaled)
					else
						base = nil
					end
				end
				if base then
					set(v, "TextScaled", (not smallName) and (v:GetAttribute("OllieScaled") == true))
					set(v, "TextSize", smallName and math.max(1, math.floor(base * SMALL_SCALE)) or base)
				end
			end
		end
	end
	shrunk = smallName
end

-- ===================== MENU (TEMA ANO NOVO) =====================
local ACCENT = rgb(255, 196, 56)
local ACCENT2 = rgb(120, 170, 255)
local GOLD = rgb(255, 214, 120)
local BG_PANEL = rgb(14, 14, 28)
local BG_BTN = rgb(28, 28, 48)
local BG_BTN_HOVER = rgb(52, 50, 82)
local TXT_DIM = rgb(200, 200, 220)
local SEL_BG = rgb(122, 90, 20)
local WHITE = rgb(255, 255, 255)
local GREEN = rgb(0, 255, 100)
local RED = rgb(255, 100, 100)

local gui = Instance.new("ScreenGui")
gui.Name = "OllieNameMenu"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
do
	local target = CoreGui
	pcall(function() if gethui then target = gethui() or CoreGui end end)
	local okp = pcall(function() gui.Parent = target end)
	if not okp or not gui.Parent then gui.Parent = PlayerGui end
end

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function round(o, r) make("UICorner", {CornerRadius = UDim.new(0, r or 8)}, o) return o end
local function tween(o, props, t)
	TweenService:Create(o, TweenInfo.new(t or 0.14, Enum.EasingStyle.Quad), props):Play()
end
local function themeSeq()
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, ACCENT), ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(1, ACCENT2),
	})
end

local W, H = 480, 420
local BAR_H = 38
local main = round(make("Frame", {
	Size = UDim2.fromOffset(W, H), Position = UDim2.fromOffset(20, 50),
	BackgroundColor3 = rgb(16, 15, 24), BackgroundTransparency = 0.03,
	BorderSizePixel = 0, Active = true, ClipsDescendants = true,
}, gui), 16)
make("UIGradient", {Rotation = 90, Color = ColorSequence.new(rgb(24, 26, 66), rgb(6, 6, 14))}, main)
local mainStroke = make("UIStroke", {Color = WHITE, Transparency = 0.3, Thickness = 1.8}, main)
make("UIGradient", {Rotation = 45, Color = themeSeq()}, mainStroke)
make("UIScale", {Scale = 0.75}, main)
main.Visible = false

-- brilhos de fogos no menu (só anima com o menu aberto e sem modo batata)
do
	local snow = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Active = false}, main)
	for _ = 1, 8 do
		local f = make("TextLabel", {
			Text = "✦", Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1,
			TextColor3 = ({GOLD, WHITE, ACCENT2, rgb(255, 120, 200)})[math.random(1, 4)], TextTransparency = 0.35, TextSize = math.random(8, 16),
			Font = Enum.Font.Gotham, Position = UDim2.fromOffset(-30, -30),
		}, snow)
		local function fall()
			if env.OllieTagLockToken ~= token or not f.Parent then return end
			if not main.Visible or active.batata then
				f.Position = UDim2.fromOffset(-30, -30)
				task.delay(1, fall)
				return
			end
			local x = math.random(0, W - 12)
			f.Position = UDim2.fromOffset(x, -18)
			local tw = TweenService:Create(f, TweenInfo.new(math.random(45, 90) / 10, Enum.EasingStyle.Linear),
				{Position = UDim2.fromOffset(x + math.random(-30, 30), H + 10)})
			tw.Completed:Connect(fall)
			tw:Play()
		end
		task.delay(math.random() * 6, fall)
	end
end

local bar = make("Frame", {Size = UDim2.new(1, 0, 0, BAR_H), BackgroundTransparency = 1, Active = true}, main)
round(make("Frame", {
	Size = UDim2.fromOffset(4, 16), Position = UDim2.fromOffset(14, 11), BackgroundColor3 = ACCENT2,
	BorderSizePixel = 0,
}, bar), 2)
make("TextLabel", {
	Size = UDim2.new(1, -110, 1, 0), Position = UDim2.fromOffset(26, 0), BackgroundTransparency = 1,
	Text = "prime dash menu  ·  by ohick  🎆 Final Year Edition 2027", TextColor3 = WHITE, Font = Enum.Font.GothamBold,
	TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
}, bar)
local barLine = make("Frame", {
	Size = UDim2.new(1, -24, 0, 2), Position = UDim2.fromOffset(12, BAR_H - 1),
	BackgroundColor3 = WHITE, BackgroundTransparency = 0.35, BorderSizePixel = 0,
}, main)
make("UIGradient", {Color = themeSeq()}, barLine)

local function button(text, parent, pos, size, color, bg, nohover)
	local base = bg or BG_BTN
	local b = round(make("TextButton", {
		Text = text, Position = pos, Size = size, TextColor3 = color,
		BackgroundColor3 = base, BorderSizePixel = 0, AutoButtonColor = false,
		Font = Enum.Font.GothamMedium, TextSize = 13,
	}, parent), 9)
	if not bg then
		make("UIStroke", {Color = WHITE, Transparency = 0.93, Thickness = 1}, b)
		if not nohover then
			connect(b.MouseEnter, function() tween(b, {BackgroundColor3 = BG_BTN_HOVER}) end)
			connect(b.MouseLeave, function() tween(b, {BackgroundColor3 = base}) end)
		end
	end
	return b
end

local function paintBtn(b, text, on)
	b.Text = text .. (on and ": ON" or ": OFF")
	b.TextColor3 = on and GREEN or WHITE
end

local function scrollList(parent)
	local list = make("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, ScrollBarImageColor3 = ACCENT,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, parent)
	make("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, list)
	return list
end

local function textBox(parent, width, placeholder, color)
	local box = round(make("TextBox", {
		Size = UDim2.fromOffset(width, 34), BackgroundColor3 = BG_BTN, BorderSizePixel = 0,
		PlaceholderText = placeholder, PlaceholderColor3 = rgb(140, 120, 125), Text = "", ClearTextOnFocus = false,
		TextColor3 = color, Font = Enum.Font.GothamMedium, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent), 9)
	make("UIPadding", {PaddingLeft = UDim.new(0, 12)}, box)
	make("UIStroke", {Color = ACCENT, Transparency = 0.6}, box)
	return box
end

local minBtn = button("-", bar, UDim2.new(1, -66, 0, 8), UDim2.fromOffset(26, 22), rgb(220, 220, 230))
local closeBtn = button("×", bar, UDim2.new(1, -34, 0, 8), UDim2.fromOffset(26, 22), RED)

local body = make("Frame", {Size = UDim2.new(1, 0, 1, -BAR_H), Position = UDim2.fromOffset(0, BAR_H), BackgroundTransparency = 1}, main)

local SIDE_W = 112
local sidebar = round(make("Frame", {
	Size = UDim2.new(0, SIDE_W, 1, -20), Position = UDim2.fromOffset(10, 10),
	BackgroundColor3 = BG_PANEL, BackgroundTransparency = 0.12, BorderSizePixel = 0,
}, body), 12)
make("UIStroke", {Color = WHITE, Transparency = 0.9}, sidebar)

local CW = W - SIDE_W - 10 - 10 - 12
local CH = H - BAR_H - 20
local content = make("Frame", {
	Size = UDim2.fromOffset(CW, CH), Position = UDim2.fromOffset(SIDE_W + 22, 10), BackgroundTransparency = 1,
}, body)

local PG = {}
for _, k in ipairs({"name", "skin", "trail", "dance", "gem", "other"}) do
	PG[k] = make("Frame", {Size = UDim2.fromOffset(CW, CH), BackgroundTransparency = 1, Visible = false}, content)
end

local function sectionLabel(text, parent, y)
	return make("TextLabel", {
		Text = text, Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(200, 14), BackgroundTransparency = 1,
		TextColor3 = GOLD, Font = Enum.Font.GothamBold, TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

do -- abas
	local pages = {PG.name, PG.skin, PG.trail, PG.dance, PG.gem, PG.other}
	local tabButtons, tabInds = {}, {}
	local function openTab(n)
		for i, page in ipairs(pages) do
			local on = i == n
			page.Visible = on
			tween(tabButtons[i], {
				BackgroundColor3 = on and SEL_BG or BG_BTN,
				TextColor3 = on and WHITE or TXT_DIM,
			})
			tabInds[i].Visible = on
		end
	end
	for i, text in ipairs({"Nome", "Skins", "Rastros", "Danças", "Gemas", "Outros"}) do
		local b = button(text, sidebar, UDim2.new(0, 8, 0, 8 + (i - 1) * 38), UDim2.new(1, -16, 0, 33), TXT_DIM, nil, true)
		b.TextXAlignment = Enum.TextXAlignment.Left
		make("UIPadding", {PaddingLeft = UDim.new(0, 16)}, b)
		tabInds[i] = round(make("Frame", {
			Size = UDim2.fromOffset(3, 18), Position = UDim2.new(0, -10, 0.5, -9),
			BackgroundColor3 = ACCENT2, BorderSizePixel = 0, Visible = false,
		}, b), 2)
		tabButtons[i] = b
		connect(b.MouseButton1Click, function() openTab(i) end)
	end
	openTab(1)
end

-- ---------- aba Nome ----------
do
	local namePage = PG.name
	local nameBox = textBox(namePage, CW - 96, "Nome e Enter", WHITE)
	connect(nameBox.FocusLost, function()
		local text = nameBox.Text:sub(1, 30):gsub("[<>&]", "")
		customName = text ~= "" and text or nil
		applyName()
	end)

	local smallBtn = button("", namePage, UDim2.fromOffset(CW - 90, 0), UDim2.fromOffset(90, 34), WHITE)
	smallBtn.TextSize = 11
	paintBtn(smallBtn, "Pequeno", smallName)
	connect(smallBtn.MouseButton1Click, function()
		smallName = not smallName
		paintBtn(smallBtn, "Pequeno", smallName)
		applyName()
		shrinkOthers()
	end)

	local wBtns, oBtns = {}, {}
	local function paintGroup(btns, selected)
		for id, b in pairs(btns) do
			local st = b:FindFirstChildOfClass("UIStroke")
			local on = id == selected
			st.Color = on and ACCENT2 or WHITE
			st.Transparency = on and 0 or 0.93
			st.Thickness = on and 2 or 1
		end
	end
	local function paintTags() paintGroup(wBtns, wMode) paintGroup(oBtns, oMode) end

	sectionLabel("TAG W", namePage, 40)
	for i, t in ipairs(TAG_W) do
		local b = button(t[1], namePage, UDim2.fromOffset((i - 1) * 68, 54), UDim2.fromOffset(62, 28), t[3])
		wBtns[t[2]] = b
		connect(b.MouseButton1Click, function() wMode = t[2] paintTags() applyName() end)
	end
	sectionLabel("OUTRA TAG (só 1)", namePage, 88)
	for i, t in ipairs(TAG_O) do
		local b = button(t[1], namePage, UDim2.fromOffset((i - 1) * 86, 102), UDim2.fromOffset(78, 28), t[3])
		oBtns[t[2]] = b
		connect(b.MouseButton1Click, function() oMode = t[2] paintTags() applyName() end)
	end

	sectionLabel("COR DO NOME", namePage, 138)
	local function swatch(index, bg)
		local b = button("", namePage, UDim2.fromOffset(index % 10 * 33, 154 + math.floor(index / 10) * 34), UDim2.fromOffset(28, 28), bg, bg)
		b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
		return b
	end
	for i, color in ipairs(colors) do
		local b = swatch(i - 1, color)
		make("UIStroke", {Color = WHITE, Transparency = 0.8}, b)
		connect(b.MouseButton1Click, function() rainbow = false currentColor = color applyName() end)
	end
	local rainbowBtn = swatch(#colors, WHITE)
	make("UIGradient", {Rotation = 45, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(255, 0, 0)), ColorSequenceKeypoint.new(0.25, rgb(255, 230, 0)),
		ColorSequenceKeypoint.new(0.5, rgb(0, 255, 100)), ColorSequenceKeypoint.new(0.75, rgb(0, 140, 255)),
		ColorSequenceKeypoint.new(1, rgb(255, 0, 255)),
	})}, rainbowBtn)
	connect(rainbowBtn.MouseButton1Click, function() rainbow = true end)

	task.spawn(function()
		while env.OllieTagLockToken == token do
			if rainbow then
				currentColor = rainbowColor()
				applyName()
			end
			task.wait(rainbow and 0.15 or 0.5)
		end
	end)

	nameBox.Text = customName or ""
	paintTags()
end

-- ===================== SKINS =====================
do
	local skinPage = PG.skin
	local chosenSkin
	local applied = {}
	local ghost = cfg.ghost == true
	local GHOST_T = 0.6
	local ghostSaved = {}

	local function restoreGhost()
		for target, t in pairs(ghostSaved) do
			if target.Parent then target.Transparency = t end
		end
		ghostSaved = {}
	end

	local function refreshGhost()
		if not ghost or chosenSkin then restoreGhost() return end
		local char = LocalPlayer.Character
		if not char then return end
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("MeshPart") and d.Name:match("^Boneco") and ghostSaved[d] == nil and not applied[d] then
				ghostSaved[d] = d.Transparency
			end
		end
	end

	local function restore(target)
		local data = applied[target]
		if not data then return end
		data.clone:Destroy()
		if target.Parent then target.Transparency = data.oldT end
		applied[target] = nil
	end

	local function removeSkin()
		for target in pairs(applied) do restore(target) end
	end
	env.OllieCleanSkin = function() removeSkin() restoreGhost() end

	local function isOtherPlayer(obj)
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer and p.Character and obj:IsDescendantOf(p.Character) then return true end
		end
		return false
	end

	local function findTargets()
		local targets = {}
		local char = LocalPlayer.Character
		if char then
			for _, d in ipairs(char:GetDescendants()) do
				if d:IsA("MeshPart") and d.Name:match("^Boneco") then targets[d] = true end
			end
		end
		for d in pairs(noobParts) do
			if d.Parent and not isOtherPlayer(d) then targets[d] = true end
		end
		return targets
	end

	local function dress(target)
		if applied[target] then return end
		local clone = chosenSkin:Clone()
		local bones = {}
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") then
				d:Destroy()
			elseif d:IsA("Bone") then
				local original = target:FindFirstChild(d.Name, true)
				if original and original:IsA("Bone") then bones[d] = original end
			end
		end
		local inWorld = target:IsDescendantOf(workspace)
		local offset = CFrame.new(0, (clone.Size.Y - target.Size.Y) / 2, 0)
		clone.Name = "OllieSkin"
		clone.Anchored, clone.CanCollide, clone.CanTouch, clone.Massless = not inWorld, false, false, true
		clone.Transparency = 0
		clone.CFrame = target.CFrame * offset
		if inWorld then make("WeldConstraint", {Part0 = target, Part1 = clone}, clone) end
		clone.Parent = target.Parent
		local oldT = ghostSaved[target] or target.Transparency
		ghostSaved[target] = nil
		applied[target] = {clone = clone, oldT = oldT, bones = bones, offset = offset, inWorld = inWorld}
	end

	local function refreshSkins()
		if not chosenSkin then return end
		local targets = findTargets()
		for target, data in pairs(applied) do
			if not targets[target] or data.clone.Parent ~= target.Parent then restore(target) end
		end
		for target in pairs(targets) do dress(target) end
	end

	local function choose(skin)
		removeSkin()
		chosenSkin = skin
		refreshSkins()
	end

	connect(RunService.PreSimulation, function()
		for target, data in pairs(applied) do
			target.Transparency = 1
			data.clone.Transparency = ghost and GHOST_T or 0
			if not data.inWorld then data.clone.CFrame = target.CFrame * data.offset end
			for copy, original in pairs(data.bones) do
				copy.Transform = original.Transform
			end
		end
		if ghost then
			for target in pairs(ghostSaved) do target.Transparency = GHOST_T end
		end
	end)

	task.spawn(function()
		while env.OllieTagLockToken == token do
			refreshSkins()
			refreshGhost()
			task.wait(1)
		end
	end)

	local list = scrollList(skinPage)

	local names = {
		BonecoEmberCookie = "Ember Cookie", BonecoRoyalNutcracker = "Royal Nutcracker", BonecoSnowbandit = "Snow Bandit",
		BonecoNoobListrado = "Noob Listrado", BonecoNoobMacacao = "Noob Macacão", BonecoNoobMoletom = "Noob Moletom",
		BonecoNoobNatal = "Noob Natal", BonecoNinjaRelampago = "Ninja Relâmpago", BonecoNinjaSombras = "Ninja das Sombras",
		BonecoSamurai = "Samurai", BonecoPiloto = "Piloto", BonecoBoxeador = "Boxeador", BonecoPalhaco = "Palhaço",
		BonecoHomemCorvo = "Homem Corvo", BonecoCraque = "Craque", BonecoGhostyface = "Ghostyface",
		BonecoMascarado = "Mascarado", BonecoMumia = "Múmia", BonecoSurfista = "Surfista",
		BonecoTubaraoSelvagem = "Tubarão Selvagem", BonecoNadador = "Nadador", BonecoMergulhador = "Mergulhador",
		BonecoGuardaVidas = "Guarda-Vidas", BonecoSurfistaMulher = "Surfista Mulher", BonecoLencoPreto = "Lenço Preto",
		BonecoLencoBranco = "Lenço Branco", BonecoLencoFina = "Lenço Fina", BonecoConjuntoFlores = "Conjunto Flores",
		BonecoEncapuzado = "Encapuzado", BonecoFunkeiro = "Funkeiro", Ninja = "Ninja", TungTungSahur = "Tung Tung Sahur",
		Regata = "San Andreas (Regata)", BonecoSoldadinho = "Soldadinho", BonecoSoldadinhoShiny = "Soldadinho Shiny",
		BonecoBoxeadorPreto = "Boxeador Preto", BonecoBoxeadorPretoShiny = "Boxeador Preto Shiny",
		BonecoSombraHolo = "Sombra Holo", BonecoV23Vestido = "V23 Vestido", BonecoV23Teste = "V23 Teste",
	}

	local added = {}
	local forceSkins = {"Ninja", "TungTungSahur", "Regata", "TungTung"}

	local ghostBtn = button("", list, UDim2.new(), UDim2.new(1, -8, 0, 32), WHITE)
	paintBtn(ghostBtn, "Skin invisível", ghost)
	connect(ghostBtn.MouseButton1Click, function()
		ghost = not ghost
		if not ghost then restoreGhost() end
		refreshGhost()
		paintBtn(ghostBtn, "Skin invisível", ghost)
	end)

	local original = button("Skin original", list, UDim2.new(), UDim2.new(1, -8, 0, 32), RED)
	connect(original.MouseButton1Click, function() pendingSkin = nil choose(nil) end)

	local function addSkinButton(mesh, forceName, display)
		local key = forceName or mesh.Name
		if added[key] then return end
		added[key] = true
		mesh.Archivable = true
		local copy = mesh:Clone()
		copy.Name = key -- salva e sincroniza pelo id do catálogo
		local label = display or names[key] or key:gsub("^Boneco", "")
		local b = button(label, list, UDim2.new(), UDim2.new(1, -8, 0, 32), WHITE)
		b.TextTruncate = Enum.TextTruncate.AtEnd
		connect(b.MouseButton1Click, function() pendingSkin = nil choose(copy) end)
		if pendingSkin and copy.Name == pendingSkin then
			pendingSkin = nil
			choose(copy)
		end
	end

	considerSkin = function(d)
		local n = d.Name
		if n:match("^Boneco") and n ~= "BonecoNoob" then addSkinButton(d) end
		for _, search in ipairs(forceSkins) do
			if n == search or (search == "TungTung" and n == "TungTung_Sahur") then
				addSkinButton(d, search == "TungTung" and "TungTungSahur" or search)
			end
		end
	end

	-- todas as skins do catálogo do jogo (as novas entram sozinhas)
	local function loadCatalog()
		local factory = ReplicatedStorage:FindFirstChild("PrimeDashFactory")
		local module = factory and factory:FindFirstChild("CharacterCatalog")
		local templates = factory and factory:FindFirstChild("CharacterTemplates")
		if not (module and templates) then return end
		local ok, catalog = pcall(require, module)
		if not ok or type(catalog) ~= "table" or type(catalog.skins) ~= "table" then return end
		for _, item in ipairs(catalog.skins) do
			local folder = item.id ~= "BonecoNoob" and templates:FindFirstChild(item.id)
			local mesh = folder and (folder:IsA("MeshPart") and folder or folder:FindFirstChildWhichIsA("MeshPart", true))
			if mesh then addSkinButton(mesh, item.id, item.name) end
		end
	end
	loadCatalog()

	V.skin = function() return chosenSkin and chosenSkin.Name or pendingSkin end
	V.ghost = function() return ghost end
	CLOSERS[#CLOSERS + 1] = function()
		chosenSkin = nil
		removeSkin()
		ghost = false
		restoreGhost()
	end
end

-- ===================== RASTROS (atributos do jogador) =====================
local function attrChoice(attr, saved)
	local chosen = (type(saved) == "string" or type(saved) == "number") and saved or nil
	local original = LocalPlayer:GetAttribute(attr)
	local function enforceIt()
		if chosen and LocalPlayer:GetAttribute(attr) ~= chosen then LocalPlayer:SetAttribute(attr, chosen) end
	end
	local function remove()
		if chosen then
			chosen = nil
			LocalPlayer:SetAttribute(attr, original)
		end
	end
	connect(LocalPlayer:GetAttributeChangedSignal(attr), function()
		if chosen then enforceIt() else original = LocalPlayer:GetAttribute(attr) end
	end)
	enforceIt()
	CLOSERS[#CLOSERS + 1] = remove
	return {
		get = function() return chosen end,
		pick = function(v) chosen = v enforceIt() end,
		remove = remove,
	}
end

do
	local trail = attrChoice("SGTrail", cfg.trail)
	env.OllieCleanTrail = trail.remove
	local trails = {
		{"Pegadas de Água", "Agua", rgb(64, 165, 255)},
		{"Areia Dourada", "AreiaDourada", rgb(232, 168, 37)},
		{"Neve Fofa", "NeveFofa", rgb(150, 205, 255)},
		{"Pegadas de Dinheiro", "Dinheiro", rgb(96, 190, 80)},
		{"Rastro original", nil, RED},
	}
	local btns = {}
	local function paint()
		for j, b in ipairs(btns) do
			b.Text = trails[j][1] .. ((trail.get() and trails[j][2] == trail.get()) and " ✓" or "")
		end
	end
	for i, t in ipairs(trails) do
		local b = button(t[1], PG.trail, UDim2.fromOffset(0, (i - 1) * 46), UDim2.fromOffset(CW, 38), t[3])
		btns[i] = b
		connect(b.MouseButton1Click, function()
			if t[2] then trail.pick(t[2]) else trail.remove() end
			paint()
		end)
	end
	paint()
	V.trail = trail.get
end

-- ===================== DIAMANTES (só visual) =====================
do
	local gemText = type(cfg.gems) == "string" and cfg.gems or nil
	local gemLabels = {}

	local function matches(obj, list)
		while obj and not obj:IsA("ScreenGui") do
			local n = obj.Name:lower()
			for _, w in ipairs(list) do
				if n:find(w, 1, true) then return true end
			end
			obj = obj.Parent
		end
		return false
	end

	local function updateGems()
		if not gemText then return end
		for _, d in ipairs(PlayerGui:GetDescendants()) do
			if d:IsA("TextLabel") and not gemLabels[d] and d.Text:match("^%s*[%d%.,]+%s*$")
				and not d:FindFirstAncestorWhichIsA("GuiButton")
				and matches(d, {"diam", "gem"})
				and not matches(d, {"price", "preco", "buy", "comprar", "pack", "card", "item"}) then
				gemLabels[d] = d.Text
			end
		end
		for label in pairs(gemLabels) do set(label, "Text", gemText) end
	end

	local function removeGems()
		gemText = nil
		for label, text in pairs(gemLabels) do label.Text = text end
		gemLabels = {}
	end
	env.OllieCleanGems = removeGems

	local gemBox = textBox(PG.gem, CW, "Quantidade e Enter (só visual)", rgb(0, 255, 255))
	connect(gemBox.FocusLost, function()
		local digits = gemBox.Text:gsub("%D", ""):sub(1, 9)
		if digits == "" then removeGems() return end
		gemText = digits:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
		updateGems()
	end)
	local gemReset = button("Saldo original", PG.gem, UDim2.fromOffset(0, 46), UDim2.fromOffset(CW, 38), RED)
	connect(gemReset.MouseButton1Click, function() gemBox.Text = "" removeGems() end)

	task.spawn(function()
		while env.OllieTagLockToken == token do
			updateGems()
			task.wait(1.5)
		end
	end)

	V.gems = function() return gemText end
	CLOSERS[#CLOSERS + 1] = removeGems
	if gemText then gemBox.Text = (gemText:gsub("%D", "")) end
end

-- ===================== BASE DOS EFEITOS =====================
local saved = {}
local keepAlive = {}

local function change(group, obj, prop, value)
	local g = saved[group]
	if not g then g = setmetatable({}, {__mode = "k"}) saved[group] = g end
	local ok, cur = pcall(function() return obj[prop] end)
	if not ok or (cur == value and value ~= nil) then return end
	local data = g[obj]
	if not data then data = {} g[obj] = data end
	if data[prop] == nil then
		data[prop] = cur
		if prop == "Parent" then
			local k = keepAlive[group]
			if not k then k = {} keepAlive[group] = k end
			k[#k + 1] = obj
		end
	end
	pcall(function() obj[prop] = value end)
end

local function restoreGroup(group)
	for obj, data in pairs(saved[group] or {}) do
		for prop, value in pairs(data) do
			pcall(function() obj[prop] = value end)
		end
	end
	saved[group] = nil
	keepAlive[group] = nil
end

-- personagens e skins nunca perdem textura
local function protected(d)
	local a = d
	while a and a ~= workspace and a ~= game do
		if a.Name:match("^Boneco") or a.Name:match("^Ollie") then return true end
		if a:IsA("Model") then
			if a:FindFirstChildOfClass("Humanoid") then return true end
			if Players:GetPlayerFromCharacter(a) then return true end
		end
		a = a.Parent
	end
	return false
end

-- ===================== OUTROS: MODO BATATA / FPS-PING / VARAR =====================
do
	local otherPage = PG.other
	local showPerf = false
	local gray = rgb(150, 150, 150)
	local batataGen = 0

	local function batataSky()
		change("batata", Lighting, "GlobalShadows", false)
		for _, d in ipairs(Lighting:GetChildren()) do
			if d:IsA("Sky") and d.Name ~= "OllieGraySky" then
				change("batata", d, "Parent", nil)
			elseif d:IsA("PostEffect") then
				change("batata", d, "Enabled", false)
			end
		end
		if not Lighting:FindFirstChild("OllieGraySky") then
			make("Sky", {Name = "OllieGraySky", StarCount = 0, CelestialBodiesShown = false}, Lighting)
		end
		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			local clouds = terrain:FindFirstChildOfClass("Clouds")
			if clouds then change("batata", clouds, "Enabled", false) end
			change("batata", terrain, "Decoration", false)
		end
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if not atm then atm = make("Atmosphere", {Name = "OllieAtmos"}, Lighting) end
		change("batata", atm, "Color", gray)
		change("batata", atm, "Decay", gray)
		change("batata", atm, "Density", 0.3)
		change("batata", atm, "Offset", 0)
		change("batata", atm, "Glare", 0)
		change("batata", atm, "Haze", 10) -- haze alto deixa o céu todo cinza
	end

	local function potato(d)
		if not d.Parent or protected(d) then return end
		if d:IsA("BasePart") then
			if d:IsA("Terrain") then return end
			if d:IsA("MeshPart") then change("batata", d, "TextureID", "") end
			change("batata", d, "MaterialVariant", "")
			change("batata", d, "Material", Enum.Material.SmoothPlastic)
			change("batata", d, "Reflectance", 0)
			change("batata", d, "CastShadow", false)
		elseif d:IsA("SurfaceAppearance") then
			change("batata", d, "Parent", nil)
		elseif d:IsA("Decal") or d:IsA("Texture") then
			change("batata", d, "Transparency", 1)
		elseif d:IsA("SpecialMesh") then
			change("batata", d, "TextureId", "")
		elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Fire")
			or d:IsA("Smoke") or d:IsA("Sparkles") then
			change("batata", d, "Enabled", false)
		end
	end

	local function batataOn()
		if active.batata then return end
		active.batata = true
		batataGen = batataGen + 1
		local gen = batataGen
		batataSky()
		task.spawn(function()
			local i = 0
			for _, d in ipairs(workspace:GetDescendants()) do
				if gen ~= batataGen then return end
				potato(d)
				i = i + 1
				if i % 200 == 0 then task.wait() end
			end
		end)
	end

	local function batataOff()
		active.batata = nil
		batataGen = batataGen + 1
		restoreGroup("batata")
		for _, n in ipairs({"OllieAtmos", "OllieGraySky"}) do
			local o = Lighting:FindFirstChild(n)
			if o then o:Destroy() end
		end
	end

	connect(workspace.DescendantAdded, function(d)
		if active.batata then task.defer(function() if active.batata then potato(d) end end) end
	end)
	task.spawn(function()
		while env.OllieTagLockToken == token do
			if active.batata then batataSky() end
			task.wait(2)
		end
	end)

	-- ---------- FPS / PING (conta quadros só quando está visível) ----------
	local perf = round(make("TextLabel", {
		Name = "OlliePerf", Size = UDim2.fromOffset(160, 24), Position = UDim2.new(1, -170, 0, 8),
		BackgroundColor3 = rgb(14, 14, 18), BackgroundTransparency = 0.25, BorderSizePixel = 0,
		TextColor3 = GREEN, Font = Enum.Font.GothamBold, TextSize = 12, Text = "FPS --  |  -- ms",
		Visible = false, ZIndex = 10,
	}, gui), 8)
	make("UIStroke", {Color = ACCENT, Transparency = 0.5}, perf)

	local perfConn
	local function setPerf(on)
		showPerf = on
		perf.Visible = on
		if perfConn then perfConn:Disconnect() perfConn = nil end
		if not on then return end
		local frames, acc = 0, 0
		perfConn = connect(RunService.RenderStepped, function(dt)
			frames = frames + 1
			acc = acc + dt
			if acc < 0.5 then return end
			local fps = math.floor(frames / acc + 0.5)
			frames, acc = 0, 0
			local ok, ping = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
			perf.Text = "FPS " .. fps .. "  |  " .. (ok and (math.floor(ping + 0.5) .. " ms") or "?? ms")
			perf.TextColor3 = fps >= 50 and GREEN or (fps >= 30 and rgb(255, 220, 0) or rgb(255, 80, 80))
		end)
	end

	-- ---------- VARAR MAIS FÁCIL ----------
	local TARGET_NAME = "LocalMovingWalls"
	local vararEnabled = false
	local vararSaved, vararTouched = {}, {}
	local vararLast = 0
	local vararDescConn

	local function isCharacterPart(d)
		local a = d
		while a and a ~= workspace and a ~= game do
			if a:IsA("Model") and a:FindFirstChildOfClass("Humanoid") then return true end
			a = a.Parent
		end
		return false
	end

	local function inTargetContainer(d)
		local a = d
		while a and a ~= workspace do
			if a.Name == TARGET_NAME then return true end
			a = a.Parent
		end
		return false
	end

	local function processVararPart(d)
		if not d:IsA("BasePart") or isCharacterPart(d) or vararSaved[d] then return end
		vararSaved[d] = {cc = d.CanCollide, ct = d.CanTouch, cq = d.CanQuery}
		pcall(function()
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end)
		if getconnections then
			local ok, cs = pcall(getconnections, d.Touched)
			if ok and cs and #cs > 0 then
				vararTouched[d] = {}
				for _, c in ipairs(cs) do
					table.insert(vararTouched[d], c)
					pcall(function() c:Disable() end)
				end
			end
		end
	end

	local function scanVarar()
		task.spawn(function()
			local n = 0
			for _, d in ipairs(workspace:GetDescendants()) do
				if not vararEnabled then break end
				if d:IsA("BasePart") and inTargetContainer(d) then processVararPart(d) end
				n = n + 1
				if n % 500 == 0 then task.wait() end
			end
		end)
	end

	local function restoreVarar()
		for part, data in pairs(vararSaved) do
			pcall(function()
				if part.Parent then
					part.CanCollide, part.CanTouch, part.CanQuery = data.cc, data.ct, data.cq
				end
			end)
		end
		for _, list in pairs(vararTouched) do
			for _, c in ipairs(list) do pcall(function() c:Enable() end) end
		end
		vararSaved, vararTouched = {}, {}
	end

	connect(RunService.Heartbeat, function()
		if not vararEnabled then return end
		local now = os.clock()
		if now - vararLast < 0.4 then return end
		vararLast = now
		for part in pairs(vararSaved) do
			if not part.Parent then
				vararSaved[part] = nil
			else
				if part.CanCollide then pcall(function() part.CanCollide = false end) end
				if part.CanTouch then pcall(function() part.CanTouch = false end) end
				if part.CanQuery then pcall(function() part.CanQuery = false end) end
			end
		end
	end)

	local function vararOn()
		if vararEnabled then return end
		vararEnabled = true
		scanVarar()
		vararDescConn = connect(workspace.DescendantAdded, function(d)
			if vararEnabled and d:IsA("BasePart") then
				task.defer(function()
					if vararEnabled and inTargetContainer(d) then processVararPart(d) end
				end)
			end
		end)
	end

	local function vararOff()
		vararEnabled = false
		if vararDescConn then vararDescConn:Disconnect() vararDescConn = nil end
		restoreVarar()
	end

	env.OllieCleanVarar = vararOff

	local function removeOthers()
		batataOff()
		vararOff()
		setPerf(false)
	end
	env.OllieCleanOthers = removeOthers
	CLOSERS[#CLOSERS + 1] = removeOthers

	local batataBtn = button("", otherPage, UDim2.fromOffset(0, 0), UDim2.fromOffset(CW, 38), WHITE)
	local perfBtn = button("", otherPage, UDim2.fromOffset(0, 46), UDim2.fromOffset(CW, 38), WHITE)
	local vararBtn = button("", otherPage, UDim2.fromOffset(0, 92), UDim2.fromOffset(CW, 38), WHITE)

	-- aparecer para outros usuários do script (opcional)
	V.shareOn = cfg.share ~= false
	local shareBtn = button("", otherPage, UDim2.fromOffset(0, 138), UDim2.fromOffset(CW, 38), WHITE)
	shareBtn.TextSize = 11
	paintBtn(shareBtn, "Configurações aparecem para outros usuários", V.shareOn)
	connect(shareBtn.MouseButton1Click, function()
		V.shareOn = not V.shareOn
		paintBtn(shareBtn, "Configurações aparecem para outros usuários", V.shareOn)
	end)

	connect(batataBtn.MouseButton1Click, function()
		if active.batata then batataOff() else batataOn() end
		paintBtn(batataBtn, "Modo batata", active.batata)
	end)
	connect(perfBtn.MouseButton1Click, function()
		setPerf(not showPerf)
		paintBtn(perfBtn, "Mostrar FPS/Ping", showPerf)
	end)
	connect(vararBtn.MouseButton1Click, function()
		if vararEnabled then vararOff() else vararOn() end
		paintBtn(vararBtn, "Varar Mais Fácil", vararEnabled)
	end)

	V.perf = function() return showPerf end
	V.varar = function() return vararEnabled end

	if cfg.perf then setPerf(true) end
	if cfg.clay then batataOn() end
	if cfg.varar then vararOn() end

	paintBtn(batataBtn, "Modo batata", active.batata)
	paintBtn(perfBtn, "Mostrar FPS/Ping", showPerf)
	paintBtn(vararBtn, "Varar Mais Fácil", vararEnabled)
end

-- ===================== DANÇAS =====================
do
	local dance = attrChoice("SGEmote", cfg.dance)
	env.OllieCleanDance = dance.remove
	local danceList = scrollList(PG.dance)

	local function danceButton(text, color, fn)
		local b = button(text, danceList, UDim2.new(), UDim2.new(1, -8, 0, 32), color)
		connect(b.MouseButton1Click, fn)
	end
	danceButton("Dança original", RED, dance.remove)

	local found = false
	for _, m in ipairs(ReplicatedStorage:GetDescendants()) do
		local n = m.Name:lower()
		if not found and m:IsA("ModuleScript") and n:find("catalog") and (n:find("emote") or n:find("dance")) then
			local ok, catalog = pcall(require, m)
			if ok and type(catalog) == "table" and type(catalog.Items) == "table" then
				for _, item in ipairs(catalog.Items) do
					found = true
					danceButton(item.name or item.id, rgb(255, 220, 0), function() dance.pick(item.id) end)
				end
			end
		end
	end

	if not found then
		danceButton("Copiar lista para o Claude", rgb(0, 255, 255), function()
			local out = {"SGEmote = " .. tostring(LocalPlayer:GetAttribute("SGEmote"))}
			for _, m in ipairs(ReplicatedStorage:GetDescendants()) do
				local n = m.Name:lower()
				if n:find("emote") or n:find("dance") or n:find("danca") then
					table.insert(out, m.ClassName .. " " .. m:GetFullName())
				end
			end
			if setclipboard then setclipboard(table.concat(out, "\n")) end
		end)
	end

	V.dance = dance.get
end

-- ===================== ARRASTAR + BOLINHA FLUTUANTE =====================
do
	local function isPress(input)
		return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
	end

	local bubble = make("ImageButton", {
		Name = "OllieBubble", Size = UDim2.fromOffset(48, 48), Position = UDim2.fromOffset(20, 50),
		BackgroundColor3 = BG_PANEL, Image = "rbxassetid://80111391725123",
		ScaleType = Enum.ScaleType.Crop, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 20,
	}, gui)
	round(bubble, 24)
	make("UIStroke", {Color = ACCENT2, Thickness = 2, Transparency = 0.1}, bubble)

	local function draggable(handle, target, onTap)
		local drag, start, startPos, moved
		connect(handle.InputBegan, function(input)
			if isPress(input) then
				drag, start, startPos, moved = input, input.Position, target.Position, false
			end
		end)
		connect(UIS.InputChanged, function(input)
			if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseMovement) then
				local d = input.Position - start
				if d.Magnitude > 6 then moved = true end
				if moved then
					target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
				end
			end
		end)
		connect(UIS.InputEnded, function(input)
			if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseButton1) then
				drag = nil
				if not moved and onTap then onTap() end
			end
		end)
	end

	draggable(bar, main)
	draggable(bubble, bubble, function()
		main.Position = bubble.Position
		main.Visible = true
		bubble.Visible = false
	end)
	connect(minBtn.MouseButton1Click, function()
		bubble.Position = main.Position
		main.Visible = false
		bubble.Visible = true
	end)

	connect(closeBtn.MouseButton1Click, function()
		env.OllieTagLockToken = nil
		if env.OllieCleanSync then pcall(env.OllieCleanSync) end
		smallName = false
		shrinkOthers()
		for _, fn in ipairs(CLOSERS) do pcall(fn) end
		for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
		restoreSelfLabels()
		gui:Destroy()
	end)
end

-- loop leve dos nomes
task.spawn(function()
	while env.OllieTagLockToken == token do
		applyName()
		shrinkOthers()
		task.wait(0.75)
	end
end)

-- scan inicial único (em lotes)
task.spawn(function()
	local n = 0
	for _, root in ipairs({workspace, PlayerGui, ReplicatedStorage}) do
		local fromGui = root == PlayerGui
		for _, d in ipairs(root:GetDescendants()) do
			track(d, fromGui)
			n = n + 1
			if n % 2000 == 0 then task.wait() end
		end
	end
end)

applyName()

-- ===================== SALVAMENTO AUTOMÁTICO =====================
local function getState()
	return {
		name = customName, wTag = wMode, otherTag = oMode, color = colorToHex(currentColor), rainbow = rainbow,
		small = smallName, ghost = V.ghost(), skin = V.skin(),
		trail = V.trail(), dance = V.dance(), gems = V.gems(),
		clay = active.batata == true, perf = V.perf(), share = V.shareOn,
		varar = V.varar(),
	}
end

task.spawn(function()
	local last
	while env.OllieTagLockToken == token do
		if writefile then
			local ok, json = pcall(function() return HttpService:JSONEncode(getState()) end)
			if ok and json ~= last then
				last = json
				pcall(writefile, CONFIG_FILE, json)
			end
		end
		task.wait(3)
	end
end)

-- ===================== SINCRONIZAÇÃO =====================
;(function()
	local API_KEY = "AIzaSyASd3i8c9egqZa63MJ0fLzNR9KIyHdFQZo"
	local DB = "https://keysohick-default-rtdb.firebaseio.com"
	local Http = HttpService
	local request = request or http_request
	if not request then warn("Ollie Sync: executor sem request()") return end

	local remotes, cache, miss = {}, {}, {}

	local function template(name)
		if cache[name] then return cache[name] end
		if miss[name] and os.clock() < miss[name] then return nil end
		local factory = ReplicatedStorage:FindFirstChild("PrimeDashFactory")
		local templates = factory and factory:FindFirstChild("CharacterTemplates")
		local folder = templates and templates:FindFirstChild(name)
		local fromTemplate = folder and folder:FindFirstChildWhichIsA("MeshPart", true)
		for _, s in ipairs({ReplicatedStorage, workspace}) do
			local d = fromTemplate or s:FindFirstChild(name, true)
			if d and d:IsA("MeshPart") then
				d.Archivable = true
				cache[name] = d:Clone()
				return cache[name]
			end
		end
		miss[name] = os.clock() + 15
		return nil
	end

	local function dropSkin(r)
		for target, data in pairs(r.skins) do
			data.clone:Destroy()
			if target.Parent then target.Transparency = data.oldT end
		end
		r.skins = {}
	end

	local function dropLabels(r)
		for _, c in ipairs(r.hooks) do c:Disconnect() end
		r.hooks = {}
		for label, o in pairs(r.labels) do
			pcall(function() for k, v in pairs(o) do label[k] = v end end)
		end
		r.labels = {}
	end

	local function remove(id)
		local r = remotes[id]
		if not r then return end
		dropSkin(r)
		dropLabels(r)
		for t, oldT in pairs(r.hidden) do if t.Parent then t.Transparency = oldT end end
		r.hidden = {}
		if r.info then r.info:Destroy() end
		for attr, old in pairs(r.attrs) do r.player:SetAttribute(attr, old.v) end
		remotes[id] = nil
	end

	local function clean2()
		for id in pairs(remotes) do remove(id) end
	end
	env.OllieCleanSync = clean2

	local function paint(r, v)
		if not r.state or not r.labels[v] then return end
		if not v.Parent then r.labels[v] = nil return end
		if v ~= r.keeper then
			if r.hide then set(v, "Visible", false) end
			return
		end
		local base = v:GetAttribute("OllieBase") or 14
		local size = smallName and math.max(1, math.floor(base * SMALL_SCALE)) or base
		local s = r.state
		local name = (s.name ~= "" and s.name) or v:GetAttribute("OllieOrig") or r.player.DisplayName
		set(v, "TextScaled", (not smallName) and (v:GetAttribute("OllieScaled") == true))
		set(v, "TextSize", size)
		set(v, "RichText", true)
		set(v, "Visible", true)
		set(v, "TextColor3", hexToColor(s.color) or WHITE)
		set(v, "Text", '<font color="#' .. s.color .. '">' .. esc(name) .. '</font>' .. tagMarkup(s.tag, size) .. tagMarkup(s.tag2, size))
	end

	local function applyTag(r)
		local pool, keeper, hide = resolveName(r.player)
		r.keeper, r.hide = keeper, hide
		for _, v in ipairs(pool) do
			if not r.labels[v] then
				claim(v)
				if not v:GetAttribute("OllieBase") then
					local base = v.TextScaled and math.floor(v.TextBounds.Y) or v.TextSize
					v:SetAttribute("OllieBase", base > 0 and base or 14)
					v:SetAttribute("OllieScaled", v.TextScaled)
				end
				r.labels[v] = {Text = v.Text, TextColor3 = v.TextColor3, RichText = v.RichText, Visible = v.Visible,
					TextSize = v:GetAttribute("OllieBase"), TextScaled = v:GetAttribute("OllieScaled") == true}
				for _, prop in ipairs({"Text", "TextColor3", "Visible", "TextSize", "TextScaled"}) do
					table.insert(r.hooks, v:GetPropertyChangedSignal(prop):Connect(function() paint(r, v) end))
				end
			end
		end
		for v in pairs(r.labels) do paint(r, v) end
	end

	local function bonecos(r, char)
		local now = os.clock()
		if r.bc and r.bcChar == char and now - r.bcT < 2 then return r.bc end
		local list = {}
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("MeshPart") and d.Name:match("^Boneco") then list[#list + 1] = d end
		end
		r.bc, r.bcChar, r.bcT = list, char, now
		return list
	end

	local function applySkin(r, char)
		local skin = r.state.skin ~= "" and template(r.state.skin)
		for target, data in pairs(r.skins) do
			if not skin or data.name ~= r.state.skin or not target:IsDescendantOf(char) or not data.clone.Parent then
				dropSkin(r)
				break
			end
		end
		if not skin then return end
		for _, target in ipairs(bonecos(r, char)) do
			if target.Parent and not r.skins[target] then
				local c, bones = skin:Clone(), {}
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") then
						d:Destroy()
					elseif d:IsA("Bone") then
						local o = target:FindFirstChild(d.Name, true)
						if o and o:IsA("Bone") then bones[d] = o end
					end
				end
				c.Name = "OllieRemoteSkin"
				c.Anchored, c.CanCollide, c.CanTouch, c.Massless = false, false, false, true
				c.Transparency = 0
				c.CFrame = target.CFrame * CFrame.new(0, (c.Size.Y - target.Size.Y) / 2, 0)
				make("WeldConstraint", {Part0 = target, Part1 = c}, c)
				c.Parent = target.Parent
				local oldT = r.hidden[target] or target.Transparency
				r.hidden[target] = nil
				r.skins[target] = {clone = c, oldT = oldT, bones = bones, name = r.state.skin}
			end
		end
	end

	local function applyInvis(r, char)
		if r.state.invis ~= "1" then
			for t, oldT in pairs(r.hidden) do if t.Parent then t.Transparency = oldT end end
			r.hidden = {}
			return
		end
		for _, t in ipairs(bonecos(r, char)) do
			if t.Parent and not r.skins[t] then
				if r.hidden[t] == nil then r.hidden[t] = t.Transparency end
				t.Transparency = 1
			end
		end
	end

	local function applyAttr(r, attr, value)
		local old = r.attrs[attr]
		if value ~= "" then
			if not old then r.attrs[attr] = {v = r.player:GetAttribute(attr)} end
			if r.player:GetAttribute(attr) ~= value then r.player:SetAttribute(attr, value) end
		elseif old then
			r.player:SetAttribute(attr, old.v)
			r.attrs[attr] = nil
		end
	end

	local function applyInfo(r, char)
		local head = char:FindFirstChild("Head")
		if not head then return end
		if r.state.fx == "" then
			if r.info then r.info:Destroy() r.info = nil end
			return
		end
		if not r.info or r.info.Parent ~= head then
			if r.info then r.info:Destroy() end
			r.info = make("BillboardGui", {
				Name = "OllieSyncInfo", Size = UDim2.fromOffset(220, 20),
				StudsOffset = Vector3.new(0, 3.2, 0), AlwaysOnTop = false, MaxDistance = 60,
			}, head)
			make("TextLabel", {
				Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextSize = 11,
				Font = Enum.Font.GothamMedium, TextColor3 = rgb(0, 255, 255), TextStrokeTransparency = 0.4,
			}, r.info)
		end
		set(r.info:FindFirstChildOfClass("TextLabel"), "Text", r.state.fx)
	end

	local function myState()
		local dance = V.dance()
		return {
			tag = wMode, tag2 = oMode, name = customName or "", color = colorToHex(currentColor), skin = V.skin() or "",
			trail = V.trail() or "", dance = dance and tostring(dance) or "",
			gems = V.gems() or "", fx = active.batata and "🥔" or "", rainbow = rainbow and "1" or "",
			invis = V.ghost() and "1" or "",
		}
	end

	connect(RunService.PreSimulation, function()
		for _, r in pairs(remotes) do
			local hide = r.state and r.state.invis == "1"
			for target, data in pairs(r.skins) do
				target.Transparency = 1
				data.clone.Transparency = hide and 1 or 0
				for copy, o in pairs(data.bones) do copy.Transform = o.Transform end
			end
		end
	end)

	local function call(method, url, body)
		local ok, res = pcall(request, {Url = url, Method = method,
			Headers = {["Content-Type"] = "application/json"}, Body = body and Http:JSONEncode(body)})
		if not ok or not res then return nil end
		if res.StatusCode ~= 200 then return nil, res.StatusCode end
		local good, data = pcall(Http.JSONDecode, Http, res.Body)
		return good and data or nil, 200
	end

	local function clear(v, pattern)
		return (type(v) == "string" and #v <= 40 and v:match(pattern)) and v or ""
	end

	local function cleanName(v)
		if type(v) ~= "string" or #v > 40 then return "" end
		v = v:gsub("[^%w _\128-\244]", ""):sub(1, 30)
		local _, digits = v:gsub("%d", "")
		return (digits <= 4 and utf8.len(v)) and v or ""
	end

	local function sanitize(s)
		local color = clear(s.color, "^%x%x%x%x%x%x$")
		local fx = type(s.fx) == "string" and #s.fx <= 30 and s.fx or ""
		fx = (fx:gsub("[%w%p%s]", ""))
		return {name = cleanName(s.name), tag = clear(s.tag, "^%w+$"), tag2 = clear(s.tag2, "^%w+$"),
			color = color ~= "" and color or "FFFFFF",
			skin = clear(s.skin, "^[%w_]+$"),
			trail = clear(s.trail, "^%a+$"), dance = clear(s.dance, "^[%w_%-]+$"),
			gems = clear(s.gems, "^[%d%.]+$"), fx = fx, rainbow = clear(s.rainbow, "^1$"),
			invis = clear(s.invis, "^1$")}
	end

	task.spawn(function()
		while env.OllieTagLockToken == token do
			for _, r in pairs(remotes) do
				if r.state and r.state.rainbow == "1" then
					r.state.color = colorToHex(rainbowColor())
					for v in pairs(r.labels) do pcall(paint, r, v) end
				end
			end
			task.wait(0.2)
		end
	end)

	local room = DB .. "/rooms/" .. game.JobId
	local myId = tostring(LocalPlayer.UserId)

	task.spawn(function()
		local published = true -- apaga sobra antiga se começar desligado
		local offset = 0       -- diferença entre o relógio do servidor e o do aparelho
		while env.OllieTagLockToken == token do
			local auth = env.OllieFbAuth
			if not auth then
				auth = call("POST", "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" .. API_KEY,
					{returnSecureToken = true})
				env.OllieFbAuth = auth
			end
			if auth then
				local q = ".json?auth=" .. auth.idToken
				local code
				if V.shareOn then
					local sent
					sent, code = call("PUT", room .. "/" .. myId .. q,
						{uid = auth.localId, t = {[".sv"] = "timestamp"}, state = myState()})
					if sent and type(sent.t) == "number" then
						offset = sent.t - os.time() * 1000
						published = true
					end
				elseif published then
					local _, delCode = call("DELETE", room .. "/" .. myId .. q)
					code = delCode
					if delCode == 200 then published = false end
				end
				local all, getCode = call("GET", room .. q)
				if code == 401 or getCode == 401 then env.OllieFbAuth = nil end
				if getCode == 200 and env.OllieTagLockToken == token then
					local now, seen = os.time() * 1000 + offset, {}
					for id, u in pairs(all or {}) do
						local p = Players:GetPlayerByUserId(tonumber(id) or 0)
						if p and p ~= LocalPlayer and type(u.state) == "table" and now - (u.t or 0) < 12000 then
							local n = p.UserId
							seen[n] = true
							remotes[n] = remotes[n] or {player = p, skins = {}, labels = {}, attrs = {}, hooks = {}, hidden = {}}
							remotes[n].state = sanitize(u.state)
						end
					end
					for id in pairs(remotes) do if not seen[id] then remove(id) end end
				end
			end
			task.wait(3)
		end
	end)

	task.spawn(function()
		while env.OllieTagLockToken == token do
			for _, r in pairs(remotes) do
				local char = r.player.Character
				if char and r.state then
					pcall(function()
						applyTag(r)
						applySkin(r, char)
						applyInvis(r, char)
						applyInfo(r, char)
						applyAttr(r, "SGTrail", r.state.trail)
						applyAttr(r, "SGEmote", r.state.dance)
					end)
				end
			end
			task.wait(1)
		end
		clean2()
	end)
end)()