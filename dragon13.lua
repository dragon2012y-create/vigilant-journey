---------------------------------------------------------------
-- โลกของเป๊ปซี่ UI
-- PC: กด RShift เพื่อเปิด/ปิด UI
-- มือถือ: แตะ 3 นิ้วพร้อมกัน 2 ครั้ง เพื่อเปิด/ปิด UI
---------------------------------------------------------------
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local isMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
local FONT = Enum.Font.Code
local TITLE = "โลกของเป๊ปซี่"
local LIB_VERSION = "0.36"
local TAP_MAX_TIME = 0.35
local TAP_MAX_MOVE = 20
local DOUBLE_TAP_GAP = 0.5
local DEFAULT_WALKSPEED = 16
local DEFAULT_JUMPPOWER = 50

-- สีที่ปรับได้ (key, ชื่อที่แสดง, ค่าเริ่มต้น R G B)
local COLOR_DEFS = {
	{ "Main", "สีหลัก", 215, 30, 30 },
	{ "Background", "พื้นหลัง", 20, 20, 20 },
	{ "Border", "เส้นขอบ", 58, 58, 58 },
	{ "Box", "กล่องปุ่ม", 30, 30, 30 },
	{ "Text", "ตัวอักษร", 175, 175, 175 },
	{ "White", "ตัวอักษรเด่น", 225, 225, 225 },
}

-- สีปัจจุบันที่ใช้วาด UI
local C = {}
-- ค่า RGB ของแต่ละสี + สถานะสีรุ้ง
local COL = {}
for _, d in ipairs(COLOR_DEFS) do
	COL[d[1]] = { r = d[3], g = d[4], b = d[5], rainbow = false }
	C[d[1]] = Color3.fromRGB(d[3], d[4], d[5])
end
local selectedKey = "Main"

-- สถานะของแต่ละฟังชั่น (เก็บไว้ตอนสร้าง UI ใหม่)
local F = {
	Speed = { on = false, value = 50 },
	NoClip = { on = false },
	InfJump = { on = false },
	JumpHeight = { on = false, value = 100 },
	Fly = { on = false, value = 50 },
	Farm = { on = false, value = 50 },
	AutoGun = { on = false },
	AntiFling = { on = true },
	FlingSheriff = { on = false },
	ESPSurvivor = { on = false },
	ESPSheriff = { on = false },
	ESPMurderer = { on = false },
	SheriffShoot = { on = false },
	Penetrate = { on = false },
}

local applied = {}      -- ฟังชั่นไหนเคยเปลี่ยนค่าไว้ เพื่อคืนค่าตอนปิด
local bindings = {}     -- อ็อบเจกต์ UI ที่ผูกกับสี {obj, prop, key}
local coreConns = {}    -- connection ระดับสคริปต์
local uiConns = {}      -- connection ของ UI ตัดตอนทุกครั้งที่สร้าง UI ใหม่
local gui = nil
local buildUI
local shutdown
local lastPage = "home"

---------------------------------------------------------------
-- helper
---------------------------------------------------------------
local function new(className, props, parent)
	local obj = Instance.new(className)
	for k, v in pairs(props or {}) do
		obj[k] = v
	end
	if parent then
		obj.Parent = parent
	end
	return obj
end

local function stroke(parent, color, thick)
	return new("UIStroke", {
		Color = color,
		Thickness = thick or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function getParent()
	if typeof(gethui) == "function" then
		local ok, result = pcall(gethui)
		if ok and result then
			return result
		end
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local function label(parent, text, color, size)
	return new("TextLabel", {
		Size = size or UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = color or C.Text,
		Font = FONT,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, parent)
end

local function nxt(sec)
	sec.n = sec.n + 1
	return sec.n
end

local function count(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

-- อัปเดตสีของ UI ที่ผูกไว้ทั้งหมดตามค่า C
local function applyColors()
	for _, b in ipairs(bindings) do
		if b.obj.Parent then
			b.obj[b.prop] = C[b.key]
		end
	end
end

-- ผูก UI ที่สร้างเสร็จแล้วเข้ากับสี โดยดูจากค่าสีปัจจุบันที่ตรงกัน
local SCAN_PROPS = { "BackgroundColor3", "TextColor3", "PlaceholderColor3", "Color" }
local function rebindAll()
	table.clear(bindings)
	for _, obj in ipairs(gui:GetDescendants()) do
		for _, prop in ipairs(SCAN_PROPS) do
			local ok, val = pcall(function()
				return obj[prop]
			end)
			if ok and typeof(val) == "Color3" then
				for _, d in ipairs(COLOR_DEFS) do
					if C[d[1]] == val then
						table.insert(bindings, { obj = obj, prop = prop, key = d[1] })
						break
					end
				end
			end
		end
	end
end

-- ตั้งค่า RGB ของสี หนึ่งองค์ประกอบ
local function setComp(key, comp, v)
	COL[key][comp] = math.floor(v + 0.5)
	if not COL[key].rainbow then
		C[key] = Color3.fromRGB(COL[key].r, COL[key].g, COL[key].b)
		applyColors()
	end
end

-- ไอคอนฟันเฟือง: วงกลมตรงกลาง + ฟัน 8 อัน หมุนรอบจุดกึ่งกลาง
local function gearIcon(parent)
	local holder = new("Frame", {
		Size = UDim2.fromOffset(18, 18),
		Position = UDim2.new(0.5, -9, 0.5, -9),
		BackgroundTransparency = 1,
	}, parent)
	for i = 0, 7 do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.fromOffset(4, 18),
			Rotation = i * 45,
			BackgroundColor3 = C.Text,
			BorderSizePixel = 0,
		}, holder)
	end
	local body = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = C.Text,
		BorderSizePixel = 0,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, body)
	local hole = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(5, 5),
		BackgroundColor3 = C.Background,
		BorderSizePixel = 0,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, hole)
	return holder
end

-- ไอคอนคน: หัวกลม + ตัวโค้งมน (สีขาว)
local function personIcon(parent)
	local holder = new("Frame", {
		Size = UDim2.fromOffset(18, 18),
		Position = UDim2.new(0.5, -9, 0.5, -9),
		BackgroundTransparency = 1,
	}, parent)
	local head = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(8, 8),
		BackgroundColor3 = C.White,
		BorderSizePixel = 0,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, head)
	local body = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(16, 8),
		BackgroundColor3 = C.White,
		BorderSizePixel = 0,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, body)
	return holder
end

