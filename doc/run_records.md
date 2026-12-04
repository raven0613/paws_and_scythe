# 遊戲紀錄與 JSON 匯出

遊戲紀錄用於分析真人操作下的關卡難度、構築成形、牌型出現、貓牌發動與經濟收支。每場從開始到通關、敗北、開始新的一場或正常關閉使用一個 `run_id`，匯出內容包含開局狀態、逐筆事件與狀態變動、共用的牌型組合定義，以及全場摘要。規則入口為 [遊戲規格](spec.md)。

## 使用與保存

畫面上方中央的「匯出本場 JSON」在操作、結算演出、獎勵、商店與結果畫面皆可使用。桌面版開啟另存檔案視窗，網頁版下載 JSON。按下按鈕時擷取目前已提交的紀錄；進行中的場次也能匯出。同場多次匯出保留相同 `run_id`，分析匯入時以這個識別碼選取最新版本。

每次成功操作、正式結算與商店交易後，自動保存至 `user://run_records/current_run.json`。保存先寫入同目錄暫存檔，再取代前一版檔案。這個檔案只保存目前這一場：重新開始、從測試入口開局或重新啟動遊戲後，新的一場第一次保存就取代上一場，要保留的場次以匯出另存並自行管理。通關、敗北與正常關閉的場次保留結果，直到下一場開始。檔案的位置與名稱集中於 `record_config.gd` 的 `DIRECTORY` 與 `FILE_NAME`。按鈕提示文字顯示本機紀錄的完整路徑，保存失敗時顯示錯誤，玩家仍可手動另存記憶體中的紀錄。桌面版的位置依 Godot 使用者資料目錄決定；網頁版的本機資料由瀏覽器管理，下載檔案可自行長期保存。

`outcome` 使用 `in_progress`、`won`、`lost`、`closed`。正常關閉未完成的場次記為 `closed`；程序強制結束或網頁直接關閉時，最後成功保存的檔案可能保留 `in_progress`。這類資料代表截至最後事件的未完成樣本，分析時應與敗北區分。遊戲每次啟動建立新場次。

## 檔案結構

| 欄位 | 內容 |
| --- | --- |
| `schema_version`、`run_id` | JSON 格式版本與場次識別碼 |
| `mode` | 正常遊玩為 `human`；測試入口選擇道具與貓牌開始，以及無視窗啟動檢查皆為 `test` |
| `started_at`、`ended_at`、`elapsed_ms` | UTC 開始／結束時間與經過毫秒；未結束的場次省略結束時間 |
| `engine_version`、`game_version` | 引擎版本與專案版本；專案尚未設定版本時為 `unversioned` |
| `rules`、`rules_hash` | 該場開始時的遊戲、貓牌、商店、貓點心、轉換牌、材質、印章、獎勵與開局半成品設定快照，以及其 SHA-256；貓牌卡池為依類別合併後的 `rules.cats.CARDS` |
| `seeds` | 牌庫、商店與貓牌的實際種子，以字串保存完整整數精度；貓牌的種子決定每關指定的牌型與挖寶貓的錢袋金額 |
| `outcome` | 場次結果。敗北原因在最後狀態的 `loss_reason` |
| `initial_state` | 第一筆 `start` 提交後的完整開局狀態 |
| `events` | 按提交順序排列的操作明細與狀態變動 |
| `group_definitions` | 全場共用的牌型組合陣列，以 `group_id` 作為從零開始的索引 |
| `summary` | 全場、各關、牌型、貓牌、貓點心、操作次數及收支摘要 |

目前的匯出格式為第 14 版。自動保存、桌面另存與網頁下載使用同一種 JSON 排版，一般操作一筆一行，結算的各組得分與各筆效果分行排列。歷史檔案以各自的 `schema_version` 辨識格式。數值保存核心計算精度，座標使用 `[x, y]`，種子與 RNG state 使用字串。遊戲牌以整局唯一的卡牌 ID 記錄，點數、花色、永久加分、材質、印章與印章次數查詢狀態中的 `deck`。`rules_hash` 識別數值設定；比較修改計算程式前後的資料時，應搭配專案版本。實際盤面、抽牌與上架結果是分析依據，種子供同版本調查使用。

