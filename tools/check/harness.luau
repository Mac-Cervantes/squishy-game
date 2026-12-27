-- A stand-in Roblox world, strict enough to catch mistakes before a publish:
--   * every class, property, method, event and Enum must exist in Roblox's public API list
--   * property values must be the right type, read-only and locked members cannot be written
--   * real Vector3 / CFrame maths, so positions can be drawn (see tools/render)
--   * server and client run side by side in one world, on a pretend clock
local FAILS = 0
local SAVES, PLAYED, WARNED = 0, {}, 0
local function fail(...)
	FAILS += 1
	print("FAIL", ...)
end
local NOTES = {}
local function note(text)
	if not NOTES[text] then
		NOTES[text] = true
		print("NOTE", text)
	end
end

---------------------------------------------------------------- data types
local V3 = {}
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, _t = "Vector3" }, V3)
end
V3.__index = function(t, k)
	if k == "Magnitude" then
		return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
	elseif k == "Unit" then
		local m = math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
		if m == 0 then m = 1 end
		return v3(t.X / m, t.Y / m, t.Z / m)
	end
	local f = rawget(V3, k)
	if f == nil then error("Vector3 has no member " .. tostring(k), 2) end
	return f
end
local function isV(v) return type(v) == "table" and getmetatable(v) == V3 end
V3.__add = function(a, b) assert(isV(a) and isV(b), "Vector3 + needs two Vector3s") return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) assert(isV(a) and isV(b), "Vector3 - needs two Vector3s") return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V3.__mul = function(a, b)
	if type(a) == "number" then return v3(a * b.X, a * b.Y, a * b.Z) end
	if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
	assert(isV(a) and isV(b), "Vector3 * bad operand")
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b)
	if type(b) == "number" then return v3(a.X / b, a.Y / b, a.Z / b) end
	assert(isV(a) and isV(b), "Vector3 / bad operand")
	return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
function V3.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function V3.Cross(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function V3.Lerp(a, b, t) assert(isV(b) and type(t) == "number", "Vector3:Lerp(Vector3, number)") return a + (b - a) * t end
local Vector3 = { new = function(x, y, z)
	assert((x == nil or type(x) == "number") and (y == nil or type(y) == "number") and (z == nil or type(z) == "number"), "Vector3.new needs numbers")
	return v3(x, y, z)
end, zero = v3(), one = v3(1, 1, 1), xAxis = v3(1, 0, 0), yAxis = v3(0, 1, 0), zAxis = v3(0, 0, 1) }

local CF = {}
local ID = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function mk(p, r) return setmetatable({ p = p, r = r, _t = "CFrame" }, CF) end
local function isC(v) return type(v) == "table" and getmetatable(v) == CF end
CF.__index = function(t, k)
	local r = t.r
	if k == "Position" then return t.p
	elseif k == "X" then return t.p.X elseif k == "Y" then return t.p.Y elseif k == "Z" then return t.p.Z
	elseif k == "LookVector" then return v3(-r[3], -r[6], -r[9])
	elseif k == "RightVector" then return v3(r[1], r[4], r[7])
	elseif k == "UpVector" then return v3(r[2], r[5], r[8])
	elseif k == "Rotation" then return mk(v3(), r) end
	local f = rawget(CF, k)
	if f == nil then error("CFrame has no member " .. tostring(k), 2) end
	return f
end
local function mmul(a, b)
	local o = {}
	for i = 0, 2 do for j = 1, 3 do
		o[i * 3 + j] = a[i * 3 + 1] * b[j] + a[i * 3 + 2] * b[3 + j] + a[i * 3 + 3] * b[6 + j]
	end end
	return o
end
local function mvec(a, v) return v3(a[1] * v.X + a[2] * v.Y + a[3] * v.Z, a[4] * v.X + a[5] * v.Y + a[6] * v.Z, a[7] * v.X + a[8] * v.Y + a[9] * v.Z) end
CF.__mul = function(a, b)
	assert(isC(a), "CFrame * : left side is not a CFrame")
	if isV(b) then return mvec(a.r, b) + a.p end
	assert(isC(b), "CFrame * : right side must be a CFrame or Vector3")
	return mk(mvec(a.r, b.p) + a.p, mmul(a.r, b.r))
end
CF.__add = function(a, v) assert(isC(a) and isV(v), "CFrame + needs a Vector3") return mk(a.p + v, a.r) end
CF.__sub = function(a, v) assert(isC(a) and isV(v), "CFrame - needs a Vector3") return mk(a.p - v, a.r) end
function CF.Inverse(a)
	local r = a.r
	local t = { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] }
	return mk(-mvec(t, a.p), t)
