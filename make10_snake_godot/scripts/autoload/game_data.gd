extends Node

## 全局强类型数据注册中心（12 套小蛇皮肤 + 6 套场景背景 + 9 种水果 + 12 关卡 + 成就）

const TARGET_SUM: int = 10

var fruits: Array[FruitData] = []
var skins: Array[SkinData] = []
var backgrounds: Array[Dictionary] = []
var achievements: Array[AchievementData] = []
var stages: Array[StageData] = []

var _texture_cache: Dictionary[String, Texture2D] = {}


func _ready() -> void:
	_init_fruits()
	_init_skins()
	_init_backgrounds()
	_init_achievements()
	_init_stages()


func _init_fruits() -> void:
	var defs: Array[Array] = [
		[1, "樱桃", "#fb7185"],
		[2, "草莓", "#f43f5e"],
		[3, "柠檬", "#facc15"],
		[4, "青苹果", "#4ade80"],
		[5, "蓝莓", "#38bdf8"],
		[6, "葡萄", "#a78bfa"],
		[7, "水蜜桃", "#f472b6"],
		[8, "西瓜", "#22c55e"],
		[9, "菠萝", "#f59e0b"],
	]
	fruits.clear()
	for d: Array in defs:
		var fd: FruitData = FruitData.new()
		fd.id = int(d[0])
		fd.display_name = String(d[1])
		fd.color = Color(String(d[2]))
		fd.texture_path = "res://assets/fruits/fruit_%d.png" % fd.id
		fd.card_path = "res://assets/fruits/card_fruit_%d.png" % fd.id
		fruits.append(fd)


func _init_skins() -> void:
	# 全部 12 套皮肤均按通用游戏进度/成就解锁（无冒险星数限制，单玩无尽模式也能全部解锁）
	var defs: Array[Array] = [
		["candy_snake", "糖果小绿蛇", "default", 0, "默认解锁", "#34d399", "#059669", ["#6ee7b7", "#34d399", "#2dd4bf"]],
		["strawberry_snake", "草莓甜心蛇", "total_make10", 10, "累计凑成 10 次", "#fb7185", "#be123c", ["#fda4af", "#fb7185", "#f43f5e"]],
		["ocean_whale", "海洋小蓝鲸", "total_make10", 25, "累计凑成 25 次", "#38bdf8", "#0369a1", ["#7dd3fc", "#38bdf8", "#0ea5e9"]],
		["dino_bobo", "恐龙波波", "total_make10", 50, "累计凑成 50 次", "#84cc16", "#3f6212", ["#a3e635", "#84cc16", "#bef264"]],
		["rainbow_gummy", "彩虹软糖蛇", "max_combo", 8, "单局达成 8 连击", "#f472b6", "#be185d", ["#fb7185", "#fb923c", "#facc15", "#4ade80", "#38bdf8", "#a78bfa"]],
		["ice_penguin", "雪糕小企鹅", "max_combo", 15, "单局达成 15 连击", "#60a5fa", "#1d4ed8", ["#bae6fd", "#93c5fd", "#e0f2fe"]],
		["bamboo_panda", "森林小熊猫", "endless_best", 12, "无尽模式达到 12 节", "#64748b", "#0f172a", ["#f8fafc", "#334155", "#4ade80"]],
		["cloud_unicorn", "云朵独角兽", "endless_best", 25, "无尽模式达到 25 节", "#c084fc", "#7e22ce", ["#f5d0fe", "#e9d5ff", "#fbcfe8"]],
		["honey_bee", "小蜜蜂嗡嗡", "fruit_book_all", 9, "点亮全部 9 种水果图鉴", "#facc15", "#a16207", ["#fde047", "#422006", "#facc15"]],
		["sunny_lion", "阳光小狮子", "total_make10", 100, "累计凑成 100 次", "#f59e0b", "#b45309", ["#fde68a", "#fbbf24", "#f97316"]],
		["pumpkin_elf", "南瓜小精灵", "hard_wall_make10", 15, "开启撞墙失败凑成 15 次", "#fb923c", "#c2410c", ["#fdba74", "#fb923c", "#f97316"]],
		["star_dragon", "星际小神龙", "hard_both_make10", 10, "开启撞墙+自撞失败凑成 10 次", "#6366f1", "#312e81", ["#818cf8", "#38bdf8", "#c084fc"]],
	]
	skins.clear()
	for d: Array in defs:
		var sd: SkinData = SkinData.new()
		sd.id = String(d[0])
		sd.display_name = String(d[1])
		sd.unlock_type = String(d[2])
		sd.unlock_target = int(d[3])
		sd.unlock_desc = String(d[4])
		sd.head_color = Color(String(d[5]))
		sd.stroke_color = Color(String(d[6]))
		var cols: PackedColorArray = PackedColorArray()
		for hex: String in d[7]:
			cols.append(Color(hex))
		sd.body_colors = cols
		sd.asset_folder = "res://assets/skins/%s/" % sd.id
		skins.append(sd)