## 事件與狀態

每筆事件以 `id`、`kind`、`elapsed_ms`、`detail` 記錄操作，ID 從 1 起連續遞增。`start` 的結果直接讀取 `initial_state`。從第二筆事件起，前一筆完成後的狀態就是這一筆操作前的狀態，套用本筆 `changes` 即得到操作後的狀態。依序套用到最後一筆，即可取得匯出當下的完整狀態，包括進行中場次。

| `changes` 欄位 | 還原方式 |
| --- | --- |
| `set` | 以指定值整個取代同名狀態欄位，空陣列與空物件也是有效值 |
| `splice` | 每個陣列欄位對應 `[起始索引, 移除數量, 插入陣列]`，從索引處移除指定數量，再於同處依序插入新元素 |
| `update` | 依狀態欄位名稱找到對應的物件，將列出的鍵新增或覆寫為指定值 |
| `remove` | 依狀態欄位名稱找到對應的物件，移除列出的鍵 |

按表列順序套用該事件提供的項目，其餘值沿用上一筆狀態。例如 `{"update":{"hand_bonuses":{"pair":30}}}` 將對子的達成分數設為 30，其餘牌型維持原值。狀態涵蓋關卡、目標、分數、金錢、階段、操作額度、手牌、已出牌、盤面、撤銷歷史、容量、整副牌 `deck`、抽牌堆張數、棄牌堆、RNG state、貓牌順序與成長、商店、持有道具 `items`、各牌型達成分數 `hand_bonuses` 與整局達成次數 `hand_counts`。`deck` 依序列出整副牌每張的 `id`、`rank`、`suit`、`bonus`、`material`、依蓋上先後排列的印章 `seals` 與各印章的次數 `charges`，沒有材質時為空字串，永久刪除的牌從中移除；手牌、盤面、歷史與抽牌事件中的卡牌都記為這個 ID。`free_used` 列出本次結算已用過次數的紙箱，`free_counts` 為本次結算動到紙箱、不消耗額度的交換與挖牌次數，`level_digs` 為本關已確認的挖牌次數，`level_places` 為本關放下的牌數，`savings` 列出本關每張撲滿儲存的分數，`nuggets` 列出本關每張金礦累積的金錢，`buried` 依格子列出被壓住的幽靈，`turn_gains` 為本次結算巧手貓計入的挖牌次數與待確認的拆遷累積，`razed_cards` 為本關參與過已獎勵牌型的牌，`swapped` 為本關確認過的交換動到的牌，`group_memory` 列出上次結算記下的牌型連續次數 `lineages`、同一位置的連續次數 `positions`、本關在得分牌型中結算過的牌 `scored`，以及本關是否有一次結算時上次結算的牌型已被破壞 `broken`，`releases` 列出已去除、等待下一次結算入帳的撲滿釋放。`presets` 列出本關預放半成品的格子，`preset_recipe` 為本關採用的半成品，散牌為 `scatter`、隨機為 `random`；`layouts` 依序列出本關與之後排定的形狀 `shape` 與格子 `cells`，規則見 [開局半成品](level_preset.md)。貓牌的被動規則依持有 ID 查詢 `rules.cats.CARDS`。`phase` 區分 `play`、`reward`、`shop`、`result`。