-- ไอคอนจอย: ตัวจอยโค้งมน + กากบาทด้านซ้าย + จุดปุ่มด้านขวา (สีขาว)
local function gamepadIcon(parent)
	local holder = new("Frame", {
		Size = UDim2.fromOffset(20, 18),
		Position = UDim2.new(0.5, -10, 0.5, -9),
		BackgroundTransparency = 1,
	}, parent)
	local body = new("Frame", {
		Size = UDim2.fromOffset(20, 13),
		Position = UDim2.fromOffset(0, 2),
		BackgroundColor3 = C.White,
		BorderSizePixel = 0,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0.45, 0) }, body)
	-- กากบาท
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.3, 0, 0.5, 2),
		Size = UDim2.fromOffset(8, 3),
		BackgroundColor3 = C.Background,
		BorderSizePixel = 0,
	}, holder)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.3, 0, 0.5, 2),
		Size = UDim2.fromOffset(3, 8),
		BackgroundColor3 = C.Background,
		BorderSizePixel = 0,
	}, holder)
	-- จุดปุ่ม 2 จุดด้านขวา
	new("Frame", {
		Position = UDim2.fromOffset(13, 5),
		Size = UDim2.fromOffset(3, 3),
		BackgroundColor3 = C.Background,
		BorderSizePixel = 0,
	}, holder)
	new("Frame", {
		Position = UDim2.fromOffset(11, 9),
		Size = UDim2.fromOffset(3, 3),
		BackgroundColor3 = C.Background,
		BorderSizePixel = 0,
	}, holder)
	return holder
end

---------------------------------------------------------------
-- กรอบหัวข้อ: ชื่อหมวดคร่อมอยู่บนเส้นขอบ
---------------------------------------------------------------
local function newSection(parent, title)
	local outer = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, parent)
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, outer)

	local legendRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 8),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		ZIndex = 2,
	}, outer)
	new("TextLabel", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 1, 0),
		Size = UDim2.new(0, 0, 0, 16),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.Background,
		BorderSizePixel = 0,
		Text = " " .. title .. " ",
		TextColor3 = C.White,
		Font = FONT,
		TextSize = 14,
		ZIndex = 2,
	}, legendRow)

	local box = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 2,
	}, outer)
	stroke(box, C.Border)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, box)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, box)

	return { frame = box, n = 0 }
end

-- คอลัมน์แบบคงที่ ไม่มีการเลื่อน
local function column(parent, xScale)
	local s = new("Frame", {
		Position = UDim2.new(xScale, 0, 0, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, parent)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	}, s)
	new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }, s)
	return s
end

---------------------------------------------------------------
-- องค์ประกอบ
---------------------------------------------------------------
local function buttonRow(sec, specs, selectedName)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		LayoutOrder = nxt(sec),
	}, sec.frame)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	local n = #specs
	for i, s in ipairs(specs) do
		local b = new("TextButton", {
			Size = UDim2.new(1 / n, -4, 1, 0),
			BackgroundColor3 = C.Box,
			BorderSizePixel = 0,
			Text = s[1],
			TextColor3 = C.Text,
			Font = FONT,
			TextSize = 13,
			LayoutOrder = i,
			AutoButtonColor = true,
		}, row)
		stroke(b, C.Border)
		if s[2] then
			b.Activated:Connect(s[2])
		end
	end
end

-- ช่องติ๊กเปิด/ปิด
local function checkbox(parent, name, order, initialOn, onToggle)
	local state = initialOn
	local row = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = order,
	}, parent)
	local box = new("Frame", {
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(0, 0, 0.5, -7),
		BackgroundColor3 = C.Box,
		BorderSizePixel = 0,
	}, row)
	stroke(box, C.Border)
	local mark = new("Frame", {
		Size = UDim2.new(1, -6, 1, -6),
		Position = UDim2.fromOffset(3, 3),
		BackgroundColor3 = C.Main,
		BorderSizePixel = 0,
		Visible = state,
	}, box)
	local lbl = label(row, name, nil, UDim2.new(1, -22, 1, 0))
	lbl.Position = UDim2.fromOffset(22, 0)
	row.Activated:Connect(function()
		state = not state
		mark.Visible = state
		if onToggle then
			onToggle(state)
		end
	end)
	return row
end

-- ฟังชั่นแบบเปิด/ปิด (+ ช่องพิมพ์ค่าถ้า hasValue = true)
local function feature(sec, name, key, hasValue, placeholder)
	local f = F[key]
	checkbox(sec.frame, name, nxt(sec), f.on, function(on)
		f.on = on
	end)

	if hasValue then
		local tb = new("TextBox", {
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundColor3 = C.Box,
			BorderSizePixel = 0,
			Text = tostring(f.value),
			PlaceholderText = placeholder or "",
			PlaceholderColor3 = C.Text,
			TextColor3 = C.Text,
			Font = FONT,
			TextSize = 13,
			ClearTextOnFocus = false,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = nxt(sec),
		}, sec.frame)
		new("UIPadding", { PaddingLeft = UDim.new(0, 6) }, tb)
		stroke(tb, C.Border)
		tb.FocusLost:Connect(function()
			local n = tonumber(tb.Text)
			if n then
				f.value = n
			end
			tb.Text = tostring(f.value)
		end)
	end
end

-- สไลเดอร์ลากได้ (ใช้ปรับค่า R G B)
local function dragSlider(sec, name, minV, maxV, getV, setV)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
		LayoutOrder = nxt(sec),
	}, sec.frame)
	local lbl = label(row, "", nil, UDim2.new(1, 0, 0, 14))
	local bar = new("Frame", {
		Position = UDim2.new(0, 0, 0, 18),
		Size = UDim2.new(1, 0, 0, isMobile and 22 or 10),
		BackgroundColor3 = C.Box,
		BorderSizePixel = 0,
		Active = true,
	}, row)
	stroke(bar, C.Border)
	local fill = new("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = C.Main,
		BorderSizePixel = 0,
	}, bar)

	local function refresh()
		local v = getV()
		fill.Size = UDim2.new((v - minV) / (maxV - minV), 0, 1, 0)
		lbl.Text = name .. ": " .. math.floor(v + 0.5)
	end
	refresh()

	local dragging = false
	local function fromInput(input)
		local w = bar.AbsoluteSize.X
		if w <= 0 then
			return
		end
		local r = math.clamp((input.Position.X - bar.AbsolutePosition.X) / w, 0, 1)
		setV(minV + r * (maxV - minV))
		refresh()
	end

	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			fromInput(input)
		end
	end)
	table.insert(uiConns, UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
			fromInput(input)
		end
	end))
	table.insert(uiConns, UIS.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = false
		end
	end))
end

