extends RefCounted

# 開局半成品的形狀：cells 為預放牌的格子，以左上角為原點，形狀以橫向定義，寬度大於或等於高度；weight 為排程抽中形狀的權重。
# 形狀隨機左右或上下翻轉後，以外框中心對準起始格，外框中心落在兩格之間時取左上那一格。
# 同一橫列或直行上有兩張以上的預放牌時，從第一張到最後一張的格子連成一條線，夾在中間、不屬於形狀的格子是線上的空格。
const SHAPES = {
	"hollow_cross": {"weight": 1, "cells": [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]},
	"square": {"weight": 1, "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]},
	"tee": {"weight": 1, "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)]},
	"diagonal": {"weight": 1, "cells": [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3)]},
	"ell": {"weight": 1, "cells": [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]},
	"smile": {"weight": 1, "cells": [Vector2i(0, 0), Vector2i(3, 0), Vector2i(1, 1), Vector2i(2, 1)]},
	"zigzag": {"weight": 1, "cells": [Vector2i(0, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(3, 1)]},
	"row": {"weight": 1, "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]},
	"spaced_row": {"weight": 1, "cells": [Vector2i(0, 0), Vector2i(2, 0), Vector2i(4, 0), Vector2i(6, 0)]},
	"gap_row": {"weight": 1, "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(3, 0), Vector2i(4, 0)]},
}
# 本關之外再預先排定的關數，等級資訊與商店預覽依序顯示這幾關的形狀。
const LOOKAHEAD = 2