| `kind` | `detail` 與用途 |
| --- | --- |
| `start`、`advance` | 新場次／新關卡，保存預放牌與實際補抽 `draws`，預放牌排在前面並附上放上的格子 `cell` |
| `place` | 卡牌 ID 與放置格；黑洞吸收時 `absorbed` 依序列出被吸收的格子與卡牌，確認時全部永久刪除，`gain` 為加入黑洞的分數合計；疊放在幽靈上時 `covered` 為被壓住的幽靈 |
| `trace` | 描圖紙的卡牌 ID、目標格，以及描圖前的點數 `rank` 與花色 `suit` |
| `swap`、`dig` | 目標格與挖出卡牌，交換另列互換的兩張卡牌 `cards`；用掉次數、不消耗額度的紙箱列於 `boxes`。挖牌另存確認時永久刪除挖掉的牌 `delete`、磁鐵牌回到手牌 `returned`、挖掉結算過的得分牌型中的牌而且組數沒有減少 `steady`，以及失效的結算過牌型 `razed`，每筆為失效前的原始分數 `amount` 與組成的卡牌 |
| `discard` | 棄掉的卡牌及實際補抽 `draws` |
| `undo` | 被撤銷操作與其原始 `undo_event` ID；狀態變動記下額度與紙箱次數的恢復 |
| `settle` | 正式計分結果 `result` 與實際補抽 `draws`；補牌前手牌讀取上一筆狀態的 `hand` |
| `shop_open`、`reroll` | 上架貓牌與道具讀取操作後的 `offers` 與 `item_offers`，重骰另存本次費用 |
| `buy`、`sell` | 貓牌 ID、購買槽位與費用／出售收入；出售另存持有實例編號 |
| `buy_item` | 道具類別與品項 ID（`item.kind`、`item.id`）、槽位、實付金額與 `used`。購買並立即使用時 `used` 為真 |
| `use_item`、`sell_item` | 道具類別、品項 ID 與持有位置。出售記錄實收金額；使用貓點心記錄對應的達成分數變動；使用轉換牌另存目標清單 `targets`、回收桶的收入 `income`、炸藥包去除的卡牌 `removed` 與實際補抽 `draws`；目標清單依點選順序列出卡牌 ID，炸藥包為空格座標，貓跳台為移動的卡牌 ID 與落點座標 |
| `gacha` | 抽卡種類 `family`、抽到的道具 `item` 與實付金額 `cost` |
| `reorder` | 調整後的貓牌順序，操作前的順序可由上一筆狀態讀取 |

只有成功的狀態變更產生事件。操作摘要的 `executed` 是成功執行次數，`retained` 是扣除撤銷後仍保留的次數，包含目前尚待結算的操作；當次待確認內容可由 `history` 查閱。`draws` 集中在實際發牌的事件中，每張包含卡牌 ID 與抽完後的牌庫張數。商店買賣及過關獎勵使用金錢，與分數分別核對。事件時間代表提交時點，涵蓋動畫、閱讀及閒置時間，分析操作節奏時應視為經過時間。

每次取得貓牌分配該場唯一 `cat_instances` 編號，跨關及排序保留；賣掉再買回同名貓牌取得新編號。`cats` 陣列的順序即為效果套用順序。每關摘要保存進關與最後的貓牌順序，結算前的狀態可查當次持有的牌，買賣事件可還原關內持有變動。

## 結算與牌型

`settle.detail.result` 保存正式結算的計算結果，包含高牌、牌型、原始分數、逐組處理後分數、Subtotal、Combo、總分及有序效果事件。效果事件保留來源 `source`、該牌當次形態 `card`、目標、前後數值、運算與倍率；Copy Cat 變身時 `source` 為 `copy`，`card` 為變身對象。各組另存牌的分數合計 `points`、材質與印章的加分 `mark_add`、相乘前的 `base_score` 與材質、印章的倍率 `boosts`、連續得分次數 `streak`、同一位置的連續存在次數 `stood`、上次結算時不存在 `fresh`、含有換過位置的牌 `moved`、老樹貓的倍數 `aging`、成立牌型時各張牌採用的點數 `ranks`，以及占用的區段 `span`，橋樑透明時 `span` 比參與的格子多出這些橋樑。霓虹框的 Combo 倍率以 `mark` 事件記錄，`cell` 為發動的牌所在格。撲滿釋放列於 `releases`，並在事件最後以 `release` 事件逐筆加進總分，`index` 對應 `releases` 的位置。

每次結算的 `result.groups` 保留當次各組的 `group_id`、分數、計分資格 `scoring` 與排除來源 `excluded_by`。用 `group_definitions[group_id]` 查詢牌型種類、方向、依序排列的格子與卡牌 ID，以及由這四項算出的 `fingerprint`。同一組再次結算沿用原 ID，延長、移動或換牌形成新的組合。效果明細中的 `group` 和 `groups` 則索引當次的 `result.groups`，保留效果套用順序。

各關摘要列出每次 `earned`、結算前後累積分數及 `target`，並列出總入帳分、最後達標比例與分數缺口。牌型摘要的口徑如下：

