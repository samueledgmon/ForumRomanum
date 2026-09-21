--!strict
local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrelloAPI = require(Shared:WaitForChild("TrelloAPI"))
local BookConfig = require(Shared:WaitForChild("BookConfig"))

local BoardsAPI = TrelloAPI.BoardsAPI

local BookSystemServer = {}

-- =========================
-- Types & State
-- =========================
type Card = { id: string, name: string, idList: string, desc: string }
type CardCache = { name: string, desc: string }

local listNameToId: {[string]: string} = {}
local lastCardIdsByListId: {[string]: {[string]: boolean}} = {}
local cardsByListId: {[string]: {Card}} = {}
local cardByName: {[string]: CardCache} = {}

local templates: {Instance} = {}

-- =========================
-- Markdown Parsing
-- =========================
local function escapeRichText(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function markdownToRichText(markdown: string): string
	local text = escapeRichText(markdown):gsub("\r\n", "\n")

	text = text:gsub("^### (.-)\n", "<b><font size='38'>%1</font></b>\n")
	text = text:gsub("^## (.-)\n", "<b><font size='42'>%1</font></b>\n")
	text = text:gsub("^# (.-)\n", "<b><font size='48'>%1</font></b>\n")
	text = text:gsub("\n### (.-)\n", "\n<b><font size='38'>%1</font></b>\n")
	text = text:gsub("\n## (.-)\n", "\n<b><font size='42'>%1</font></b>\n")
	text = text:gsub("\n# (.-)\n", "\n<b><font size='48'>%1</font></b>\n")

	text = text:gsub("%*%*%*(.-)%*%*%*", "<b><i>%1</i></b>")
	text = text:gsub("%*%*(.-)%*%*", "<b>%1</b>")

	text = text:gsub("(%W)_(.-)_(%W)", "%1<i>%2</i>%3")
	text = text:gsub("^_(.-)_(%W)", "<i>%1</i>%2")
	text = text:gsub("(%W)_(.-)_$", "%1<i>%2</i>")

	text = text:gsub("\n%-%-%-\n", "\n──────────────────────────\n")

	return text
end

local function isInsideTag(chunk: string): boolean
	local lt = select(2, chunk:gsub("<", ""))
	local gt = select(2, chunk:gsub(">", ""))
	return lt > gt
end

local function findNiceCut(text: string, startIndex: number, maxLen: number): number
	local n = #text
	local hardEnd = math.min(startIndex + maxLen - 1, n)
	if hardEnd >= n then return n end

	local searchStart = math.max(startIndex, hardEnd - 200)
	local window = text:sub(searchStart, hardEnd)

	local lastNL = window:match(".*()\n")
	if lastNL then return searchStart + lastNL - 1 end

	local lastSpace = window:match(".*() ")
	if lastSpace then return searchStart + lastSpace - 1 end

	return hardEnd
end

local function paginateRichText(rich: string): {string}
	if #rich == 0 then return { "This book is empty." } end

	local pages = {}
	local i = 1

	while i <= #rich do
		local cut = findNiceCut(rich, i, BookConfig.CHARS_PER_PAGE)
		local chunk = rich:sub(i, cut)

		while #chunk > 0 and isInsideTag(chunk) do
			cut -= 1
			chunk = rich:sub(i, cut)
		end

		if #chunk == 0 then
			cut = math.min(i + BookConfig.CHARS_PER_PAGE - 1, #rich)
			chunk = rich:sub(i, cut)
		end

		pages[#pages + 1] = chunk
		i = cut + 1
	end

	return pages
end

-- =========================
-- Helpers
-- =========================
local function trim(s: string): string
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function splitCSV(s: string): {string}
	local out = {}
	for token in string.gmatch(s, "([^,]+)") do
		token = trim(token)
		if token ~= "" then
			out[#out + 1] = token
		end
	end
	return out
end

local function shuffle<T>(t: {T})
	for i = #t, 2, -1 do
		local j = math.random(1, i)
		t[i], t[j] = t[j], t[i]
	end
end

local function getPrimaryPart(inst: Instance): BasePart?
	if inst:IsA("Model") then
		return (inst :: Model).PrimaryPart
	elseif inst:IsA("BasePart") then
		return inst :: BasePart
	end
	return nil
end

local function ensureStringValue(parent: Instance, name: string, value: string)
	local sv = parent:FindFirstChild(name)
	if not sv then
		sv = Instance.new("StringValue")
		sv.Name = name
		sv.Parent = parent
	end
	(sv :: StringValue).Value = value
end

local function getGroupOverride(group: Model, name: string): string?
	local v = group:FindFirstChild(name)
	if v and v:IsA("StringValue") and v.Value ~= "" then
		return v.Value
	end
	return nil
end

local function getGroupBool(group: Model, name: string): boolean
	local v = group:FindFirstChild(name)
	return (v ~= nil and v:IsA("BoolValue") and v.Value == true)
end

-- =========================
-- Point occupancy
-- =========================
local function getSpawnedBookAtPoint(point: BasePart): Instance?
	local ov = point:FindFirstChild("SpawnedBook")
	if ov and ov:IsA("ObjectValue") then
		return ov.Value
	end
	return nil
end

local function setSpawnedBookAtPoint(point: BasePart, inst: Instance?)
	local ov = point:FindFirstChild("SpawnedBook")
	if not ov then
		ov = Instance.new("ObjectValue")
		ov.Name = "SpawnedBook"
		ov.Parent = point
	end
	(ov :: ObjectValue).Value = inst
end

local function collectPoints(group: Model): {BasePart}
	local pts = {}
	for _, child in ipairs(group:GetChildren()) do
		if child:IsA("BasePart") and child.Name == BookConfig.SPAWN_PART_NAME then
			pts[#pts + 1] = child
		end
	end
	return pts
end

local function collectFreePoints(group: Model): {BasePart}
	local free = {}
	for _, p in ipairs(collectPoints(group)) do
		if not getSpawnedBookAtPoint(p) then
			free[#free + 1] = p
		end
	end
	return free
end

-- =========================
-- Templates
-- =========================
local function loadTemplates()
	local folder = ServerStorage:FindFirstChild(BookConfig.TEMPLATES_FOLDER_NAME)
	if not folder then
		warn("[BookSystem] Template folder not found in ServerStorage:", BookConfig.TEMPLATES_FOLDER_NAME)
		return
	end
	for _, t in ipairs(folder:GetChildren()) do
		if t:IsA("Model") or t:IsA("BasePart") then
			templates[#templates + 1] = t
		end
	end
end

local function cloneTemplate(): Instance?
	if #templates == 0 then return nil end
	return templates[math.random(#templates)]:Clone()
end

-- =========================
-- Binding Interaction
-- =========================
local function resolveStyle(inst: Instance): string
	local v = inst:FindFirstChild("BookStyle")
	if v and v:IsA("StringValue") and v.Value ~= "" then
		return v.Value
	end
	return BookConfig.DEFAULT_STYLE
end

local function getPrompt(inst: Instance): ProximityPrompt?
	if inst:IsA("Model") and inst.PrimaryPart then
		return inst.PrimaryPart:FindFirstChildOfClass("ProximityPrompt")
	elseif inst:IsA("BasePart") then
		return inst:FindFirstChildOfClass("ProximityPrompt")
	end
	return nil
end

local function getOrCreateClickDetector(inst: Instance): ClickDetector?
	local part = inst:IsA("Model") and inst.PrimaryPart or inst:IsA("BasePart") and inst
	if not part then return nil end

	local cd = part:FindFirstChildOfClass("ClickDetector")
	if not cd then
		cd = Instance.new("ClickDetector")
		cd.MaxActivationDistance = 12
		cd.Parent = part
	end
	return cd
end

local function bindBookInteraction(inst: Instance)
	if not (inst:IsA("Model") or inst:IsA("BasePart")) then return end

	local titleValue = inst:FindFirstChild("BookTitle")
	local textValue = inst:FindFirstChild("BookText")
	if not (titleValue and titleValue:IsA("StringValue") and textValue and textValue:IsA("StringValue")) then
		return
	end

	local prompt = getPrompt(inst)
	if prompt then
		if prompt:GetAttribute("BookBound") then return end
		prompt:SetAttribute("BookBound", true)
	else
		local cd = getOrCreateClickDetector(inst)
		if not cd or cd:GetAttribute("BookBound") then return end
		cd:SetAttribute("BookBound", true)
	end

	local style = resolveStyle(inst)

	local function openForPlayer(player: Player)
		local cache = cardByName[inst.Name]
		if not cache then
			BookConfig.ReadBookEvent:FireClient(player, inst.Name, { "This book has no matching Trello card yet." }, style)
			return
		end

		local rich = markdownToRichText(cache.desc)
		local pages = paginateRichText(rich)

		BookConfig.ReadBookEvent:FireClient(player, cache.name, pages, style)
	end

	if prompt then
		prompt.Triggered:Connect(openForPlayer)
	else
		local cd = getOrCreateClickDetector(inst)
		if cd then
			cd.MouseClick:Connect(openForPlayer)
		end
	end
end

-- =========================
-- Trello Fetching
-- =========================
local function resolveListId(listName: string): string?
	if listNameToId[listName] then
		return listNameToId[listName]
	end

	local id = BoardsAPI.GetListID(BookConfig.BOARD_ID, listName)
	if not id then
		warn("[BookSystem] Trello list not found:", listName)
		return nil
	end

	listNameToId[listName] = id
	return id
end

local function fetchAndCacheBoard(): boolean
	local ok, res = pcall(function()
		return BoardsAPI.GetCardsOnBoard(BookConfig.BOARD_ID)
	end)
	if not ok then
		warn("[BookSystem] GetCardsOnBoard failed:", res)
		return false
	end

	local raw = res :: {any}
	cardsByListId = {}
	cardByName = {}

	for _, c in ipairs(raw) do
		if c and c.id and c.name and c.idList then
			local card: Card = {
				id = tostring(c.id),
				name = tostring(c.name),
				idList = tostring(c.idList),
				desc = tostring(c.desc or ""),
			}
			
			cardsByListId[card.idList] = cardsByListId[card.idList] or {}
			table.insert(cardsByListId[card.idList], card)
			
			cardByName[card.name] = { name = card.name, desc = card.desc }
		end
	end

	return true
end

-- =========================
-- Group / Spawn Mechanics
-- =========================
local function getGroupListNames(group: Model): {string}
	local listsSV = group:FindFirstChild(BookConfig.GROUP_LISTS_VALUE_NAME)
	if listsSV and listsSV:IsA("StringValue") and listsSV.Value ~= "" then
		return splitCSV(listsSV.Value)
	end
	return { group.Name }
end

local function getAllowedListIds(group: Model): {string}
	local ids: {string} = {}
	for _, name in ipairs(getGroupListNames(group)) do
		local id = resolveListId(name)
		if id then
			ids[#ids + 1] = id
		end
	end
	return ids
end

local function spawnBook(card: Card, point: BasePart, group: Model, style: string?, action: string?)
	if getSpawnedBookAtPoint(point) then return end

	local book = cloneTemplate()
	if not book then return end

	book.Name = card.name
	book:SetAttribute("TrelloCardId", card.id)

	ensureStringValue(book, "BookTitle", card.name)
	ensureStringValue(book, "BookText", "")
	if style then ensureStringValue(book, "BookStyle", style) end
	if action then ensureStringValue(book, "ActionText", action) end

	book.Parent = group

	local base = getPrimaryPart(book)
	if not base then
		book:Destroy()
		return
	end

	local direction = point.CFrame.RightVector
	local up = point.CFrame.UpVector
	local targetCF = CFrame.fromMatrix(point.Position, direction, up)
	targetCF *= CFrame.Angles(math.rad(-90), 0, 0)
	targetCF *= CFrame.Angles(0, 0, math.rad(90))

	if book:IsA("Model") then
		(book :: Model):PivotTo(targetCF)
	else
		(base :: BasePart).CFrame = targetCF
	end

	setSpawnedBookAtPoint(point, book)

	-- Bind it immediately upon spawning
	bindBookInteraction(book)

	book.AncestryChanged:Connect(function(_, parent)
		if parent == nil and getSpawnedBookAtPoint(point) == book then
			setSpawnedBookAtPoint(point, nil)
		end
	end)
end

local function spawnedCardIdSet(group: Model): {[string]: boolean}
	local set: {[string]: boolean} = {}
	for _, child in ipairs(group:GetChildren()) do
		local id = child:GetAttribute("TrelloCardId")
		if id then set[tostring(id)] = true end
	end
	return set
end

local function cardsForAllowedLists(allowedIds: {string}): {Card}
	local out: {Card} = {}
	local seen: {[string]: boolean} = {}

	for _, listId in ipairs(allowedIds) do
		local bucket = cardsByListId[listId]
		if bucket then
			for _, c in ipairs(bucket) do
				if not seen[c.id] then
					seen[c.id] = true
					out[#out + 1] = c
				end
			end
		end
	end

	return out
end

local function enforceMinimum(group: Model, allowedIds: {string}, style: string?, action: string?)
	local free = collectFreePoints(group)
	if #free == 0 then return end

	local existing = spawnedCardIdSet(group)
	local allCards = cardsForAllowedLists(allowedIds)
	shuffle(allCards)
	shuffle(free)

	for _, card in ipairs(allCards) do
		if #free == 0 then break end
		if not existing[card.id] then
			local p = table.remove(free, 1)
			spawnBook(card, p, group, style, action)
			existing[card.id] = true
		end
	end
end

local function fillEmptyPoints(group: Model, allowedIds: {string}, style: string?, action: string?)
	local pts = collectPoints(group)
	local pool = cardsForAllowedLists(allowedIds)
	if #pool == 0 then return end

	shuffle(pool)

	for _, point in ipairs(pts) do
		if getSpawnedBookAtPoint(point) then continue end
		if math.random() <= BookConfig.INITIAL_FILL_CHANCE then
			local card = pool[math.random(#pool)]
			spawnBook(card, point, group, style, action)
		end
	end
end

local function spawnNewCards(group: Model, allowedIds: {string}, style: string?, action: string?)
	local free = collectFreePoints(group)
	if #free == 0 then return end

	local newCards: {Card} = {}

	for _, listId in ipairs(allowedIds) do
		local lastSet = lastCardIdsByListId[listId]
		local nowBucket = cardsByListId[listId]
		if not nowBucket then continue end
		if not lastSet then continue end

		for _, card in ipairs(nowBucket) do
			if not lastSet[card.id] then
				newCards[#newCards + 1] = card
			end
		end
	end

	if #newCards == 0 then return end

	shuffle(newCards)
	shuffle(free)

	local first = table.remove(newCards, 1)
	local p0 = table.remove(free, 1)
	spawnBook(first, p0, group, style, action)

	for _, card in ipairs(newCards) do
		if #free == 0 then break end
		if math.random() <= BookConfig.NEW_CARD_SPAWN_CHANCE then
			local p = table.remove(free, 1)
			spawnBook(card, p, group, style, action)
		end
	end
end

local function gatherAllNeededListIds(spawnFolder: Instance): {string}
	local set: {[string]: boolean} = {}
	local ids: {string} = {}

	for _, group in ipairs(spawnFolder:GetChildren()) do
		if not group:IsA("Model") then continue end
		for _, listId in ipairs(getAllowedListIds(group)) do
			if not set[listId] then
				set[listId] = true
				ids[#ids + 1] = listId
			end
		end
	end

	return ids
end

local function snapshotLists(listIds: {string})
	for _, listId in ipairs(listIds) do
		local set: {[string]: boolean} = {}
		local bucket = cardsByListId[listId]
		if bucket then
			for _, card in ipairs(bucket) do
				set[card.id] = true
			end
		end
		lastCardIdsByListId[listId] = set
	end
end

-- =========================
-- Public API
-- =========================
function BookSystemServer.Start()
	loadTemplates()

	local spawnFolder = Workspace:WaitForChild(BookConfig.SPAWN_FOLDER_NAME)

	-- Initial bind of existing books (ambiance)
	for _, inst in ipairs(workspace:GetDescendants()) do
		if inst:FindFirstChild("BookTitle") and inst:FindFirstChild("BookText") then
			bindBookInteraction(inst)
		end
	end

	workspace.DescendantAdded:Connect(function(inst)
		if inst:FindFirstChild("BookTitle") and inst:FindFirstChild("BookText") then
			bindBookInteraction(inst)
		end
	end)

	-- Poll Loop
	task.spawn(function()
		-- Initial Poll
		if fetchAndCacheBoard() then
			local allListIds = gatherAllNeededListIds(spawnFolder)
			snapshotLists(allListIds)

			for _, group in ipairs(spawnFolder:GetChildren()) do
				if not group:IsA("Model") then continue end
				local allowedIds = getAllowedListIds(group)
				local style = getGroupOverride(group, BookConfig.GROUP_STYLE_VALUE_NAME)
				local action = getGroupOverride(group, BookConfig.GROUP_ACTION_VALUE_NAME)

				if getGroupBool(group, BookConfig.GROUP_ENFORCE_BOOL_NAME) then
					enforceMinimum(group, allowedIds, style, action)
				end
				fillEmptyPoints(group, allowedIds, style, action)
			end
		end

		-- Loop
		while true do
			task.wait(BookConfig.POLL_SECONDS)
			
			if fetchAndCacheBoard() then
				for _, group in ipairs(spawnFolder:GetChildren()) do
					if not group:IsA("Model") then continue end
					local allowedIds = getAllowedListIds(group)
					local style = getGroupOverride(group, BookConfig.GROUP_STYLE_VALUE_NAME)
					local action = getGroupOverride(group, BookConfig.GROUP_ACTION_VALUE_NAME)

					spawnNewCards(group, allowedIds, style, action)

					if getGroupBool(group, BookConfig.GROUP_ENFORCE_BOOL_NAME) then
						enforceMinimum(group, allowedIds, style, action)
					end
				end

				local allListIds = gatherAllNeededListIds(spawnFolder)
				snapshotLists(allListIds)
			end
		end
	end)
end

return BookSystemServer
