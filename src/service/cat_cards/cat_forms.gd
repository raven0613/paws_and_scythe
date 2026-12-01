extends RefCounted

const Catalog = preload("res://src/configs/cat_cards/cat_catalog.gd")

# Copy Cat 每關開始時變成持有順序上左側的貓牌，整關維持同一個對象；排在第一位時維持原樣。
# 持有順序為上排左到右、再下排左到右，下排第一張的左側是上排最後一張。
static func assign(ids: Array) -> Dictionary:
	var forms := {}
	for index in range(1, ids.size()):
		if Catalog.CARDS[ids[index]].get("rules", {}).has("copy"):
			forms[ids[index]] = ids[index - 1]
	return forms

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