-- ปรับค่าสีด้วยการแตะปุ่ม (ใช้ได้แน่นอนบนมือถือ ไม่ต้องลาก)
local function slider(sec, name, minV, maxV, getV, setV)
	local lbl = label(sec.frame, "", nil, UDim2.new(1, 0, 0, 18))
	lbl.LayoutOrder = nxt(sec)
	local function refresh()
		lbl.Text = name .. ": " .. math.floor(getV() + 0.5)
	end
	local function step(delta)
		setV(math.clamp(getV() + delta, minV, maxV))
		refresh()
	end
	refresh()
	buttonRow(sec, {
		{ "-10", function() step(-10) end },
		{ "-1", function() step(-1) end },
		{ "+1", function() step(1) end },
		{ "+10", function() step(10) end },
	})
end

-- ระบบทำงานของฟังชั่นและสีรุ้ง (ทำงานทุกเฟรม)
table.insert(coreConns, RunService.Heartbeat:Connect(function()
	-- สีรุ้ง
	local anyRainbow = false
	for i, d in ipairs(COLOR_DEFS) do
		local key = d[1]
		if COL[key].rainbow then
			anyRainbow = true
			C[key] = Color3.fromHSV((os.clock() * 0.2 + i / #COLOR_DEFS) % 1, 1, 1)
		end
	end
	if anyRainbow then
		applyColors()
	end

	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root then
		return
	end

	-- วิ่งเร็ว
	if F.Speed.on then
		hum.WalkSpeed = F.Speed.value
		applied.Speed = true
	elseif applied.Speed then
		hum.WalkSpeed = DEFAULT_WALKSPEED
		applied.Speed = false
	end

	-- กระโดดสูง
	if F.JumpHeight.on then
		hum.UseJumpPower = true
		hum.JumpPower = F.JumpHeight.value
		applied.JumpHeight = true
	elseif applied.JumpHeight then
		hum.JumpPower = DEFAULT_JUMPPOWER
		applied.JumpHeight = false
	end

	-- เดินทะลุ
	if F.NoClip.on then
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then
				p.CanCollide = false
			end
		end
		applied.NoClip = true
	elseif applied.NoClip then
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
				p.CanCollide = true
			end
		end
		applied.NoClip = false
	end

	-- บิน
	if F.Fly.on then
		local cam = workspace.CurrentCamera.CFrame
		local rel = cam:VectorToObjectSpace(hum.MoveDirection)
		local dir = cam.RightVector * rel.X - cam.LookVector * rel.Z
		local up = hum.Jump and Vector3.new(0, 1, 0) or Vector3.new(0, 0, 0)
		root.AssemblyLinearVelocity = (dir + up) * F.Fly.value
		applied.Fly = true
	elseif applied.Fly then
		applied.Fly = false
	end
end))

-- กระโดดไม่จำกัด
table.insert(coreConns, UIS.JumpRequest:Connect(function()
	if not F.InfJump.on then
		return
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

---------------------------------------------------------------
-- ฟาร์ม: วาปไปหาเหรียญ
local farmAlive = true
-- หาเหรียญจากชื่อที่มีคำว่า coin (ไม่สนตัวพิมพ์เล็กใหญ่) และไม่กรองจาก Transparency
-- เพราะ part ที่ใช้เก็บเหรียญมักโปร่งใส ทำให้กรองทิ้งทั้งหมด
local function findCoins()
	local coins = {}
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("BasePart") and string.find(string.lower(obj.Name), "coin") then
			table.insert(coins, obj)
		end
	end
	return coins
end

task.spawn(function()
	while farmAlive do
		if F.Farm.on then
			local char = LocalPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root then
				for _, coin in ipairs(findCoins()) do
					if not (F.Farm.on and farmAlive) then
						break
					end
					if coin.Parent then
						root.CFrame = coin.CFrame + Vector3.new(0, 3, 0)
						-- ความเร็ว 100 = หน่วง 0.005 วินาที, ความเร็ว 1 = หน่วง 0.5 วินาที
						task.wait((101 - F.Farm.value) / 100 * 0.5)
					end
				end
			end
		end
		task.wait(0.1)
	end
end)

---------------------------------------------------------------
-- วาป: เก็บปืนอัตโนมัติ
-- เมื่อมีปืนตกอยู่บนพื้น (ทั้งตอนนายอำเภอตาย หรือตอนโดนนักฆ่าปาด) จะดึงปืนมาวางที่ตัวเรา
-- ให้เกมเก็บเองผ่านการสัมผัส ถ้ายังไม่ได้ปืนจะดึงซ้ำทุก 0.1 วินาที
-- ชื่อพื้นที่ปืนตกที่ใช้ค้นหา: "gundrop" (ไม่สนตัวพิมพ์) ถ้าเกมตั้งชื่ออื่น แก้ตรงนี้
---------------------------------------------------------------
local gunAlive = true
local GUN_DROP_KEY = "gundrop"

local function findGunDrops()
	local drops = {}
	for _, obj in ipairs(workspace:GetDescendants()) do
		if string.find(string.lower(obj.Name), GUN_DROP_KEY) then
			local part = nil
			if obj:IsA("BasePart") then
				part = obj
			elseif obj:IsA("Model") then
				part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
			end
			if part then
				table.insert(drops, part)
			end
		end
	end
	return drops
end

task.spawn(function()
	while gunAlive do
		if F.AutoGun.on then
			local char = LocalPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
			local hasGun = (char and char:FindFirstChild("Gun")) or (backpack and backpack:FindFirstChild("Gun"))
			if root and hum and hum.Health > 0 and not hasGun then
				for _, part in ipairs(findGunDrops()) do
					if not (F.AutoGun.on and gunAlive) then
						break
					end
					if part.Parent then
						part.CFrame = root.CFrame
						part.AssemblyLinearVelocity = Vector3.zero
						part.AssemblyAngularVelocity = Vector3.zero
					end
				end
			end
		end
		task.wait(0.1)
	end
end)

---------------------------------------------------------------
-- ESP: ไฮไลต์ผู้เล่นตามบทบาท (มีด = นักฆ่า, ปืน = นายอำเภอ, อื่นๆ = ผู้รอดชีวิต)
local espAlive = true
local espHighlights = {}
local ESP_COLORS = {
	Survivor = Color3.fromRGB(0, 255, 0),
	Sheriff = Color3.fromRGB(0, 120, 255),
	Murderer = Color3.fromRGB(255, 0, 0),
}
local ESP_KEYS = { Survivor = "ESPSurvivor", Sheriff = "ESPSheriff", Murderer = "ESPMurderer" }

local function hasTool(plr, char, name)
	if char:FindFirstChild(name) then
		return true
	end
	local bp = plr:FindFirstChildOfClass("Backpack")
	return bp ~= nil and bp:FindFirstChild(name) ~= nil
end

-- ข้อมูลบทบาทจากโมดูลของรอบ (PlayerData[ชื่อผู้เล่น].Role) ใช้ได้ก่อนมีอาวุธแจกลงมา
-- ถ้ายังไม่มีข้อมูลในรอบนั้น ค่อย fallback ไปดูอาวุธ
local okRound, RoundClient = pcall(function()
	return require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("CurrentRoundClient"))
end)

local function getRole(plr)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local data = okRound and RoundClient.PlayerData and RoundClient.PlayerData[plr.Name]
	if data and data.Dead == true then
		return nil
	end
	local r = data and data.Role
	if r == "Murderer" then
		return "Murderer"
	end
	if r == "Sheriff" or r == "Hero" then
		return "Sheriff"
	end
	if r then
		return "Survivor"
	end
	if hasTool(plr, char, "Knife") then
		return "Murderer"
	end
	if hasTool(plr, char, "Gun") then
		return "Sheriff"
	end
	return "Survivor"
end

local function clearESP()
	for _, hl in pairs(espHighlights) do
		hl:Destroy()
	end
	table.clear(espHighlights)
end

task.spawn(function()
	while espAlive do
		for plr, hl in pairs(espHighlights) do
			if not plr.Parent then
				hl:Destroy()
				espHighlights[plr] = nil
			end
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer then
				local role = getRole(plr)
				local key = role and ESP_KEYS[role]
				local hl = espHighlights[plr]
				if hl and hl.Parent ~= plr.Character then
					hl:Destroy()
					hl = nil
					espHighlights[plr] = nil
				end
				if key and F[key].on and plr.Character then
					if not hl then
						hl = new("Highlight", {
							DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
							FillTransparency = 0.5,
							OutlineTransparency = 0,
						}, plr.Character)
						espHighlights[plr] = hl
					end
					hl.FillColor = ESP_COLORS[role]
					hl.OutlineColor = ESP_COLORS[role]
				elseif hl then
					hl:Destroy()
					espHighlights[plr] = nil
				end
			end
		end
		task.wait(0.25)
	end
end)

---------------------------------------------------------------
-- นายอำเภอ: ปุ่มวงกลมรูป D ยิงนักฆ่า
local LOGO_URL = "https://raw.githubusercontent.com/dragon2012y-create/effective-octo-carnival/refs/heads/main/file_00000000a6049211a704ea35deee5948.png"
local logoAsset = nil
pcall(function()
	if typeof(writefile) == "function" and typeof(getcustomasset) == "function" then
		writefile("dragon_logo.png", game:HttpGet(LOGO_URL))
		logoAsset = getcustomasset("dragon_logo.png")
	end
end)

local sheriffGui = nil
local sheriffLocked = false
local sheriffConns = {}

local function getMurdererHead()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and getRole(plr) == "Murderer" then
			local head = plr.Character and plr.Character:FindFirstChild("Head")
			if head then
				return head
			end
		end
	end
	return nil
end

-- ข้อความสถานะใต้วงกลม นายอำเภอ (บอกว่าทำไมยิงไม่ได้ จะได้รู้จุดที่พัง)
local sheriffLabel = nil
local function setSheriffSay(text)
	if sheriffLabel then
		sheriffLabel.Text = text
		local label = sheriffLabel
		task.delay(1.5, function()
			if label.Text == text then
				label.Text = ""
			end
		end)
	end
end

local function shootMurderer()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return setSheriffSay("ตัวละครยังไม่พร้อม")
	end
	local head = getMurdererHead()
	if not head then
		return setSheriffSay("ยังไม่พบนักฆ่า")
	end
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	local gun = char:FindFirstChild("Gun") or (backpack and backpack:FindFirstChild("Gun"))
	if not gun then
		return setSheriffSay("ไม่มีปืน (ต้องเป็นนายอำเภอ)")
	end
	if gun.Parent ~= char then
		hum:EquipTool(gun)
		-- ต้องรอให้ปืนย้ายเข้าตัวก่อน ถ้ายิงทันทีปืนยังอยู่ในกระเป๋า ยิงไม่ออก
		local t0 = os.clock()
		while gun.Parent ~= char and os.clock() - t0 < 1.5 do
			RunService.Heartbeat:Wait()
		end
		if gun.Parent ~= char then
			return setSheriffSay("ถือปืนไม่สำเร็จ")
		end
	end
	-- หันกล้องไปที่หัวนักฆ่า รอให้กล้องอัปเดต 2 เฟรมก่อนสั่งยิง
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(cam.CFrame.Position, head.Position)
	RunService.RenderStepped:Wait()
	RunService.RenderStepped:Wait()
	gun:Activate()
	setSheriffSay("ส่งคำสั่งยิงแล้ว")
end

local function setSheriffButton(on)
	if not on then
		for _, c in ipairs(sheriffConns) do
			c:Disconnect()
		end
		table.clear(sheriffConns)
		if sheriffGui then
			sheriffGui:Destroy()
			sheriffGui = nil
		end
		sheriffLabel = nil
		return
	end
	if sheriffGui then
		return
	end
	sheriffGui = new("ScreenGui", {
		Name = "SheriffShoot",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 1000,
	}, getParent())
	local circle = new("Frame", {
		Size = UDim2.fromOffset(72, 72),
		Position = UDim2.new(1, -110, 0.6, 0),
		BackgroundColor3 = Color3.fromRGB(20, 20, 20),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, sheriffGui)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, circle)
	stroke(circle, C.Main, 2)
	if logoAsset then
		local logo = new("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = logoAsset,
			ScaleType = Enum.ScaleType.Fit,
		}, circle)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, logo)
	else
		new("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "D",
			TextColor3 = C.Main,
			Font = Enum.Font.GothamBold,
			TextSize = 36,
		}, circle)
	end
	sheriffLabel = new("TextLabel", {
		Size = UDim2.new(0, 200, 0, 18),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 4),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = C.White,
		TextStrokeTransparency = 0.4,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		ZIndex = 5,
	}, circle)
	local btn = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 2,
	}, circle)
	-- ลากวงกลมได้ถ้าไม่ได้ล็อก ถ้าแตะเฉยๆ (ไม่ได้ลาก) จะยิง
	local dragging, dragStart, startPos, moved = false, nil, nil, false
	table.insert(sheriffConns, btn.Activated:Connect(function()
		if moved then
			return
		end
		task.spawn(shootMurderer)
	end))
	table.insert(sheriffConns, btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			moved = false
			dragStart = input.Position
			startPos = circle.Position
		end
	end))
	table.insert(sheriffConns, UIS.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local delta = input.Position - dragStart
		if delta.Magnitude > 6 then
			moved = true
		end
		if moved and not sheriffLocked then
			circle.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end))
	table.insert(sheriffConns, UIS.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		dragging = false
	end))
