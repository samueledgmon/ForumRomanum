local Names = {
	-- Male forms
	"Gaius", "Lucius", "Marcus", "Publius", "Quintus", "Titus", 
	"Tiberius", "Sextus", "Aulus", "Decimus", "Gnaeus", "Spurius", 
	"Manius", "Servius", "Appius", "Numerius",
	
	-- Female forms
	"Gaia", "Lucia", "Marca", "Publia", "Quinta", "Tita", 
	"Tiberia", "Sexta", "Aula", "Decima", "Gnaea", "Spuria", 
	"Mania", "Servia", "Appia", "Numeria"
}

-- Creating a hash map for O(1) lookup on the server to validate names quickly
local ValidNames = {}
for _, name in ipairs(Names) do
	ValidNames[name] = true
end

return {
	List = Names,
	IsValid = function(name: string)
		return ValidNames[name] ~= nil
	end,
}

