# 核心放牌區

`src/nodes/gameplay.tscn` 使用 `src/scenes/board/board.tscn`，牌陣節點隨主畫面鋪滿完整背景。格子座標可向四個方向延伸，牌陣顯示於四周黑邊及固定介面下層，露出的背景呈現其完整形狀。自動適配使用黑邊與固定介面內的安全範圍計算中心及縮放，繪製範圍持續覆蓋整個背景。

## 場景責任

`playing_card.tscn` 呈現卡牌牌面、陰影、overlay、stamp 與最上層的牌型標示，根 Control 提供格位與選取輸入，`visual` 子節點包含所有卡面圖層及標示，承接成立牌型時逐張上彈、微幅回落與同時歸位的位移。遊戲以 [遊戲牌](deck.md#遊戲牌) 的點數與花色設定牌面及對應顏色；同一張牌在手牌與牌陣間移動時沿用同一個場景實例，保留附加圖層。手牌選取使用向上位移，點擊同一張可取消，支援同時選取多張；按下後未拖曳就放開才切換選取。手牌可操作時，滑鼠進入的牌拉到最上層：未選取的牌以 Back Out 上浮，選取中的牌已因選取上移，改為原地呼吸一次。兩者同時以卡牌中心為軸透視傾斜：滑鼠所在的一側往後壓，左右與上下的角度依滑鼠在牌面上的位置變化，越靠牌緣越斜，傾斜平滑跟隨滑鼠移動，尺寸維持原樣。離開時以 Quad Out 歸位並回正，歸位期間位於其他手牌上層、Hover 中的牌下層。滑鼠停在牌上點擊選取時，浮起隨牌往上跳的同時收回並呼吸一次；取消選取時浮起升回。位移、縮放與透視作用於 `visual` 子節點，牌底、花色、角落數字與牌型標示共用 `src/scripts/motion/card_tilt.gdshader` 的同一個透視平面，根 Control 固定在槽位負責輸入，浮起期間 Hover 範圍維持不變；呼吸途中移出時播完剩餘的部分。發牌、出牌、棄牌、撤銷與結算鎖定手牌時，Hover 中與歸位中的牌立即回到原位與原圖層。

`src/scenes/card_placement/card_placement.tscn` 使用底色、外框與加號素材，提供 `Initial`、`Available` 兩種狀態。Initial 在下方顯示「放置第一張牌」；Available 顯示加號。點擊待放格送出 `placement_requested(cell)`，合法座標由 board 提供。空盤直接顯示中心起始格，選取一張手牌後啟用點擊。已有卡牌時，本次仍有出牌額度且場上未達容量上限，並且恰好選取一張手牌或正在拖曳手牌，才顯示待放格；出牌後、取消選取、選取多張及進入場上操作模式時收起。拖曳期間 board 依游標位置鎖定最近的合法待放格，被鎖定的格子使用 Hover 配色並以 Back Out 放大，解除時縮回。顯示與收起均使用透明度與縮放補間。收起時立即釋放滑鼠輸入，讓空白處可拖曳鏡頭。

`board.tscn` 的 `content/cards` 包含實際的 playing_card，`content/placements` 包含依規則生成的 card_placement。空盤提供中心初始格；其餘情況收集所有實體卡牌上下左右的空位，合併重複格子並排除已有卡牌的位置。新一關沒有預放牌、場上只有錨牌、還沒放下本關的牌時，gameplay 將核心的 `start_open` 交給 board，中心初始格以 Initial 狀態另外加入待放格，放下第一張後收起；開局有 [預放的半成品](level_preset.md) 時起始格收起，待放格從預放牌與錨牌周圍收集。選取或拖曳的手牌可以疊放到幽靈上時，gameplay 把這些格子交給 board，待放格出現在幽靈上方；`content/placements` 圖層在 `content/cards` 之上，`content/buried` 圖層在卡牌之下，顯示被壓住的幽靈，依 `board_config.gd` 的 `BURIED_OFFSET` 從上方的牌左上方露出一角。選取或拖曳空降牌時，gameplay 將 board 的範圍設為空降印章的兩圈，改為收集每張實體卡牌外圍兩圈以內、斜角也算的空位，放下或取消後恢復。環狀結構內的空格及孤立牌群周圍的空位套用相同規則。合法空位在更新時沿用既有實例，移除的空位完成退場補間後釋放。

## 遊戲串接

`src/scripts/gameplay/gameplay.gd` 將 `src/service/gameplay/run_state.gd` 的手牌、牌陣與操作狀態更新至場景，連接選牌、待放格、操作列、牌型清單及關卡結果。所有操作先通過核心規則，再由畫面呈現結果。放牌可點擊待放格，也可拖曳手牌：本次仍可出牌，或拖曳的是有牌可以描圖的描圖紙時，手牌按住移動超過 `START_DISTANCE` 送出 `drag_requested`，gameplay 清除原有選取與場上操作模式，手牌區保留空出的槽位，由 `src/scripts/hand_area/card_drag.gd` 接手卡牌跟隨游標並鎖定落點。游標與合法待放格中心的距離在 `SNAP_RANGE` 倍格子對角線以內時鎖定最近的一格，游標位於固定介面上時不鎖定。拖曳描圖紙時，gameplay 把核心 `trace_cells` 提供的場上牌交給 board 的 `set_traceable`，這些牌同樣以牌面中心參與鎖定，鎖定時牌面亮起；描圖紙打在幽靈上時描圖，幽靈所在格不顯示疊放的待放格。放開後落在可以描圖的牌上時描圖，其餘由核心放牌，成功時卡牌拍入格子，其餘情況飛回原槽位；手牌放不下、也沒有牌可以描圖時不會被拖起，還有出牌額度時頂部場上張數彈跳提示。拖曳期間暫停盤面與 Combo 的 Hover、資訊 Hover、鏡頭及其他操作，動態詳見 [卡牌動作演出](gameplay_controls.md#放牌交換挖牌與棄牌演出)。放牌、交換、挖牌共用後進先出的操作歷史，撤銷時同時還原牌位、手牌位置與額度；棄牌與補抽立即確認。放牌、拖曳落點的分派與撤銷的演出由 `src/scripts/gameplay/play_actions.gd` 處理，點選與拖曳的描圖，以及挖牌、交換與轉換牌的選牌模式由 `card_actions.gd` 處理。

盤面可操作時，滑鼠進入場上卡牌，該牌的卡面以自身中心呼吸一次：以 Quart Out 快速放大，再以 Sine In Out 縮回原尺寸，播放期間位於其他牌上層；移出後播完剩餘的部分，重新進入時從當下尺寸接續。Hover 以滑鼠位置比對卡牌格位，Combo 清單、手牌區、操作按鈕與黑邊等固定介面遮住的位置不觸發；縮放作用於 `visual` 子節點，格位與輸入維持原狀。牌型回饋、結算與卡牌動作期間由各自的演出接手卡面，呼吸立即恢復原尺寸並暫停。場上卡牌在挖牌模式可點擊挖除，在交換模式可依序選取兩張交換；選牌模式中不能作用的牌整張變暗，顏色為 `playing_card_config.gd` 的 `DIM_COLOR`；炸藥包的選牌模式改以待放格作為目標。場上的牌不可點選時仍接收滑鼠進出，滑過時顯示牌面、材質與印章的 Hover。卡面的材質與印章標示由 `src/scripts/playing_card/card_marks.gd` 繪製，詳見 [材質與印章](card_marks.md#卡面與-hover)。點按盤面上沒有卡牌與待放格的位置時送出 `background_tapped`，滑鼠左鍵與觸控共用 `board_config.gd` 的 `TAP_DISTANCE` 判定點按，轉換牌的選牌模式以此取消。主要牌型依類型使用微暗描邊，一般操作時滑過 Combo 清單，該組卡牌以整組外接矩形中心平滑放大，移開後平滑恢復；卡牌格位和計分資料保持原值，交叉牌依當前組合的中心縮放。牌型回饋期間保留 combo 說明並照常操作，完成後依游標所在列恢復 Hover 放大；成立與消失流程詳見 [牌型回饋](group_feedback.md)。結算沿用預覽所採用的分組，保留場上卡牌，並依關卡結果補牌、進入過關獎勵或顯示結果畫面。完整規則與責任分工見 [核心遊戲流程](core_gameplay.md)。

## 鏡頭與設定

`src/scripts/board/board_camera.gd` 負責鏡頭適配、平移與縮放。自動追蹤預設開啟，以所有場上實體牌及合法待放格的外接矩形為準，包含當下隱藏的待放格；場上結構改變時平滑適配。完整牌陣置中於黑邊及固定介面內的安全區，四周保留間隙。玩家可在空白背景以滑鼠左鍵或中鍵拖曳，使用滾輪及 Mac 觸控板捲動以游標為中心縮放，手機則以雙指中點捏合縮放。Zoom In／Out 按鈕以安全區中心平滑縮放，Reset 與 Auto 共用完整適配。手動視角維持至下一次牌陣結構變動；關閉追蹤後由玩家控制，重新開啟時立即平滑適配。場景分工、觸控判定與安全區算法詳見 [鏡頭控制、牌庫與金錢](gameplay_controls.md)。

格距、鏡頭邊距、縮放上下限與動畫時間集中於 `src/configs/board/board_config.gd`，出牌上限共用 `src/configs/gameplay/game_rules.gd`。待放格提示、顏色、補間及被鎖定時的放大倍率與時間集中於 `src/configs/card_placement/card_placement_config.gd`，拖曳的起始距離、浮起、跟隨、擺動與吸附集中於 `src/configs/hand_area/card_drag_config.gd`，手牌向上位移量由 `src/configs/hand_area/hand_area_config.gd` 的 `SELECTED_OFFSET` 控制，場上卡牌與選取中手牌共用的呼吸倍率、放大與縮回時間及場上圖層由 `src/configs/playing_card/card_hover_config.gd` 的 `BREATH_*` 控制，手牌 Hover 的上浮距離、左右與上下的傾斜上限、透視鏡頭距離、跟隨速率、進入與歸位時間及圖層由同檔的 `HOVER_*` 控制，牌型標示的線寬與透明度由 `src/configs/playing_card/playing_card_config.gd` 控制。

`tests/board/board_rules_test.gd` 驗證初始位置、四向相鄰、對角線排除、重複落點、中央補洞、孤島、負座標、外圍兩圈的待放範圍與開放的起始格；`tests/board/camera_math_test.gd` 驗證含待放格的安全適配、手勢縮放與觸控辨識。`tests/motion/hover_tilt_test.gd` 驗證手牌與貓牌 Hover 透視傾斜的方向、雙軸上限、牌緣漸增，以及與幀率無關的平滑跟隨；`tests/motion/breath_pulse_test.gd` 驗證呼吸的起點、峰值、先快後慢的放大、縮回原尺寸、途中重新進入的接續，以及以卡牌中心縮放。單次出牌上限與場上容量上限由核心流程測試驗證。