end
function CF.ToWorldSpace(a, b) return a * b end
function CF.ToObjectSpace(a, b) return a:Inverse() * b end
function CF.PointToWorldSpace(a, v) return a * v end
function CF.Lerp(a, b, t) assert(isC(b), "CFrame:Lerp needs a CFrame") return mk(a.p:Lerp(b.p, t), t < 0.5 and a.r or b.r) end
local CFrame = {}
function CFrame.Angles(x, y, z)
	assert(type(x) == "number" and type(y) == "number" and type(z) == "number", "CFrame.Angles needs 3 numbers")
	local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	return mk(v3(), mmul(mmul({ 1, 0, 0, 0, cx, -sx, 0, sx, cx }, { cy, 0, sy, 0, 1, 0, -sy, 0, cy }), { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }))
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.lookAt(at, target, up)
	assert(isV(at) and isV(target), "CFrame.lookAt needs Vector3s")
	up = up or v3(0, 1, 0)
	local look = (target - at).Unit
	local right = look:Cross(up)
	if right.Magnitude < 1e-6 then right = look:Cross(v3(1, 0, 0)) end
	right = right.Unit
	local u = right:Cross(look)
	local back = -look
	return mk(at, { right.X, u.X, back.X, right.Y, u.Y, back.Y, right.Z, u.Z, back.Z })
end
function CFrame.new(a, b, c)
	if a == nil then return mk(v3(), ID) end
	if type(a) == "number" then
		assert(type(b) == "number" and type(c) == "number", "CFrame.new needs 3 numbers")
		return mk(v3(a, b, c), ID)
	end
	assert(isV(a), "CFrame.new needs a Vector3")
	if b ~= nil then return CFrame.lookAt(a, b) end
	return mk(a, ID)
end
CFrame.identity = mk(v3(), ID)

local C3 = {}
C3.__index = C3
local function col(r, g, b) return setmetatable({ R = r, G = g, B = b, _t = "Color3" }, C3) end
function C3.Lerp(a, b, t) assert(type(b) == "table" and getmetatable(b) == C3 and type(t) == "number", "Color3:Lerp(Color3, number)") return col(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
local Color3 = {
	new = function(r, g, b) return col(r or 0, g or 0, b or 0) end,
	fromRGB = function(r, g, b) assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "Color3.fromRGB needs 3 numbers") return col(r / 255, g / 255, b / 255) end,
	fromHSV = function(h, s, v)
		assert(type(h) == "number" and type(s) == "number" and type(v) == "number", "Color3.fromHSV needs 3 numbers")
		local i = math.floor(h * 6)
		local f = h * 6 - i
		local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
		i = i % 6
		if i == 0 then return col(v, t, p) elseif i == 1 then return col(q, v, p) elseif i == 2 then return col(p, v, t) elseif i == 3 then return col(p, q, v) elseif i == 4 then return col(t, p, v) end
		return col(v, p, q)
	end,
}

local function nums(name, ...)
	for i = 1, select("#", ...) do
		assert(type((select(i, ...))) == "number", name .. " needs numbers")
	end