end

---------------------------------------------------------------
-- ฆ่าตะกร: ปุ่มวงกลมรูป D ปามีดอัตโนมัติ
-- ถ้ายังไม่ถือมีด จะหยิบขึ้นมาก่อน แล้วชาร์จ แล้วปาใส่เป้าที่ใกล้ที่สุด
-- โยนมีดทะลุ: ทะลุกำแพงและสิ่งของทั้งหมด ยกเว้นผู้เล่นคนอื่น
---------------------------------------------------------------
local CollectionService = game:GetService("CollectionService")
local KNIFE = { btn = false, locked = false, pass = false }
local KNIFE_SPEED = 96   -- ความเร็วลูกมีด (studs/วินาที) ยังไม่ได้ทดสอบในเกม ปรับได้ที่นี่
local knifeGui = nil
local knifeLabel = nil
local knifeConns = {}
local knifeBusy = false

local function knifeSay(text)
	if knifeLabel then
		knifeLabel.Text = text
	end
end

local function getKnifeTargets()
	local list = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local ch = plr.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and getRole(plr) ~= "Murderer" then
				table.insert(list, plr)
			end
		end
	end
	return list
end

local function nearestKnifeTarget(myRoot)
	local best, bestD = nil, math.huge
	for _, plr in ipairs(getKnifeTargets()) do
		local r = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if r then
			local d = (r.Position - myRoot.Position).Magnitude
			if d < bestD then
				best, bestD = plr, d
			end
		end
	end
	return best
