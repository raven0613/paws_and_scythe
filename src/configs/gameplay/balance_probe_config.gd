extends RefCounted

# 固定資源、無貓卡或技能的基線策略：四次結算共放十六張，加上開局半成品的四張剛好放滿標準容量。
const PLAYS_BY_TURN = [6, 5, 3, 2]
const SAMPLE_COUNT = 32
const SEED = 72603
