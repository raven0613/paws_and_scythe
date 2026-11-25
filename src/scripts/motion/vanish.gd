extends RefCounted

# 賣出消失：visual 往上彈起放大，再旋轉縮小到零。
# profile：lift_scale 放大倍率、lift_height 抬起高度、lift_duration 抬起時間、shrink_duration 縮小時間、spin 旋轉角度。
static func play(owner: Node, visual: Control, profile: Dictionary) -> Tween:
	visual.pivot_offset = visual.size / 2
	var tween := owner.create_tween()
	tween.tween_property(visual, "scale", Vector2.ONE * profile.lift_scale, profile.lift_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(visual, "position:y", -profile.lift_height, profile.lift_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual, "scale", Vector2.ZERO, profile.shrink_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(visual, "rotation", profile.spin, profile.shrink_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return tween