end

-- เช็กเส้นทางลูกมีด: คืน true ถ้าไปถึงเป้าได้
-- โหมดปกติ: กำแพง/ของทึบบัง
-- โหมดโยนมีดทะลุ: ข้ามทุกอย่างที่ไม่ใช่ผู้เล่น ผู้เล่นคนอื่นยังบังได้
local function knifePathClear(from, to, victimChar, playerChars)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { LocalPlayer.Character }
	for _ = 1, 40 do
		params.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(from, to - from, params)
		if not hit then
			return true
		end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if model and playerChars[model] then
			if model == victimChar then
				return true
			end
			return false, "มีผู้เล่นคนอื่นบัง"
		end
		if not KNIFE.pass then
			local passable = hit.Instance.Transparency >= 1 or CollectionService:HasTag(hit.Instance, "WeaponPassthrough")
			if not passable then
				return false, "มีกำแพงบัง"
			end
		end
		table.insert(ignore, hit.Instance)
	end
	return false, "เส้นทางซับซ้อนเกินไป"
end

local function throwKnife()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and myRoot) or hum.Health <= 0 then
		return "ตัวละครยังไม่พร้อม"
	end

	-- ถ้ายังไม่ถือมีดให้หยิบขึ้นมาก่อน
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	local knife = char:FindFirstChild("Knife") or (backpack and backpack:FindFirstChild("Knife"))
	if not knife then
		return "ยังไม่มีมีด"
	end
	if knife.Parent ~= char then
		hum:EquipTool(knife)
		task.wait(0.2)
	end
	if knife.Parent ~= char then
		return "ถือมีดไม่สำเร็จ"
	end

	-- ชาร์จตามค่า ThrowSpeed ของมีด (ถ้าไม่มีค่านี้ใช้ 0.5 วินาที)
	local charge = math.clamp(tonumber(knife:GetAttribute("ThrowSpeed")) or 0.5, 0.1, 2)
	knifeSay("ชาร์จ...")
	task.wait(charge)
	if knife.Parent ~= char or hum.Health <= 0 then
		return "ปาไม่สำเร็จ"
	end

	-- เลือกเป้าหลังชาร์จเสร็จ เพราะเป้าอาจขยับระหว่างรอ
	local victim = nearestKnifeTarget(myRoot)
	if not victim then
		return "ไม่มีเป้า"
	end
	local vch = victim.Character
	local part = vch:FindFirstChild("UpperTorso") or vch:FindFirstChild("HumanoidRootPart")
	local vroot = vch:FindFirstChild("HumanoidRootPart")
	local handle = knife:FindFirstChild("Handle")
	local events = knife:FindFirstChild("Events")
	local remote = events and events:FindFirstChild("KnifeThrown")
	if not (part and vroot and handle and remote) then
		return "ข้อมูลเป้าหรือมีดไม่ครบ"
	end

	-- ทำนายจุดที่เป้าจะอยู่ตอนลูกมีดถึง: ทำซ้ำ 2 รอบให้เวลาบินแม่นขึ้น
	-- ความเร็วแนวตั้งลดเหลือ 20% กันการยิงพลาดเพราะเป้ากระโดด
	local v = vroot.AssemblyLinearVelocity
	local damped = Vector3.new(v.X, v.Y * 0.2, v.Z)
	local aim = part.Position
	for _ = 1, 2 do
		local flight = (aim - handle.Position).Magnitude / KNIFE_SPEED
		aim = part.Position + damped * flight
	end

	local playerChars = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			playerChars[p.Character] = true
		end
	end
	local ok, why = knifePathClear(handle.Position, aim, vch, playerChars)
	if not ok then
		return why or "มีสิ่งบัง"
	end

	remote:FireServer(handle.CFrame, CFrame.new(aim))
	return "ปาแล้ว"
end

local function knifeTap()
	if knifeBusy then
		return
	end
	knifeBusy = true
	local ok, res = pcall(throwKnife)
	knifeSay(ok and res or ("ปาไม่สำเร็จ: " .. tostring(res)))
	task.wait(0.6)
	knifeBusy = false
	task.wait(1)
	knifeSay("")
end