| 指標 | 計算方式 |
| --- | --- |
| `settlement_rate` | 出現該種有效牌型的結算數／全場正式結算數，同次多組算一次 |
| `scoring_settlement_rate` | 該種牌型取得計分資格的結算數／全場正式結算數 |
| `level_rate` | 出現該種有效牌型的關卡數／已開始關卡數，包含尚未結算的關卡 |
| `valid_groups`、`scoring_groups` | 各次結算有效組數及取得計分資格的組數，保留既有牌型再次計分 |
| `new_groups` | 同關首次看到的組合 ID 數，跨關重新計數 |

高牌使用 `high > 0` 表示當次有高牌保底收入，參與出現率；高牌的組數欄位維持零。分母為零時比率為 `null`，表示尚無樣本。各牌型可同時出現，因此各種類出現率可合計超過 100%。

## 貓牌與經濟統計

全場與各關的貓牌摘要以 `held_settlements` 記錄持有該牌的結算數，`effective_settlements` 記錄至少有一筆實際數值效果的結算數，`effective_rate` 為兩者相除。多組受益在同一次結算合併為一次有效結算，`effect_rows` 保留效果明細筆數。被動辨識、容量及選組規則以 `rule_settlements` 記錄持有並套用規則的結算數，Copy Cat 依當次形態判定。局部數值差異描述當下運算，評估移除某張貓牌的整體收益時仍須考慮後續倍率與構築互動。

各關的 `income.components` 保存固定、速通、利息及核心獎勵明細提供的其他收入，`income.reward` 為其合計，出售收入獨立列為 `income.sale`，回收桶的收入列為 `income.conversion`。`expenses.purchase`、`expenses.reroll` 分別保存購買與重骰支出，貓牌與道具的買賣及抽卡機合併計入購買，全場 `summary.money` 另列起始金錢。`summary.items` 依道具類別列出每個品項的購買、使用與出售次數，例如 `summary.items.treat.pair`，購買並使用同時計入購買與使用，抽卡機抽到的轉換牌計入購買。正常場次可核對「起始金錢＋獎勵＋出售＋轉換牌收入－購買－重骰＝最後持有金錢」。

商店事件的 `level` 代表剛通過的關卡，例如第 3 關後的商店屬於第 3 關。商品陣列索引即槽位，空格保留原位。每格保存商品 ID 與當下的 `can_buy`，道具另存類別與 `can_buy_and_use`。依貓牌 ID 查 `rules.cats.CARDS` 的稀有度與 `rules.shop.CAT_PRICES` 的定價，依點心 ID 查 `rules.treats.TREATS` 的名稱與定價，加分等於 `rules.game.HAND_BONUSES` 中同一牌型的開局達成分數，依轉換牌 ID 查 `rules.converts.CARDS` 的名稱、作用對象與定價。購買事件各自保存實付金額。一般購買會增加庫存，購買並立即使用會直接提高對應牌型分數，從庫存使用則同時消耗點心並提高分數。新買貓牌在下一關開始時才計入該關的起始構築。

## 實作與驗證

`run_state.gd` 在成功操作前後發出同步交易訊號，`src/service/run_records/run_recorder.gd` 在提交時記下事件。`record_snapshot.gd` 擷取當下狀態，`state_delta.gd` 計算與還原變動，`record_groups.gd` 管理組合 ID，`record_summary.gd` 在每筆提交時累計統計。`record_json.gd` 統一產生匯出文字，`record_store.gd` 寫入檔案。`src/scripts/run_records/record_export.gd` 串接自動保存與手動匯出，設定集中於 `src/configs/run_records/record_config.gd`。

`tests/run_records/run_records_test.gd` 驗證操作／撤銷、開局與逐筆狀態還原、補牌前手牌、正式結算、Copy Cat 以變身形態記錄效果、既有牌型重複計分、各關統計、貓牌與道具交易、測試模式、新的一場重新開始紀錄與勝敗、點心購買並使用、共用組合 ID、檔案覆寫與新的一場取代上一場的檔案，以及有無訂閱紀錄時的隨機與分數一致性。測試集中於核心邏輯與檔案資料，執行方式為 `godot --headless --path . --script tests/run_records/run_records_test.gd`。
