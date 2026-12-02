extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")

# Copy Cat 每關開始時變成持有順序上的上一張貓牌，整關維持同一個對象；排在第一位時維持原樣。
# 持有順序為上排左到右、再下排左到右，下排第一張的上一張是上排最後一張。
static func assign(ids: Array) -> Dictionary:
	var forms := {}
	for index in range(1, ids.size()):
		if Catalog.CARDS[ids[index]].get("rules", {}).has("copy"):
			forms[ids[index]] = ids[index - 1]
	return forms

# 進入關卡時變成的貓牌與上一關相同，整局累積的計量從上一關的起點接著計算。
static func continues(form: String, copied: String) -> bool:
	return not form.is_empty() and form == copied

# 維持原樣的 Copy Cat 依目前順序在下一關的形態：form 為會變成的貓牌，沒有上一張時為空字串；
# same 為與上一關變成的貓牌相同。copied 為上一關變成的貓牌。
static func upcoming(ids: Array, forms: Dictionary, copied: String) -> Dictionary:
	var next := assign(ids)
	var result := {}
	for id in ids:
		if Catalog.CARDS[id].get("rules", {}).has("copy") and not forms.has(id):
			var form: String = next.get(id, "")
			result[id] = {"form": form, "same": continues(form, copied)}
	return result

static func card(id: String, forms: Dictionary) -> String:
	return forms.get(id, id)

# 變身後採用對象的完整定義，整局累積的計量改從開始變成這張貓牌時計算。
static func definition(id: String, forms: Dictionary) -> Dictionary:
	if not forms.has(id):
		return Catalog.CARDS[id]
	var form: Dictionary = Catalog.CARDS[forms[id]].duplicate(true)
	if form.has("measure"):
		form.measure = Catalog.COPY_MEASURES.get(form.measure, form.measure)
	return form