local function setKnifeButton(on)
	if not on then
		for _, c in ipairs(knifeConns) do
			c:Disconnect()
		end
		table.clear(knifeConns)
		if knifeGui then
			knifeGui:Destroy()
			knifeGui = nil
		end
		knifeLabel = nil
		return
	end
	if knifeGui then
		return
	end
	knifeGui = new("ScreenGui", {
		Name = "KnifeThrow",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 1001,
	}, getParent())
	local circle = new("Frame", {
		Size = UDim2.fromOffset(72, 72),
		Position = UDim2.new(1, -110, 0.4, 0),
		BackgroundColor3 = Color3.fromRGB(20, 20, 20),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, knifeGui)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, circle)
	stroke(circle, C.Main, 2)
	if logoAsset then
		local logo = new("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = logoAsset,
			ScaleType = Enum.ScaleType.Fit,
		}, circle)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, logo)
	else
		new("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "D",
			TextColor3 = C.Main,
			Font = Enum.Font.GothamBold,
			TextSize = 36,
		}, circle)
	end
	knifeLabel = new("TextLabel", {
		Size = UDim2.new(0, 200, 0, 18),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 4),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = C.White,
		TextStrokeTransparency = 0.4,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		ZIndex = 5,
	}, circle)
	local btn = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 2,
	}, circle)

	-- ลากได้ถ้าไม่ได้ล็อก ถ้าแตะเฉยๆ (ไม่ได้ลาก) จะปา
	local dragging, dragStart, startPos, moved = false, nil, nil, false
	table.insert(knifeConns, btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			moved = false
			dragStart = input.Position
			startPos = circle.Position
		end
	end))
	table.insert(knifeConns, UIS.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local delta = input.Position - dragStart
		if delta.Magnitude > 6 then
			moved = true
		end
		if moved and not KNIFE.locked then
			circle.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end))
	table.insert(knifeConns, UIS.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		dragging = false
		if not moved then
			task.spawn(knifeTap)
		end
	end))
end

---------------------------------------------------------------
-- แกล้ง: กันโปรดีด (ทำงานตั้งแต่รันสคริปต์) + ดีดนายอำเภอ
-- กันโปรดีด: ปิดการชนของผู้เล่นที่อยู่ใกล้ และล้างความเร็วหมุน/พุ่งที่ผิดปกติของตัวเรา
-- ดีดนายอำเภอ: เอาตัวเราไปทับนายอำเภอแล้วหมุนแรง ๆ ให้เขากระเด็นออกแมพ จากนั้นวาปกลับที่เดิม
-- ระหว่างดีด จะหยุดกันโปรดีดชั่วคราว ไม่ให้ตัวดีดถูกล้างแรงเอง
---------------------------------------------------------------
local FLING_SPIN = 9000        -- ความเร็วหมุนของตัวเรา (rad/s) ตอนดีด
local FLING_TIME = 0.6         -- หมุนค้างกี่วินาที
local FLING_PUSH = 120         -- แรงพุ่งเข้าหานายอำเภอ (studs/s)
local ANTI_FLING_ANG = 60      -- หมุนเร็วกว่านี้ถือว่าโดนโปรดีด
local ANTI_FLING_LIN = 250     -- พุ่งเร็วกว่านี้ถือว่าผิดปกติ (ตกจากที่สูงยังไม่ถึงค่านี้)
local ANTI_FLING_RANGE = 25    -- ปิดการชนของผู้เล่นที่อยู่ในระยะนี้ (studs)
local flingBusy = false
local flingLoopAlive = true

local function myRootPart()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart")
end

-- กันโปรดีด: ปิดการชนของผู้เล่นที่อยู่ใกล้ตัว (ก่อนฟิสิกส์คำนวณทุกเฟรม)
table.insert(coreConns, RunService.Stepped:Connect(function()
	if not F.AntiFling.on or flingBusy then
		return
	end
	local myRoot = myRootPart()
	if not myRoot then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local r = plr.Character:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - myRoot.Position).Magnitude <= ANTI_FLING_RANGE then
				for _, p in ipairs(plr.Character:GetDescendants()) do
					if p:IsA("BasePart") then
						p.CanCollide = false
					end
				end
			end
		end
	end
end))

-- กันโปรดีด: ล้างความเร็วหมุน/พุ่งที่ผิดปกติของตัวเรา
table.insert(coreConns, RunService.Heartbeat:Connect(function()
	if not F.AntiFling.on or flingBusy then
		return
	end
	local root = myRootPart()
	if not root then
		return
	end
	if root.AssemblyAngularVelocity.Magnitude > ANTI_FLING_ANG then
		root.AssemblyAngularVelocity = Vector3.zero
	end
	if root.AssemblyLinearVelocity.Magnitude > ANTI_FLING_LIN then
		root.AssemblyLinearVelocity = Vector3.zero
	end
end))

local function findSheriffRoot()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and getRole(plr) == "Sheriff" then
			local r = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if r then
				return r
			end
		end
	end
	return nil
end

-- ดีดนายอำเภอ "ครั้งเดียว": เอาตัวเราไปทับนายอำเภอ พุ่งเข้าหาและหมุนแรง ให้เขากระเด็นออกแมพ
-- แล้ววาปตัวเรากลับที่เดิม คืนค่าข้อความสถานะให้ปุ่ม
local function flingOnce()
	local myRoot = myRootPart()
	if not myRoot then
		return "ตัวละครยังไม่พร้อม"
	end
	local target = findSheriffRoot()
	if not target then
		return "ไม่พบนายอำเภอ"
	end
	local origin = myRoot.CFrame
	local dir = target.Position - origin.Position
	dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, -1)
	flingBusy = true
	local ok = pcall(function()
		local t0 = os.clock()
		while os.clock() - t0 < FLING_TIME do
			local r = myRootPart()
			local tr = findSheriffRoot()
			if not (r and tr) then
				break
			end
			r.CFrame = CFrame.new(tr.Position)
			r.AssemblyLinearVelocity = dir * FLING_PUSH
			r.AssemblyAngularVelocity = Vector3.new(0, FLING_SPIN, 0)
			RunService.Heartbeat:Wait()
		end
	end)
	local r = myRootPart()
	if r then
		r.AssemblyAngularVelocity = Vector3.zero
		r.AssemblyLinearVelocity = Vector3.zero
		r.CFrame = origin
	end
	flingBusy = false
	return ok and "ดีดแล้ว" or "ดีดไม่สำเร็จ"
end