func _init_backgrounds() -> void:
	backgrounds = [
		{
			"id": "orchard",
			"display_name": "阳光果园",
			"texture_path": "res://assets/bg/bg_orchard_tile.png",
			"outer_color": Color("#ecfdf5"),
			"fallback_color": Color("#f7fee7"),
			"card_color": Color("#86efac"),
		},
		{
			"id": "beach",
			"display_name": "海风沙滩",
			"texture_path": "res://assets/bg/bg_beach_tile.png",
			"outer_color": Color("#fffbeb"),
			"fallback_color": Color("#fef3c7"),
			"card_color": Color("#fde68a"),
		},
		{
			"id": "sakura",
			"display_name": "樱花草坪",
			"texture_path": "res://assets/bg/bg_sakura_tile.png",
			"outer_color": Color("#fff1f2"),
			"fallback_color": Color("#ffe4e6"),
			"card_color": Color("#fda4af"),
		},
		{
			"id": "snow",
			"display_name": "冰雪童话",
			"texture_path": "res://assets/bg/bg_snow_tile.png",
			"outer_color": Color("#f0f9ff"),
			"fallback_color": Color("#e0f2fe"),
			"card_color": Color("#7dd3fc"),
		},
	]


func _init_achievements() -> void:
	var defs: Array[Array] = [
		["first_10", "初尝甜头", "累计凑成 10 次", "total_make10", 10],
		["master_50", "凑十小能手", "累计凑成 50 次", "total_make10", 50],
		["master_100", "算术大明星", "累计凑成 100 次", "total_make10", 100],
		["combo_5", "连击火花", "单局达成 5 连击", "max_combo", 5],
		["combo_15", "闪电连击王", "单局达成 15 连击", "max_combo", 15],
		["fruit_collector", "水果收藏家", "点亮全部 9 种水果图鉴", "fruit_book_all", 9],
		["endless_20", "无尽探险家", "无尽模式单局达到 20 节", "endless_best", 20],
		["brave_hard", "勇敢挑战者", "开启撞墙+自撞失败凑成 10 次", "hard_both_make10", 10],
	]
	achievements.clear()
	for d: Array in defs:
		var ad: AchievementData = AchievementData.new()
		ad.id = String(d[0])
		ad.title = String(d[1])
		ad.desc = String(d[2])
		ad.metric_type = String(d[3])
		ad.target = int(d[4])
		achievements.append(ad)


func _init_stages() -> void:
	var defs: Array[Array] = [
		[1, "第1关 · 初遇果园", 6, 155.0, 3, "always", false, 0.0],
		[2, "第2关 · 甜甜草莓", 8, 155.0, 4, "always", false, 0.0],
		[3, "第3关 · 柠檬太阳", 8, 165.0, 4, "always", false, 0.0],
		[4, "第4关 · 阳光午后", 10, 180.0, 4, "auto_5", false, 0.0],
		[5, "第5关 · 蓝莓微风", 10, 185.0, 5, "auto_5", false, 0.0],
		[6, "第6关 · 葡萄派对", 10, 190.0, 5, "auto_5", false, 0.0],
		[7, "第7关 · 魔法果篮", 12, 205.0, 5, "auto_3", true, 0.35],
		[8, "第8关 · 微风追逐", 12, 210.0, 5, "auto_3", true, 0.45],
		[9, "第9关 · 彩虹果园", 12, 215.0, 5, "auto_3", true, 0.55],
		[10, "第10关 · 果园大师", 15, 230.0, 6, "off_recover", true, 0.65],
		[11, "第11关 · 疾风凑十", 15, 235.0, 6, "off_recover", true, 0.75],
		[12, "第12关 · 超级冠军", 15, 240.0, 6, "off_recover", true, 0.85],
	]
	stages.clear()
	for d: Array in defs:
		var st: StageData = StageData.new()
		st.id = int(d[0])
		st.display_name = String(d[1])
		st.goal = int(d[2])
		st.speed = float(d[3])
		st.fruit_count = int(d[4])
		st.hint_rule = String(d[5])
		st.random_label = bool(d[6])
		st.moving_ratio = float(d[7])
		stages.append(st)


func get_fruit(fruit_id: int) -> FruitData:
	return fruits[clampi(fruit_id - 1, 0, fruits.size() - 1)]


func get_skin(skin_id: String) -> SkinData:
	for s: SkinData in skins:
		if s.id == skin_id:
			return s
	return skins[0]


func get_background(bg_id: String) -> Dictionary:
	for b: Dictionary in backgrounds:
		if String(b["id"]) == bg_id:
			return b
	return backgrounds[0]


func get_stage(stage_id: int) -> StageData:
	return stages[clampi(stage_id - 1, 0, stages.size() - 1)]


func load_texture_or_null(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			_texture_cache[path] = res
			return res
	return null


func get_skin_texture(skin_id: String, file_name: String) -> Texture2D:
	var skin: SkinData = get_skin(skin_id)
	return load_texture_or_null(skin.asset_folder + file_name)


func get_number_texture(num_value: int) -> Texture2D:
	return load_texture_or_null("res://assets/numbers/num_%d.png" % num_value)
