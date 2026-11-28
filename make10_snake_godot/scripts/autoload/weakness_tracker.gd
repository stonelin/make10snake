extends Node

## 针对性练弱项追踪器（GDD v1.3：拉普拉斯平滑 + 冷启动保护 + 动态加权抽题）

const COLD_START_TOTAL_THRESHOLD: int = 10
const COLD_START_DEFAULT_FOCUS: Array[int] = [3, 4, 2] # 3+7, 4+6, 2+8


func get_slot(head_num: int) -> Dictionary:
	var slots: Dictionary = SaveManager.data["weakness_slots"]
	return slots[str(clampi(head_num, 1, 9))]


func get_total_attempts() -> int:
	var total: int = 0
	for i: int in range(1, 10):
		total += int(get_slot(i)["attempts"])
	return total


func record_attempt(head_num: int, is_correct: bool, elapsed_ms: float) -> void:
	var slot: Dictionary = get_slot(head_num)
	slot["attempts"] = int(slot["attempts"]) + 1
	if not is_correct:
		slot["wrong_count"] = int(slot["wrong_count"]) + 1
		slot["fast_streak"] = 0
	else:
		# 过滤 >15s 的异常挂机耗时
		if elapsed_ms >= 200.0 and elapsed_ms <= 15000.0:
			var prev_avg: float = float(slot["avg_time_ms"])
			slot["avg_time_ms"] = lerpf(prev_avg, elapsed_ms, 0.28)
		if elapsed_ms < 2500.0:
			slot["fast_streak"] = int(slot["fast_streak"]) + 1
			# 连续 3 次快速答对，迅速衰减历史错题权重
			if int(slot["fast_streak"]) >= 3 and int(slot["wrong_count"]) > 0:
				slot["wrong_count"] = maxi(0, int(slot["wrong_count"]) - 1)
				slot["fast_streak"] = 0
		else:
			slot["fast_streak"] = 0
	SaveManager.save_now()


## 计算薄弱度得分 [0.0, 1.0]
func compute_weakness(head_num: int) -> float:
	var slot: Dictionary = get_slot(head_num)
	var attempts: float = float(slot["attempts"])
	var wrong: float = float(slot["wrong_count"])
	var avg_ms: float = float(slot["avg_time_ms"])

	var smooth_err: float = wrong / (attempts + 3.0)
	var time_score: float = clampf((avg_ms - 2500.0) / 6000.0, 0.0, 1.0)
	return clampf(0.65 * smooth_err + 0.35 * time_score, 0.0, 1.0)


## 返回状态："bud"(冷启动/样本<3) | "green"(熟练) | "yellow"(需多练) | "red"(重点加强)
func get_mastery_status(head_num: int) -> String:
	var slot: Dictionary = get_slot(head_num)
	if int(slot["attempts"]) < 3:
		return "bud"
	var w: float = compute_weakness(head_num)
	if w < 0.18:
		return "green"
	if w < 0.40:
		return "yellow"
	return "red"


## 获取最薄弱的 3 个蛇头数字（用于“弱项特训局”）
func get_top_weak_numbers() -> Array[int]:
	if get_total_attempts() < COLD_START_TOTAL_THRESHOLD:
		return COLD_START_DEFAULT_FOCUS.duplicate()

	var pairs: Array[Dictionary] = []
	for i: int in range(1, 10):
		pairs.append({"num": i, "score": compute_weakness(i)})
	pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))

	var result: Array[int] = []
	for i: int in range(3):
		result.append(int(pairs[i]["num"]))
	return result


## 动态加权抽取下一个蛇头数字（单组概率上限封顶 30%，不与上一题重复）
func pick_next_head_number(prev_num: int, training_pool: Array[int] = []) -> int:
	if not training_pool.is_empty():
		var candidates: Array[int] = []
		for n: int in training_pool:
			if n != prev_num or training_pool.size() == 1:
				candidates.append(n)
		return candidates[randi() % candidates.size()]

	var boost_enabled: bool = bool(SaveManager.get_setting("weakness_boost", true))
	var weights: Array[float] = []
	var total_w: float = 0.0

	for i: int in range(1, 10):
		if i == prev_num:
			weights.append(0.0)
			continue
		var w: float = 1.0
		if boost_enabled:
			w += compute_weakness(i) * 2.5
		weights.append(w)
		total_w += w

	# 单组概率上限 30% 封顶保护
	if total_w > 0.0:
		var cap: float = total_w * 0.30
		total_w = 0.0
		for idx: int in range(weights.size()):
			weights[idx] = minf(weights[idx], cap)
			total_w += weights[idx]

	var roll: float = randf() * total_w
	var acc: float = 0.0
	for idx: int in range(weights.size()):
		acc += weights[idx]
		if roll <= acc:
			return idx + 1
	return (prev_num % 9) + 1