---------------------------------------------------------------
-- สร้าง UI (เรียกซ้ำได้: Reset GUI / เลือกสีที่จะปรับ)
---------------------------------------------------------------
buildUI = function()
	for _, c in ipairs(uiConns) do
		c:Disconnect()
	end
	table.clear(uiConns)
	if gui then
		gui:Destroy()
	end

	gui = new("ScreenGui", {
		Name = "PepsiWorldUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 999,
	}, getParent())

	local main = new("Frame", {
		Name = "Main",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = isMobile and UDim2.new(0.5, 0, 0.94, 0) or UDim2.fromOffset(640, 500),
		BackgroundColor3 = C.Background,
		BorderSizePixel = 0,
		Active = true,
	}, gui)
	new("UISizeConstraint", { MinSize = Vector2.new(320, 240), MaxSize = Vector2.new(680, 900) }, main)
	stroke(main, C.Main, 2)

	---------------------------------------------------------------
	-- แถบหัวข้อ: ชื่อ | หน้าหลัก | ฟังชั่น | เฟือง
	---------------------------------------------------------------
	local header = new("Frame", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundTransparency = 1,
	}, main)
	local tabRow = new("Frame", {
		Size = UDim2.new(1, -16, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		BackgroundTransparency = 1,
	}, header)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 10),
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabRow)

	local function tabText(text, color, order, size)
		return new("TextButton", {
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Text = text,
			TextColor3 = color,
			Font = FONT,
			TextSize = size or 15,
			LayoutOrder = order,
			AutoButtonColor = false,
		}, tabRow)
	end

	-- แท็บแบบไอคอน: ปุ่มขนาดคงที่ ไม่มีตัวอักษร
	local function iconTab(order, drawIcon)
		local tab = new("TextButton", {
			Size = UDim2.fromOffset(26, 26),
			BackgroundTransparency = 1,
			Text = "",
			LayoutOrder = order,
			AutoButtonColor = false,
		}, tabRow)
		drawIcon(tab)
		return tab
	end

	local function underline(tab)
		return new("Frame", {
			Size = UDim2.new(1, 0, 0, 2),
			Position = UDim2.new(0, 0, 1, -2),
			BackgroundColor3 = C.Main,
			BorderSizePixel = 0,
			Visible = false,
		}, tab)
	end

	tabText(TITLE, C.Main, 1, 16)
	tabText("|", C.Text, 2, 16)
	local homeTab = iconTab(3, personIcon)
	local homeLine = underline(homeTab)
	local funcTab = iconTab(4, gamepadIcon)
	local funcLine = underline(funcTab)

	local gearTab = new("TextButton", {
		Size = UDim2.fromOffset(26, 26),
		BackgroundTransparency = 1,
		Text = "",
		LayoutOrder = 5,
		AutoButtonColor = false,
	}, tabRow)
	gearIcon(gearTab)
	local gearLine = underline(gearTab)

	---------------------------------------------------------------
	-- หน้า
	---------------------------------------------------------------
	local pageArea = new("Frame", {
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(1, 0, 1, -38),
		BackgroundTransparency = 1,
	}, main)

	-- หน้าหลัก: หัวข้อ "พื้นฐาน"
	local pageHome = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, pageArea)
	local homeLeft = column(pageHome, 0)

	local basic = newSection(homeLeft, "พื้นฐาน")
	feature(basic, "วิ่งเร็ว", "Speed", true, "ความเร็ว")
	feature(basic, "เดินทะลุ", "NoClip")
	feature(basic, "กระโดดไม่จำกัด", "InfJump")
	feature(basic, "กระโดดสูง", "JumpHeight", true, "ค่ากระโดด")
	feature(basic, "บิน", "Fly", true, "ปรับบิน")

	-- หัวข้อ "ฆ่าตะกร" อยู่ใต้ "พื้นฐาน" ฝั่งซ้าย
	local knifeSec = newSection(homeLeft, "ฆ่าตะกร")
	checkbox(knifeSec.frame, "ปุ่มปามีด", nxt(knifeSec), KNIFE.btn, function(on)
		KNIFE.btn = on
		setKnifeButton(on)
	end)
	checkbox(knifeSec.frame, "ล็อควงกลม", nxt(knifeSec), KNIFE.locked, function(on)
		KNIFE.locked = on
	end)
	checkbox(knifeSec.frame, "โยนมีดทะลุ", nxt(knifeSec), KNIFE.pass, function(on)
		KNIFE.pass = on
	end)

	-- หัวข้อ "ฟาร์ม" อยู่ฝั่งขวาของหน้าหลัก
	local homeRight = column(pageHome, 0.5)
	local farmSec = newSection(homeRight, "ฟาร์ม")
	checkbox(farmSec.frame, "วาปเก็บเหรียญ", nxt(farmSec), F.Farm.on, function(on)
		F.Farm.on = on
	end)
	dragSlider(farmSec, "ความเร็ว", 1, 100, function()
		return F.Farm.value
	end, function(v)
		F.Farm.value = math.floor(v + 0.5)
	end)

	-- หัวข้อ "ESP" อยู่ใต้ "ฟาร์ม" ฝั่งขวา
	local espSec = newSection(homeRight, "ESP")
	checkbox(espSec.frame, "มองผู้รอดชีวิต", nxt(espSec), F.ESPSurvivor.on, function(on)
		F.ESPSurvivor.on = on
	end)
	checkbox(espSec.frame, "มองนายอำเภอ", nxt(espSec), F.ESPSheriff.on, function(on)
		F.ESPSheriff.on = on
	end)
	checkbox(espSec.frame, "มองนักฆ่า", nxt(espSec), F.ESPMurderer.on, function(on)
		F.ESPMurderer.on = on
	end)

	-- หัวข้อ "นายอำเภอ" อยู่ใต้ "ESP" ฝั่งขวา
	local sheriffSec = newSection(homeRight, "นายอำเภอ")
	checkbox(sheriffSec.frame, "ยิงนักฆ่า", nxt(sheriffSec), F.SheriffShoot.on, function(on)
		F.SheriffShoot.on = on
		setSheriffButton(on)
	end)
	checkbox(sheriffSec.frame, "ล็อควงกลม", nxt(sheriffSec), sheriffLocked, function(on)
		sheriffLocked = on
	end)
	checkbox(sheriffSec.frame, "กระสุนทะลุ", nxt(sheriffSec), F.Penetrate.on, function(on)
		F.Penetrate.on = on
	end)
	setSheriffButton(F.SheriffShoot.on)
	setKnifeButton(KNIFE.btn)

	-- หน้าฟังชั่น: หัวข้อ "วาป" อยู่ฝั่งซ้าย
	local pageFunc = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, pageArea)
	local funcLeft = column(pageFunc, 0)
	local warpSec = newSection(funcLeft, "วาป")
	checkbox(warpSec.frame, "เก็บปืนอัตโนมัติ", nxt(warpSec), F.AutoGun.on, function(on)
		F.AutoGun.on = on
	end)

	-- หัวข้อ "แกล้ง" อยู่ใต้ "วาป"
	local prankSec = newSection(funcLeft, "แกล้ง")
	checkbox(prankSec.frame, "กันโปรดีด", nxt(prankSec), F.AntiFling.on, function(on)
		F.AntiFling.on = on
	end)
	local flingBtn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = nxt(prankSec),
	}, prankSec.frame)
	local flingLbl = label(flingBtn, "ดีดนายอำเภอ (ครั้งเดียว)", nil, UDim2.new(1, 0, 1, 0))
	flingLbl.Position = UDim2.fromOffset(0, 0)
	flingBtn.Activated:Connect(function()
		if flingBusy then
			return
		end
		task.spawn(function()
			flingLbl.Text = flingOnce()
			task.wait(1.5)
			flingLbl.Text = "ดีดนายอำเภอ (ครั้งเดียว)"
		end)
	end)

	-- หน้าตั้งค่า (เฟือง): ซ้าย Settings / ขวา ปรับแต่งui
	local pageGear = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, pageArea)
	local gearLeft = column(pageGear, 0)
	local gearRight = column(pageGear, 0.5)

	local setSec = newSection(gearLeft, "Settings")
	buttonRow(setSec, {
		{ "Terminate GUI", function() shutdown() end },
		{ "Reset GUI", function() buildUI() end },
	})
	local keyRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		LayoutOrder = nxt(setSec),
	}, setSec.frame)
	label(keyRow, "Show/Hide Key", nil, UDim2.new(0.6, 0, 1, 0))
	local keyVal = label(keyRow, "[RShift]", nil, UDim2.new(0.4, 0, 1, 0))
	keyVal.Position = UDim2.new(0.6, 0, 0, 0)
	keyVal.TextXAlignment = Enum.TextXAlignment.Right
	label(setSec.frame, "Library Version: " .. LIB_VERSION, nil).LayoutOrder = nxt(setSec)

	-- หัวข้อ "ปรับแต่งui": เลือกสีทีละสี แล้วปรับ RGB หรือเปิดสีรุ้ง
	local customSec = newSection(gearRight, "ปรับแต่งui")

	local selDef
	for _, d in ipairs(COLOR_DEFS) do
		if d[1] == selectedKey then
			selDef = d
		end
	end
	for i = 1, #COLOR_DEFS, 2 do
		local specs = {}
		for j = i, math.min(i + 1, #COLOR_DEFS) do
			local d = COLOR_DEFS[j]
			local text = d[1] == selectedKey and ("> " .. d[2]) or d[2]
			table.insert(specs, {
				text,
				function()
					selectedKey = d[1]
					buildUI()
				end,
			})
		end
		buttonRow(customSec, specs)
	end

	local key = selectedKey
	local nameRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		LayoutOrder = nxt(customSec),
	}, customSec.frame)
	label(nameRow, selDef[2], nil, UDim2.new(1, -40, 1, 0))
	local sw = new("Frame", {
		Size = UDim2.fromOffset(34, 14),
		Position = UDim2.new(1, -34, 0.5, -7),
		BackgroundColor3 = C[key],
		BorderSizePixel = 0,
	}, nameRow)
	stroke(sw, C.Border)

	slider(customSec, "แดง", 0, 255, function()
		return COL[key].r
	end, function(v)
		setComp(key, "r", v)
	end)
	slider(customSec, "เขียว", 0, 255, function()
		return COL[key].g
	end, function(v)
		setComp(key, "g", v)
	end)
	slider(customSec, "น้ำเงิน", 0, 255, function()
		return COL[key].b
	end, function(v)
		setComp(key, "b", v)
	end)

	buttonRow(customSec, {
		{ "คืนค่าเดิม", function()
			for _, d in ipairs(COLOR_DEFS) do
				if d[1] == key then
					COL[key] = { r = d[3], g = d[4], b = d[5], rainbow = false }
				end
			end
			C[key] = Color3.fromRGB(COL[key].r, COL[key].g, COL[key].b)
			buildUI()
		end },
	})
	checkbox(customSec.frame, "สีสายรุ้ง", nxt(customSec), COL[key].rainbow, function(on)
		COL[key].rainbow = on
		if not on then
			C[key] = Color3.fromRGB(COL[key].r, COL[key].g, COL[key].b)
			applyColors()
		end
	end)

	---------------------------------------------------------------
	-- สลับหน้า
	---------------------------------------------------------------
	local pages = {
		home = { page = pageHome, tab = homeLine },
		func = { page = pageFunc, tab = funcLine },
		gear = { page = pageGear, tab = gearLine },
	}

	local function showPage(name)
		lastPage = name
		for k, p in pairs(pages) do
			local on = k == name
			p.page.Visible = on
			p.tab.Visible = on
		end
	end
	homeTab.Activated:Connect(function() showPage("home") end)
	funcTab.Activated:Connect(function() showPage("func") end)
	gearTab.Activated:Connect(function() showPage("gear") end)
	showPage(lastPage)

	-- ผูก UI กับสีหลังสร้างเสร็จ เพื่อให้เปลี่ยนสีได้ทันที
	rebindAll()
	applyColors()
