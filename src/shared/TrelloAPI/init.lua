local TrelloAPI = {
	BoardsAPI = require(script:WaitForChild("BoardsAPI")),
	CardsAPI = require(script:WaitForChild("CardsAPI")),
	CommentsAPI = require(script:WaitForChild("CommentsAPI"))
}

return TrelloAPI

