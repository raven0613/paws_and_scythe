extends RefCounted

# 測試從空盤開始：本關的預放牌回到抽牌堆頂端，發牌紀錄只留下抽到手上的牌，起始格重新開放。
static func clear(game: RefCounted) -> void:
	for cell in game.presets:
		game.deck.draw_pile.append(game.board[cell])
		game.board.erase(cell)
	game.presets.clear()
	game.last_draw.assign(game.last_draw.filter(func(entry: Dictionary): return not entry.has("cell")))