end

---------------------------------------------------------------
-- ปิดสคริปต์
---------------------------------------------------------------
shutdown = function()
	farmAlive = false
	espAlive = false
	gunAlive = false
	flingLoopAlive = false
	flingBusy = false
	clearESP()
	setSheriffButton(false)
	setKnifeButton(false)
	for _, c in ipairs(uiConns) do
		c:Disconnect()
	end
	for _, c in ipairs(coreConns) do
		c:Disconnect()
	end
	table.clear(uiConns)
	table.clear(coreConns)
	table.clear(bindings)
	if gui then
		gui:Destroy()
		gui = nil
	end
end

---------------------------------------------------------------
-- เปิด/ปิด UI
---------------------------------------------------------------
table.insert(coreConns, UIS.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightShift and gui then
		gui.Enabled = not gui.Enabled
	end
end))

-- มือถือ: แตะ 3 นิ้วพร้อมกัน 2 ครั้ง
local active = {}
local peak = 0
local groupStart = 0
local groupMoved = false
local lastTriple = -math.huge

table.insert(coreConns, UIS.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	if next(active) == nil then
		peak = 0
		groupStart = os.clock()
		groupMoved = false
	end
	active[input] = { pos = input.Position }
	peak = math.max(peak, count(active))
end))

table.insert(coreConns, UIS.InputChanged:Connect(function(input)
	local rec = active[input]
	if rec and (input.Position - rec.pos).Magnitude > TAP_MAX_MOVE then
		groupMoved = true
	end
end))

table.insert(coreConns, UIS.InputEnded:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Touch or not active[input] then
		return
	end
	active[input] = nil
	if next(active) ~= nil then
		return
	end
	local now = os.clock()
	if peak == 3 and not groupMoved and (now - groupStart) <= TAP_MAX_TIME then
		if now - lastTriple <= DOUBLE_TAP_GAP then
			lastTriple = -math.huge
			if gui then
				gui.Enabled = not gui.Enabled
			end
		else
			lastTriple = now
		end
	end
end))

buildUI()