end
local UDim = { new = function(s, o) nums("UDim.new", s or 0, o or 0) return { _t = "UDim", Scale = s or 0, Offset = o or 0 } end }
local function ud2(xs, xo, ys, yo) return { _t = "UDim2", X = UDim.new(xs, xo), Y = UDim.new(ys, yo) } end
local UDim2 = {
	new = function(xs, xo, ys, yo) nums("UDim2.new", xs or 0, xo or 0, ys or 0, yo or 0) return ud2(xs or 0, xo or 0, ys or 0, yo or 0) end,
	fromScale = function(x, y) nums("UDim2.fromScale", x, y) return ud2(x, 0, y, 0) end,
	fromOffset = function(x, y) nums("UDim2.fromOffset", x, y) return ud2(0, x, 0, y) end,
}
local V2 = {}
V2.__index = V2
V2.__add = function(a, b) return setmetatable({ X = a.X + b.X, Y = a.Y + b.Y, _t = "Vector2" }, V2) end
V2.__sub = function(a, b) return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, _t = "Vector2" }, V2) end
local Vector2 = { new = function(x, y) nums("Vector2.new", x or 0, y or 0) return setmetatable({ X = x or 0, Y = y or 0, _t = "Vector2" }, V2) end }
local function typed(tag) return function(...) return { _t = tag, args = { ... } } end end
local PhysicalProperties = { new = function(d, f, e, fw, ew) nums("PhysicalProperties.new", d, f, e, fw or 1, ew or 1) return { _t = "PhysicalProperties", Density = d, Friction = f, Elasticity = e, FrictionWeight = fw or 1, ElasticityWeight = ew or 1 } end }
local NumberRange = { new = function(a, b) nums("NumberRange.new", a, b or a) return { _t = "NumberRange", Min = a, Max = b or a } end }
local ColorSequenceKeypoint = { new = function(t, c) return { _t = "ColorSequenceKeypoint", Time = t, Value = c } end }
local NumberSequenceKeypoint = { new = function(t, v) nums("NumberSequenceKeypoint.new", t, v) return { _t = "NumberSequenceKeypoint", Time = t, Value = v } end }
local NumberSequence = { new = function(a, b)
	if type(a) == "table" then
		for _, k in a do assert(k._t == "NumberSequenceKeypoint", "NumberSequence.new needs keypoints") end
		assert(a[1].Time == 0 and a[#a].Time == 1, "NumberSequence must start at 0 and end at 1")
	else
		nums("NumberSequence.new", a, b or a)
	end
	return { _t = "NumberSequence", a = a, b = b }
end }
local ColorSequence = { new = function(a, b)
	assert(type(a) == "table" and (a._t == "Color3" or a[1] ~= nil), "ColorSequence.new needs a Color3")
	assert(b == nil or (type(b) == "table" and b._t == "Color3"), "ColorSequence.new second value must be a Color3")
	return { _t = "ColorSequence", a = a, b = b or a }
end }
local TweenInfo = { new = function(t, style, dir)
	nums("TweenInfo.new", t)
	assert(style == nil or style.EnumType == "EasingStyle", "TweenInfo style must be an EasingStyle")
	assert(dir == nil or dir.EnumType == "EasingDirection", "TweenInfo direction must be an EasingDirection")
	return { _t = "TweenInfo", Time = t }
end }
local Random = { new = function(seed)
	local state = seed or 12345
	local function next01()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
	return {
		NextNumber = function(_, a, b) if a then return a + (b - a) * next01() end return next01() end,
		NextInteger = function(_, a, b) return a + math.floor(next01() * (b - a + 1)) end,
	}
end }

local enumCache = {}
local Enum = setmetatable({}, { __index = function(_, name)
	local items = ENUMS[name]
	if not items then error("Enum." .. tostring(name) .. " does not exist", 2) end
	if not enumCache[name] then
		local cache = {}
		enumCache[name] = setmetatable({}, { __index = function(_, item)
			if items[item] == nil then error("Enum." .. name .. "." .. tostring(item) .. " does not exist", 2) end
			if not cache[item] then cache[item] = { _t = "EnumItem", Name = item, EnumType = name, Value = items[item] } end
			return cache[item]
		end })
	end
	return enumCache[name]
end })

---------------------------------------------------------------- clock and tasks
local NOW = 0
local queue = {} -- { time, thread, args }
local function run(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		fail("TASK ERROR", tostring(err), debug.traceback(co))
	end
end
local task = {}
function task.spawn(f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	run(co, ...)
	return co
end
function task.defer(f, ...) return task.delay(0, f, ...) end
function task.delay(t, f, ...)
	assert(type(t) == "number" and type(f) == "function", "task.delay(number, function)")
	local co = coroutine.create(f)
	table.insert(queue, { NOW + t, co, { ... } })
	return co
end
function task.wait(t)
	assert(t == nil or type(t) == "number", "task.wait needs a number")
	local co = coroutine.running()
	local start = NOW
	table.insert(queue, { NOW + math.max(t or 0, 1 / 60), co, {} })
	coroutine.yield()
	return NOW - start
end

local function signal()
	local s = { handlers = {}, _t = "RBXScriptSignal" }
	function s:Connect(fn)
		assert(type(fn) == "function", "Connect needs a function")
		local c = { Connected = true }
		function c:Disconnect() c.Connected = false local i = table.find(s.handlers, c) if i then table.remove(s.handlers, i) end end
		c.fn = fn
		table.insert(s.handlers, c)
		return c
	end
	function s:Once(fn)
		local c
		c = s:Connect(function(...) c:Disconnect() fn(...) end)
		return c
	end
	function s:Wait()
		local co = coroutine.running()
		s:Once(function(...) task.spawn(co, ...) end)
		return coroutine.yield()
	end
	function s:Fire(...)
		for _, c in table.clone(s.handlers) do
			if c.Connected then task.spawn(c.fn, ...) end
		end
	end
	return s
end

---------------------------------------------------------------- instances
local function member(class, key)
	local c = class
	while c and API[c] do
		local m = API[c].m[key]
		if m then return m, c end
		c = API[c].s
	end
	return nil
end
local function isA(class, want)
	local c = class
	while c and API[c] do
		if c == want then return true end
		c = API[c].s
	end
	return false
end
local function typeOf(v)
	if type(v) == "table" and rawget(v, "_t") then return rawget(v, "_t") end
	return type(v)
end
local PRIM = { float = "number", double = "number", int = "number", int64 = "number", bool = "boolean", string = "string" }
local SCREEN = Vector2.new(1560, 720) -- a phone held sideways
local Inst = {}
local methods = {}
local game, workspace
local tags, tagSignals = {}, {}
local dataStores = {}
local NEWCOUNT = {}

local ABSTRACT_TRUE = { Visible = true, Enabled = true, CanCollide = true, CanQuery = true, CanTouch = true, CastShadow = true, AutoButtonColor = true, ClipsDescendants = false, Archivable = true, ResetOnSpawn = true }
local ABSTRACT_ENUM = { HorizontalAlignment = "Left", VerticalAlignment = "Top", FillDirection = "Vertical" }
local function defaultFor(self, key, cat, tname, def)
	if key == "AbsoluteSize" or key == "ViewportSize" then return SCREEN end
	if key == "AbsolutePosition" then return Vector2.new(0, 0) end
	if PRIM[tname] == "number" then return tonumber(def) or 0 end
	if PRIM[tname] == "boolean" then
		-- properties that live on abstract classes carry no default in the API list
		if def == "__api_dump_class_not_creatable__" then return ABSTRACT_TRUE[key] == true end
		return def == "true"
	end
	if PRIM[tname] == "string" then return def end
	if cat == "Enum" then
		local e = Enum[tname]
		if ABSTRACT_ENUM[key] then return e[ABSTRACT_ENUM[key]] end
		if ENUMS[tname][def] ~= nil then return e[def] end
		local low, lowName = math.huge, nil
		for item, value in ENUMS[tname] do
			if value < low then low, lowName = value, item end
		end
		return e[lowName]
	end
	if tname == "Vector3" then return key == "Size" and v3(4, 1, 2) or v3() end
	if tname == "CFrame" then return CFrame.identity end
	if tname == "Color3" then return col(0.64, 0.64, 0.64) end
	if tname == "UDim2" then return ud2(0, 0, 0, 0) end
	if tname == "Vector2" then return Vector2.new(0, 0) end
	return nil
end

Inst.__index = function(self, key)
	local props = rawget(self, "_props")
	local class = rawget(self, "ClassName")
	local v = props[key]
	if v ~= nil then return v end
	if key == "Parent" then return nil end
	local m = member(class, key)
	if m then
		local kind, cat, tname, flags, def = string.match(m, "^(.)|([^|]*)|([^|]*)|([^|]*)|(.*)$")
		if string.find(flags, "S") then error(class .. "." .. key .. " is locked to Roblox's own scripts", 2) end
		if string.find(flags, "D") then note("deprecated member used: " .. class .. "." .. key) end
		if kind == "E" then
			local s = signal()
			props[key] = s
			return s
		elseif kind == "F" then
			local f = methods[key]
			if f then return f end
			note("method not acted out by the test: " .. class .. ":" .. key)
			return function() end
		elseif kind == "C" then
			return nil
		end
		if isA(class, "BasePart") and key == "Position" then return props.CFrame.p end
		if key == "WorldPosition" then return props.WorldPosition or v3() end
		return defaultFor(self, key, cat, tname, def)
	end
	for _, c in rawget(self, "_children") do
		if c._props.Name == key then return c end
	end
	error(tostring(key) .. " is not a valid member of " .. class .. ' "' .. tostring(props.Name) .. '"', 2)
end

Inst.__newindex = function(self, key, value)
	local props = rawget(self, "_props")
	local class = rawget(self, "ClassName")
	if rawget(self, "_dead") and key == "Parent" and value ~= nil then error("cannot set the Parent of a destroyed " .. class, 2) end
	local m = member(class, key)
	if not m then error(tostring(key) .. " is not a valid member of " .. class, 2) end
	local kind, cat, tname, flags = string.match(m, "^(.)|([^|]*)|([^|]*)|([^|]*)|")
	if string.find(flags, "S") then error(class .. "." .. key .. " is locked to Roblox's own scripts", 2) end
	if string.find(flags, "R") then error(class .. "." .. key .. " is read-only", 2) end
	if string.find(flags, "D") then note("deprecated member used: " .. class .. "." .. key) end
	if kind == "C" then
		assert(type(value) == "function", class .. "." .. key .. " must be a function")
		props[key] = value
		return
	end
	if kind ~= "P" then error(class .. "." .. key .. " is not a property", 2) end
	local got = typeOf(value)
	if cat == "Enum" then
		if got ~= "EnumItem" or value.EnumType ~= tname then error(class .. "." .. key .. " needs an Enum." .. tname .. ", got " .. got .. (got == "EnumItem" and (" " .. value.EnumType) or ""), 2) end
	elseif cat == "Class" then
		if value ~= nil and (got ~= "Instance" or not isA(value.ClassName, tname)) then error(class .. "." .. key .. " needs a " .. tname .. ", got " .. got, 2) end
	elseif PRIM[tname] then
		if got ~= PRIM[tname] then error(class .. "." .. key .. " needs a " .. PRIM[tname] .. ", got " .. got, 2) end
	elseif tname == "Content" or tname == "ContentId" then
		if got ~= "string" then error(class .. "." .. key .. " needs a string, got " .. got, 2) end
	elseif tname == "Vector3" or tname == "CFrame" or tname == "Color3" or tname == "UDim2" or tname == "UDim" or tname == "Vector2" or tname == "ColorSequence" or tname == "NumberSequence" or tname == "NumberRange" then
		if got ~= tname then error(class .. "." .. key .. " needs a " .. tname .. ", got " .. got, 2) end
	end
	if key == "Parent" then
		local old = props.Parent
		if old then
			local ch = rawget(old, "_children")
			local i = table.find(ch, self)
			if i then table.remove(ch, i) end
		end
		props.Parent = value
		if value then
			table.insert(rawget(value, "_children"), self)
			if value._props.ChildAdded then value._props.ChildAdded:Fire(self) end
		end
		return
	end
	if key == "Position" and isA(class, "BasePart") then
		props.CFrame = mk(value, props.CFrame.r)
		return
	end
	if key == "PrimaryPart" and value and not value:IsDescendantOf(self) then error("PrimaryPart must be inside the model", 2) end
	props[key] = value
	local changed = rawget(self, "_changed")
	if changed and changed[key] then changed[key]:Fire() end
end

local function new(class, parent)
	if not API[class] then error("Instance.new: there is no class " .. tostring(class), 2) end
	NEWCOUNT[class] = (NEWCOUNT[class] or 0) + 1
	local o = setmetatable({ ClassName = class, _props = { Name = class }, _children = {}, _attrs = {}, _t = "Instance" }, Inst)
	if isA(class, "BasePart") then
		o._props.CFrame = CFrame.identity
		o._props.Size = v3(4, 1, 2)
		o._props.Transparency = 0
		o._props.Color = col(0.64, 0.64, 0.64)
	end
	if parent then o.Parent = parent end
	return o
end

function methods:IsA(c) assert(API[c], "IsA: there is no class " .. tostring(c)) return isA(self.ClassName, c) end
function methods:GetChildren() return table.clone(self._children) end
function methods:GetDescendants()
	local out = {}
	local function walk(n) for _, c in n._children do table.insert(out, c) walk(c) end end
	walk(self)
	return out
end
function methods:FindFirstChild(name) for _, c in self._children do if c._props.Name == name then return c end end return nil end
function methods:FindFirstChildOfClass(c) for _, x in self._children do if x.ClassName == c then return x end end return nil end
function methods:FindFirstChildWhichIsA(c) for _, x in self._children do if isA(x.ClassName, c) then return x end end return nil end
function methods:WaitForChild(name)
	for _ = 1, 600 do
		local c = self:FindFirstChild(name)
		if c then return c end
		task.wait(0.05)
	end
	error("WaitForChild waited 30 s for " .. tostring(name) .. " in " .. tostring(self._props.Name), 2)
end
function methods:IsDescendantOf(o)
	local p = self._props.Parent
	while p do
		if p == o then return true end
		p = p._props.Parent
	end
	return false
end
function methods:Destroy()
	for _, c in table.clone(self._children) do c:Destroy() end
	local p = self._props.Parent
	if p then
		local i = table.find(p._children, self)
		if i then table.remove(p._children, i) end
	end
	self._props.Parent = nil
	rawset(self, "_dead", true)
	for tag, list in tags do
		local i = table.find(list, self)
		if i then table.remove(list, i) end
	end
end
function methods:ClearAllChildren() for _, c in table.clone(self._children) do c:Destroy() end end
function methods:GetAttribute(k) return self._attrs[k] end
function methods:SetAttribute(k, v)
	assert(type(k) == "string", "attribute names are strings")
	local t = typeOf(v)
	assert(t == "nil" or t == "string" or t == "number" or t == "boolean" or t == "Vector3" or t == "Color3" or t == "CFrame", "attribute " .. k .. " cannot hold a " .. t)
	if self._attrs[k] ~= v then
		self._attrs[k] = v
		local s = rawget(self, "_attrSignals")
		if s and s[k] then s[k]:Fire() end
	end
end
function methods:GetAttributeChangedSignal(k)
	local s = rawget(self, "_attrSignals")
	if not s then s = {} rawset(self, "_attrSignals", s) end
	s[k] = s[k] or signal()
	return s[k]
end
function methods:GetPropertyChangedSignal(k)
	assert(member(self.ClassName, k), k .. " is not a property of " .. self.ClassName)
	local s = rawget(self, "_changed")
	if not s then s = {} rawset(self, "_changed", s) end
	s[k] = s[k] or signal()
	return s[k]
end
function methods:GetPivot()
	if isA(self.ClassName, "BasePart") then return self._props.CFrame end
	local pp = self._props.PrimaryPart
	if pp then return pp._props.CFrame end
	return rawget(self, "_pivot") or CFrame.identity
end
function methods:PivotTo(cf)
	assert(isC(cf), "PivotTo needs a CFrame")
	if isA(self.ClassName, "BasePart") then self._props.CFrame = cf return end
	local delta = cf * self:GetPivot():Inverse()
	for _, d in self:GetDescendants() do
		if isA(d.ClassName, "BasePart") then d._props.CFrame = delta * d._props.CFrame end
	end
	rawset(self, "_pivot", cf)
end
function methods:GetService(name)
	assert(self == game, "GetService is called on game")
	if not API[name] then error("there is no service called " .. tostring(name), 2) end
	local s = game:FindFirstChildOfClass(name)
	if not s then
		s = new(name)
		s._props.Name = name
		s.Parent = game
	end
	return s
end
function methods:GetPolicyInfoForPlayerAsync(p) return { ArePaidRandomItemsRestricted = POLICY_RESTRICTED == true } end
FUNNEL_LOG = {}
function methods:LogOnboardingFunnelStepEvent(p, step, name)
	assert(self.ClassName == "AnalyticsService" and p.ClassName == "Player" and type(step) == "number" and type(name) == "string", "LogOnboardingFunnelStepEvent(player, number, string)")
	table.insert(FUNNEL_LOG, tostring(p._props.UserId) .. ":" .. tostring(step) .. ":" .. name)
end
ECONOMY_LOG = {}
function methods:LogEconomyEvent(p, flow, currency, amount, balance, kind, sku)
	assert(self.ClassName == "AnalyticsService" and p.ClassName == "Player" and typeOf(flow) == "EnumItem" and flow.EnumType == "AnalyticsEconomyFlowType", "LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType, ...)")
	assert(type(currency) == "string" and type(amount) == "number" and amount > 0 and type(balance) == "number" and balance >= 0 and type(kind) == "string" and (sku == nil or type(sku) == "string"), "LogEconomyEvent(player, flow, string, number, number, string, string?)")
	table.insert(ECONOMY_LOG, { flow = flow.Name, amount = amount, balance = balance, kind = kind, sku = sku })
end
function methods:PromptProductPurchase(p, id) PROMPTED = id end
function methods:GetProductInfo(id, kind) return { PriceInRobux = 25 } end
function methods:GetPlayerByUserId(id)
	for _, p in self:GetPlayers() do if p._props.UserId == id then return p end end
	return nil
end
function methods:GetPlayerFromCharacter(char)
	for _, p in self:GetPlayers() do if p._props.Character == char then return p end end
	return nil
end
function methods:GetPlayers()
	local out = {}
	for _, c in self._children do if c.ClassName == "Player" then table.insert(out, c) end end
	return out
end
function methods:BindToClose(fn) assert(type(fn) == "function") end
local function checkSendable(v, depth)
	local t = typeOf(v)
	if t == "function" or t == "thread" then error("functions cannot be sent through a remote") end
	if t == "table" then
		local n, arr = 0, #v
		for k, x in v do
			n += 1
			if type(k) ~= "string" and type(k) ~= "number" then error("remote tables need string or number keys") end
			checkSendable(x, (depth or 0) + 1)
		end
		if arr > 0 and n ~= arr then error("a table sent through a remote mixes list and named keys (Roblox would drop part of it)") end
	end
end
local function copy(v)
	if type(v) == "table" and not rawget(v, "_t") then
		local o = {}
		for k, x in v do o[k] = copy(x) end
		return o
	end
	return v
end
local LOCAL
function methods:FireClient(player, ...)
	assert(typeOf(player) == "Instance" and player.ClassName == "Player", "FireClient needs a player first")
	checkSendable({ ... })
	if player == LOCAL then self.OnClientEvent:Fire(table.unpack(copy({ ... }))) end
end
function methods:FireAllClients(...) checkSendable({ ... }) self.OnClientEvent:Fire(...) end
function methods:FireServer(...) checkSendable({ ... }) self.OnServerEvent:Fire(LOCAL, ...) end
function methods:InvokeServer(...)
	checkSendable({ ... })
	local fn = self._props.OnServerInvoke
	assert(fn, "nothing answers " .. self._props.Name)
	local result = fn(LOCAL, ...)
	checkSendable(result)
	return copy(result)
end
function methods:GetDataStore(name)
	assert(type(name) == "string")
	dataStores[name] = dataStores[name] or {}
	local data = dataStores[name]
	return {
		GetAsync = function(_, key) return copy(data[key]) end,
		SetAsync = function(_, key, value)
			-- what Roblox can save: plain tables, no mixed keys
			checkSendable(value)
			data[key] = copy(value)
			SAVES += 1
		end,
	}
end
function methods:Create(inst, info, goal)
	assert(typeOf(inst) == "Instance" and typeOf(info) == "TweenInfo" and type(goal) == "table", "TweenService:Create(instance, TweenInfo, goals)")
	for k in goal do
		assert(member(inst.ClassName, k), k .. " is not a property of " .. inst.ClassName .. " (tween)")
	end
	local tween = { Completed = signal(), _t = "Tween" }
	function tween:Play()
		task.delay(info.Time, function()
			if tween._cancelled then return end
			if not rawget(inst, "_dead") then
				for k, v in goal do inst[k] = v end
			end
			tween.Completed:Fire()
		end)
	end
	function tween:Cancel() tween._cancelled = true end
	return tween
end
WAVES = {}
function methods:Play() PLAYED[self._props.Name] = (PLAYED[self._props.Name] or 0) + 1 end
function methods:Stop() end
function methods:CreateHumanoidModelFromDescription(d, rigType)
	assert(d.ClassName == "HumanoidDescription", "needs a HumanoidDescription")
	local rig = new("Model")
	for _, n in { "HumanoidRootPart", "Head", "UpperTorso" } do
		local p = new("Part") p.Name = n p.Size = Vector3.new(2, 2, 1) p.Parent = rig
	end
	new("Animator", new("Humanoid", rig))
	return rig
end
function methods:LoadAnimation(anim)
	assert(anim.ClassName == "Animation", "LoadAnimation needs an Animation")
	local track = { Looped = false, Priority = nil, IsPlaying = false }
	function track:Play() self.IsPlaying = true WAVES[anim.Name] = true end
	function track:Stop() self.IsPlaying = false WAVES[anim.Name] = false end
	return track
end
function methods:AddTag(inst, tag)
	tags[tag] = tags[tag] or {}
	table.insert(tags[tag], inst)
	if tagSignals[tag] then tagSignals[tag]:Fire(inst) end
end
function methods:GetTagged(tag) return table.clone(tags[tag] or {}) end
function methods:GetInstanceAddedSignal(tag) tagSignals[tag] = tagSignals[tag] or signal() return tagSignals[tag] end

local Instance = { new = new }

game = new("DataModel")
game._props.Name = "game"
workspace = game:GetService("Workspace")

---------------------------------------------------------------- loading scripts
local modules = {} -- [ModuleScript instance] = { loaded, value }
local sourceOf = {} -- [script instance] = source key
local baseEnv = getfenv()
local function envFor(scriptInst)
	local env
	env = setmetatable({
		script = scriptInst, game = game, workspace = workspace, task = task, Instance = Instance, Enum = Enum,
		Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, UDim2 = UDim2, UDim = UDim, Vector2 = Vector2,
		NumberRange = NumberRange, PhysicalProperties = PhysicalProperties, NumberSequence = NumberSequence, NumberSequenceKeypoint = NumberSequenceKeypoint, ColorSequenceKeypoint = ColorSequenceKeypoint,
		ColorSequence = ColorSequence, TweenInfo = TweenInfo, Random = Random,
		typeof = typeOf,
		os = { clock = function() return NOW end, time = os.time, date = os.date },
		warn = function(...) print("WARN", ...) WARNED += 1 end,
		wait = function() error("use task.wait, not wait") end,
		spawn = function() error("use task.spawn, not spawn") end,
		delay = function() error("use task.delay, not delay") end,
	}, { __index = baseEnv })
	env.require = function(m)
		assert(typeOf(m) == "Instance" and m.ClassName == "ModuleScript", "require needs a ModuleScript")
		local rec = modules[m]
		if not rec then
			rec = {}
			modules[m] = rec
			local fn, err = loadstring(SOURCES[sourceOf[m]], sourceOf[m])
			if not fn then error("cannot compile " .. sourceOf[m] .. ": " .. tostring(err)) end
			setfenv(fn, envFor(m))
			rec.value = fn()
			assert(rec.value ~= nil, sourceOf[m] .. " returned nothing")
		end
		return rec.value
	end
	return env
end

local function addScript(class, key, name, parent)
	local s = new(class)
	s._props.Name = name
	sourceOf[s] = key
	s.Parent = parent
	return s
end
local function runScript(s)
	local fn, err = loadstring(SOURCES[sourceOf[s]], sourceOf[s])
	if not fn then
		fail("cannot compile " .. sourceOf[s], err)
		return
	end
	setfenv(fn, envFor(s))
	task.spawn(fn)
end

-- one pretend frame: timers first, then the frame events
local function frame(dt)
	NOW += dt
	local due = {}
	for i = #queue, 1, -1 do
		if queue[i][1] <= NOW then
			table.insert(due, table.remove(queue, i))
		end
	end
	table.sort(due, function(a, b) return a[1] < b[1] end)
	for _, item in due do
		run(item[2], table.unpack(item[3]))
	end
	local rs = game:GetService("RunService")
	if rs._props.Heartbeat then rs._props.Heartbeat:Fire(dt) end
	if rs._props.RenderStepped then rs._props.RenderStepped:Fire(dt) end
end
local function pump(seconds, fps)
	local dt = 1 / (fps or 30)
	for _ = 1, math.ceil(seconds / dt) do frame(dt) end
end

-- Prints every visible part as one line of JSON, for tools/render to draw. Off unless asked for.
local function DUMP(rootInst)
	if not WANT_SCENE then return end
	local out = {}
	local function n(x) return string.format("%.3f", x) end
	for _, p in rootInst:GetDescendants() do
		if isA(p.ClassName, "BasePart") and p.Transparency < 1 then
			local shape = p.Shape.Name
			local mesh = p:FindFirstChildOfClass("SpecialMesh")
			if mesh then shape = mesh.MeshType.Name == "Sphere" and "Ellipsoid" or "Cylinder" end
			local cf = p.CFrame
			local r = cf.r
			table.insert(out, string.format('{"s":"%s","z":[%s,%s,%s],"p":[%s,%s,%s],"r":[%s,%s,%s,%s,%s,%s,%s,%s,%s],"c":[%s,%s,%s],"m":"%s","t":%s}',
				shape, n(p.Size.X), n(p.Size.Y), n(p.Size.Z), n(cf.X), n(cf.Y), n(cf.Z), n(r[1]), n(r[2]), n(r[3]), n(r[4]), n(r[5]), n(r[6]), n(r[7]), n(r[8]), n(r[9]),
				n(p.Color.R), n(p.Color.G), n(p.Color.B), p.Material.Name, n(p.Transparency)))
		end
	end
	print("SCENE[" .. table.concat(out, ",") .. "]")
end

-- Prints the interface as it stands as one line of JSON, for tools/render to draw.
local GUI_PROPS = { "Name", "Size", "Position", "AnchorPoint", "BackgroundColor3", "BackgroundTransparency", "Visible", "Rotation", "Text", "TextColor3",
	"TextXAlignment", "TextWrapped", "LayoutOrder", "SizeConstraint", "Enabled", "DisplayOrder", "IgnoreGuiInset", "CornerRadius", "Color", "Thickness", "ApplyStrokeMode",
	"AspectRatio", "AspectType", "DominantAxis", "Padding", "HorizontalAlignment", "VerticalAlignment", "FillDirection", "CellSize", "CellPadding", "PaddingLeft", "PaddingTop",
	"Transparency", "FieldOfView", "ZIndex", "MaxTextSize" }
local function jstr(s)
	return '"' .. string.gsub(string.gsub(string.gsub(s, "\\", "\\\\"), '"', '\\"'), "\n", "\\n") .. '"'
end
local function jval(v)
	local t = typeOf(v)
	if t == "number" then return string.format("%.4f", v)
	elseif t == "boolean" then return tostring(v)
	elseif t == "string" then return jstr(v)
	elseif t == "UDim2" then return string.format("[%.4f,%.1f,%.4f,%.1f]", v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset)
	elseif t == "UDim" then return string.format("[%.4f,%.1f]", v.Scale, v.Offset)
	elseif t == "Vector2" then return string.format("[%.4f,%.4f]", v.X, v.Y)
	elseif t == "Color3" then return string.format("[%.4f,%.4f,%.4f]", v.R, v.G, v.B)
	elseif t == "EnumItem" then return jstr(v.Name)
	elseif t == "ColorSequence" then
		local a, b = v.a, v.b
		return string.format("[[%.4f,%.4f,%.4f],[%.4f,%.4f,%.4f]]", a.R, a.G, a.B, b.R, b.G, b.B)
	elseif t == "NumberSequence" then
		if type(v.a) == "table" then
			local o = {}
			for _, k in v.a do table.insert(o, string.format("[%.3f,%.3f]", k.Time, k.Value)) end
			return "[" .. table.concat(o, ",") .. "]"
		end
		return string.format("[[0,%.3f],[1,%.3f]]", v.a, v.b or v.a)
	end
	return nil
end
local function partJson(p)
	local function n(x) return string.format("%.3f", x) end
	local shape = p.Shape.Name
	local mesh = p:FindFirstChildOfClass("SpecialMesh")
	if mesh then shape = mesh.MeshType.Name == "Sphere" and "Ellipsoid" or "Cylinder" end
	local cf = p.CFrame
	local r = cf.r
	return string.format('{"s":"%s","z":[%s,%s,%s],"p":[%s,%s,%s],"r":[%s,%s,%s,%s,%s,%s,%s,%s,%s],"c":[%s,%s,%s],"m":"%s","t":%s}',
		shape, n(p.Size.X), n(p.Size.Y), n(p.Size.Z), n(cf.X), n(cf.Y), n(cf.Z), n(r[1]), n(r[2]), n(r[3]), n(r[4]), n(r[5]), n(r[6]), n(r[7]), n(r[8]), n(r[9]),
		n(p.Color.R), n(p.Color.G), n(p.Color.B), p.Material.Name, n(p.Transparency))
end
local function guiJson(inst)
	local bits = { '"c":' .. jstr(inst.ClassName) }
	for _, key in GUI_PROPS do
		if member(inst.ClassName, key) and (key ~= "Transparency" or inst.ClassName == "UIGradient") then
			local ok, v = pcall(function() return inst[key] end)
			local j = ok and jval(v)
			if j then table.insert(bits, jstr(key) .. ":" .. j) end
		end
	end
	if inst.ClassName == "ViewportFrame" then
		local parts = {}
		for _, d in inst:GetDescendants() do
			if isA(d.ClassName, "BasePart") and d.Transparency < 1 then table.insert(parts, partJson(d)) end
		end
		table.insert(bits, '"parts":[' .. table.concat(parts, ",") .. "]")
		local cam = inst.CurrentCamera
		if cam then
			local cf = cam.CFrame
			local look = cf.p + cf.LookVector
			table.insert(bits, string.format('"cam":[%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.2f]', cf.X, cf.Y, cf.Z, look.X, look.Y, look.Z, cam.FieldOfView))
		end
	else
		local kids = {}
		for _, c in inst._children do
			if isA(c.ClassName, "GuiBase2d") or isA(c.ClassName, "UIBase") then table.insert(kids, guiJson(c)) end
		end
		table.insert(bits, '"k":[' .. table.concat(kids, ",") .. "]")
	end
	return "{" .. table.concat(bits, ",") .. "}"
end
local function GUISHOT(name, playerGui)
	if not WANT_SCENE then return end
	local kids = {}
	for _, c in playerGui._children do
		if c.ClassName == "ScreenGui" then table.insert(kids, guiJson(c)) end
	end
	print("GUI " .. name .. " [" .. table.concat(kids, ",") .. "]")
end
