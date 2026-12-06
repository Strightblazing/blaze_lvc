--[[
---------------------------------------------------
BLAZE LVC - VEHICLE LIST (server)
---------------------------------------------------
Finds every vehicle the server knows about, for the /lvcsetup vehicle list:
  - vehicles.meta files of every running resource (data_file 'VEHICLE_METADATA_FILE'),
    grouped by the resource they come from (your vehicle packs)
  - the shared vehicle list of qbx_core (or qb-core), for labels and for cars that have no meta
A car found in both shows once. Run again from the menu with "Search resources again".
---------------------------------------------------
]]
local RES = GetCurrentResourceName()
local SETUP = Config.Setup or { }

BLVC_VEHICLES = { groups = { }, by_model = { }, scanned = false }

local function Started(res)
	local s = GetResourceState(res)
	return s == 'started' or s == 'starting'
end

local function Slashes(path)
	return (path:gsub('\\', '/'))
end

local function IsWindows(root)
	return root:match('^%a:') ~= nil or os.getenv('OS') == 'Windows_NT'
end

--- Every *.meta file inside a resource, as paths relative to it ('data/sams/vehicles.meta').
--- Only needed when a resource lists its meta files with a * in the path.
local listing_failed = false
local function ListMetaFiles(res)
	local root = GetResourcePath(res)
	if not root or root == '' or not io or not io.popen then
		listing_failed = true
		return { }
	end
	local cmd
	if IsWindows(root) then
		cmd = ('dir /s /b /a-d "%s\\*.meta" 2>nul'):format(root:gsub('/', '\\'))
	else
		cmd = ('find "%s" -type f -name "*.meta" 2>/dev/null'):format(root)
	end
	local ok, handle = pcall(io.popen, cmd)
	if not ok or not handle then
		listing_failed = true
		return { }
	end
	local base = Slashes(root):lower():gsub('/+$', '') .. '/'
	local out = { }
	for line in handle:lines() do
		local full = Slashes(line:gsub('[\r\n]+$', ''))
		if full:lower():sub(1, #base) == base then
			out[#out + 1] = full:sub(#base + 1)
		end
	end
	handle:close()
	return out
end

--- 'data/**/vehicles.meta' -> Lua pattern (any case, any folders for **)
local function GlobPattern(glob)
	local p = Slashes(glob):lower():gsub('^%./', '')
	p = p:gsub('[%-%.%+%[%]%(%)%$%^%%%?]', '%%%0')
	p = p:gsub('%*%*/?', '\1'):gsub('%*', '[^/]*'):gsub('\1', '.-')
	return '^' .. p .. '$'
end

--- The path written in a data_file line (stored by FiveM as a JSON string)
local function ExtraPath(raw)
	if type(raw) ~= 'string' then return end
	local ok, value = pcall(json.decode, raw)
	if ok and type(value) == 'string' then return value end
	if ok and type(value) == 'table' and type(value[1]) == 'string' then return value[1] end
	return (raw:gsub('^"', ''):gsub('"$', ''))
end

--- Spawn names in one vehicles.meta
local function ModelsInMeta(text, into)
	for name in text:gmatch('<modelName>%s*([^<]-)%s*</modelName>') do
		if name ~= '' then
			into[#into + 1] = name:lower()
		end
	end
end

--- { 'sams_amb', 'emscharger', ... } from one resource's vehicles.meta files
local function ModelsOfResource(res)
	local models, files = { }, { }
	local n = GetNumResourceMetadata(res, 'data_file') or 0
	local listing
	for i = 0, n - 1 do
		if GetResourceMetadata(res, 'data_file', i) == 'VEHICLE_METADATA_FILE' then
			local path = ExtraPath(GetResourceMetadata(res, 'data_file_extra', i))
			if path then
				if path:find('*', 1, true) then
					listing = listing or ListMetaFiles(res)
					local pattern = GlobPattern(path)
					for _, rel in ipairs(listing) do
						if rel:lower():match(pattern) then files[rel] = true end
					end
				else
					files[(Slashes(path):gsub('^%./', ''))] = true
				end
			end
		end
	end
	for rel in pairs(files) do
		local text = LoadResourceFile(res, rel)
		if text then ModelsInMeta(text, models) end
	end
	return models
end

--- Shared vehicle list of the framework: { [spawn name] = { label, category } }
local function FrameworkVehicles()
	local out = { }
	local list
	if Started('qbx_core') then
		local ok, res = pcall(function() return exports.qbx_core:GetVehiclesByName() end)
		list = ok and res or nil
	elseif Started('qb-core') then
		local ok, res = pcall(function() return exports['qb-core']:GetCoreObject().Shared.Vehicles end)
		list = ok and res or nil
	end
	for key, v in pairs(list or { }) do
		if type(v) == 'table' then
			local model = tostring(v.model or key):lower()
			local label = v.name and ((v.brand and v.brand ~= '' and (v.brand .. ' ') or '') .. v.name) or nil
			out[model] = { label = label, category = v.category and tostring(v.category):lower() or nil }
		end
	end
	return out
end

local function Title(text)
	return (text:gsub('^%l', string.upper))
end

--- Builds BLVC_VEHICLES:
---   groups   = { { key, label, kind = 'resource' | 'qbox', models = { { model, label, category, qbox, meta } } } }
---   by_model = { [spawn name] = group key }
function BlazeLVC_ScanVehicles()
	local use_meta = SETUP.scanMeta ~= false
	local use_qbox = SETUP.scanFramework ~= false
	local fw = use_qbox and FrameworkVehicles() or { }
	local groups, by_model, by_key = { }, { }, { }
	listing_failed = false

	local function Add(key, label, kind, model)
		if by_model[model] then return end
		local g = by_key[key]
		if not g then
			g = { key = key, label = label, kind = kind, models = { } }
			by_key[key] = g
			groups[#groups + 1] = g
		end
		local info = fw[model]
		g.models[#g.models + 1] = {
			model = model,
			label = info and info.label or nil,
			category = info and info.category or nil,
			qbox = info ~= nil,
			meta = kind == 'resource',
		}
		by_model[model] = key
	end

	if use_meta then
		for i = 0, GetNumResources() - 1 do
			local res = GetResourceByFindIndex(i)
			if res and res ~= RES and Started(res) then
				local models = ModelsOfResource(res)
				table.sort(models)
				for _, model in ipairs(models) do
					Add(res, res, 'resource', model)
				end
			end
		end
	end

	-- framework cars without a vehicles.meta of their own (mostly the base game ones), by category
	local rest = { }
	for model in pairs(fw) do
		if not by_model[model] then rest[#rest + 1] = model end
	end
	table.sort(rest)
	for _, model in ipairs(rest) do
		local cat = fw[model].category or 'other'
		Add('qbox:' .. cat, 'Qbox: ' .. Title(cat), 'qbox', model)
	end

	table.sort(groups, function(a, b)
		if a.kind ~= b.kind then return a.kind == 'resource' end
		return a.key:lower() < b.key:lower()
	end)

	BLVC_VEHICLES = { groups = groups, by_model = by_model, scanned = true }
	local n = 0
	for _ in pairs(by_model) do n = n + 1 end
	print(('^2[blaze_lvc]^7 Vehicle list: %d vehicle(s) in %d group(s).'):format(n, #groups))
	if listing_failed then
		print('^3[blaze_lvc]^7 Could not search resource folders, so vehicles.meta paths written with a * were skipped.')
	end
	return BLVC_VEHICLES
end
