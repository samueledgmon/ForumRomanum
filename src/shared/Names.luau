local MaleNames = {
	"Gaius", "Lucius", "Marcus", "Publius", "Quintus", "Titus", 
	"Tiberius", "Sextus", "Aulus", "Decimus", "Gnaeus", "Spurius", 
	"Manius", "Servius", "Appius", "Numerius"
}

local FemaleNames = {
	"Gaia", "Lucia", "Marca", "Publia", "Quinta", "Tita", 
	"Tiberia", "Sexta", "Aula", "Decima", "Gnaea", "Spuria", 
	"Mania", "Servia", "Appia", "Numeria"
}

local AllNames = {}
local ValidNames = {}

for _, name in ipairs(MaleNames) do
	table.insert(AllNames, name)
	ValidNames[name] = true
end

for _, name in ipairs(FemaleNames) do
	table.insert(AllNames, name)
	ValidNames[name] = true
end

return {
	List = AllNames,
	MaleList = MaleNames,
	FemaleList = FemaleNames,
	IsValid = function(name: string)
		return ValidNames[name] ~= nil
	end,
}

