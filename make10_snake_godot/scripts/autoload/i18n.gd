extends Node

## Bilingual Localization Manager (Simplified Chinese / English)

signal language_changed(new_lang: String)

var lang: String = "zh"

const STRINGS: Dictionary = {
	# App & Menu
	"app_title": ["凑十小蛇", "Make-10 Snake"],
	"btn_stage": ["▶ 闯关冒险", "▶ Adventure"],
	"btn_endless": ["无尽模式", "Endless"],
	"btn_advanced": ["进阶挑战", "Challenge"],
	"btn_book": ["水果图鉴", "Fruit Book"],
	"btn_wardrobe": ["装扮成就", "Skins & BGs"],
	"btn_rank": ["排行榜", "Leaderboard"],
	"btn_weakness": ["弱项特训", "Practice"],
	"btn_settings": ["游戏设置", "Settings"],
	"btn_fullscreen": ["全屏 (F11)", "Fullscreen (F11)"],
	"btn_exit_fullscreen": ["退出全屏", "Windowed"],
	"btn_lang_switch": ["EN", "中文"],
	"stats_stars": ["★ %d 颗星", "★ %d Stars"],
	"stats_book": ["水果图鉴 %d/9", "Fruits %d/9"],
	"tip_mobile": ["拖曳左下角摇杆移动   |   按住右下角冲刺", "Drag left joystick to move   |   Hold right button to dash"],
	"tip_pc": ["鼠标指哪游哪 / 方向键移动   |   空格或左键冲刺   |   F11 全屏", "Mouse / WASD / Arrows to move   |   Space or Click to dash   |   F11 Fullscreen"],

	# Modes
	"mode_stage": ["闯关冒险", "Adventure"],
	"mode_endless_classic": ["经典无尽", "Classic Endless"],
	"mode_weakness": ["弱项特训", "Weakness Practice"],
	"mode_adv_target20": ["20目标·闯关", "Target 7-20"],
	"mode_endless_target20": ["20目标·无尽", "Target 7-20 Endless"],
	"mode_adv_subtract": ["加减混合·闯关", "Add & Sub"],
	"mode_endless_subtract": ["加减混合·无尽", "Add & Sub Endless"],
	"adv_title": ["进阶挑战", "Challenge Modes"],
	"adv_target20_title": ["20以内动态目标", "Dynamic Target (7-20)"],
	"adv_target20_desc": ["目标数字在 7～20 之间随机变化，看准顶部目标，吃果子凑齐它！", "Target changes randomly between 7 and 20. Watch the top banner and sum up to it!"],
	"adv_subtract_title": ["加减混合", "Add & Subtract Mix"],
	"adv_subtract_desc": ["目标数字在 0～20 之间随机变化，灵活吃加法果或紫色减法果凑齐目标！", "Target changes between 0 and 20. Eat normal fruits to add or purple fruits to subtract!"],
	"btn_adv_stage": ["▶ 闯关挑战", "▶ Stage Mode"],
	"btn_adv_endless": ["∞ 无尽模式", "∞ Endless Mode"],

	# Endless resume
	"resume_title": ["%s · 继续上次进度", "%s · Resume Run"],
	"resume_info": ["上次小蛇已经长到 %d 节啦，要继续接着玩吗？", "Your snake reached %d segments last time. Continue?"],
	"btn_resume_run": ["▶ 继续上次（%d 节）", "▶ Continue (%d segs)"],
	"btn_restart": ["重新开始", "New Run"],

	# Stage Select
	"stage_select_title": ["选择关卡", "Select Stage"],
	"stage_locked": ["第 %d 关\n通关上一关解锁", "Stage %d\nClear previous to unlock"],

	# Fruit Book
	"book_title": ["水果图鉴", "Fruit Collection"],
	"book_prompt": ["点一点亮起来的水果宝宝，看看它的凑十好朋友！", "Tap an unlocked fruit to see its Make-10 partner!"],
	"book_locked": ["未点亮 (%d/5)", "Locked (%d/5)"],
	"book_unlocked": ["已点亮 (%d/20)", "Unlocked (%d/20)"],
	"book_gold": ["★ 鎏金卡 (%d次)", "★ Gold Card (%d)"],
	"book_card_title": ["数字 %d · %s\n%s", "#%d · %s\n%s"],
	"book_partner_msg": ["%d(%s) + %d(%s) = 10！它们是凑十好朋友！", "%d (%s) + %d (%s) = 10! Best Make-10 friends!"],
	"book_locked_msg": ["用 %s(%d) 凑够 5 次 10 就能点亮它哦！", "Make 10 with %s (%d) 5 times to unlock!"],

	# Wardrobe & Achievements
	"wardrobe_title": ["装扮与成就", "Skins, Backgrounds & Achievements"],
	"tab_skins": ["小蛇皮肤 (%d)", "Skins (%d)"],
	"tab_bgs": ["场景背景 (%d)", "Backgrounds (%d)"],
	"tab_achs": ["成就徽章", "Achievements"],
	"state_equipped": ["★ 当前使用中 ★", "★ Equipped ★"],
	"state_tap_equip": ["点击换上", "Tap to Equip"],
	"state_tap_bg": ["点击切换背景", "Tap to Use"],
	"ach_header": ["成就徽章（%d / %d）", "Achievements (%d / %d)"],
	"ach_done": ["[已达成]", "[Unlocked]"],
	"ach_todo": ["[未完成]", "[Locked]"],

	# Leaderboard
	"lb_title": ["排行榜", "Leaderboard"],
	"lb_empty": ["还没有上榜记录，快去玩一局抢占第 1 名吧！", "No records yet. Play a round to claim #1!"],
	"lb_rank": ["第 %d 名", "#%d"],
	"lb_score": ["%d 分", "%d pts"],
	"lb_detail": ["凑成 %d 次  |  最高 %d 连击  |  失误 %d", "%d Hits  |  Max %d Combo  |  %d Miss"],

	# Weakness Board
	"weak_title": ["弱项特训（攻克勋章：%d 枚）", "Weakness Practice (Medals: %d)"],
	"weak_start_btn": ["▶ 开始弱项特训（重点：%s）", "▶ Start Practice (Focus: %s)"],
	"weak_reset": ["重置记录", "Reset Stats"],
	"weak_reset_confirm": ["再次点击确认", "Click Again to Confirm"],
	"weak_bud": ["○ 待探索", "○ New"],
	"weak_green": ["● 已熟练", "● Mastered"],
	"weak_yellow": ["● 需多练", "● Practice"],
	"weak_red": ["● 重点练", "● Focus"],
	"weak_card": ["%d + %d = 10   %s\n作答 %d 次 · 错 %d 次", "%d + %d = 10   %s\nTries: %d · Miss: %d"],

	# Settings
	"settings_title": ["游戏设置", "Settings"],
	"set_wall": ["撞墙失败", "Deadly Walls"],
	"set_self": ["撞自己身体失败", "Deadly Self-Collision"],
	"set_zero": ["0 节吃错失败", "Fail at 0 Segments"],
	"set_hunger": ["无尽饥饿机制", "Endless Hunger Timer"],
	"set_weak_boost": ["薄弱数字多练习", "Adaptive Weakness Focus"],
	"set_bgm": ["背景音乐", "Background Music"],
	"set_sfx": ["趣味音效", "Sound Effects"],
	"set_joystick": ["虚拟摇杆", "Touch Joystick"],
	"set_lang": ["界面语言 / Language", "Language / 界面语言"],
	"joy_floating": ["动态浮现", "Floating"],
	"joy_left": ["固定左下", "Fixed Left"],
	"joy_right": ["固定右下", "Fixed Right"],
	"sw_on": ["● 已开启", "● ON"],
	"sw_off": ["○ 已关闭", "○ OFF"],
	"btn_reset_all": ["重置全部进度", "Reset All Save Data"],

	# HUD & Gameplay
	"hud_make": ["凑%d", "Make %d"],
	"hud_target_big": ["目标凑 %d", "Target: %d"],
	"hud_segs": ["%d 节", "%d segs"],
	"hud_combo": ["%d 连击!", "%d Combo!"],
	"hud_fullness": ["饱食", "Food"],
	"hud_timer": ["限时 %02d:%02d", "Time %02d:%02d"],
	"hud_dash": ["冲刺", "DASH"],
	"hud_music_icon": ["乐", "M"],
	"hud_sound_on": ["音", "S"],
	"hud_sound_off": ["静", "X"],
	"hud_fs_on": ["全", "FS"],
	"hud_fs_off": ["窗", "W"],
	"intro_first": ["准备开始 · 本轮目标", "Get Ready · Target"],
	"intro_switch": ["目标切换！", "New Target!"],
	"intro_num": ["凑 %d", "Make %d"],
	"toast_hungry": ["肚子饿啦，快吃一颗果子吧！", "Getting hungry! Grab a fruit!"],
	"toast_skin": ["解锁新皮肤：%s！", "Skin Unlocked: %s!"],
	"toast_ach": ["达成成就：%s！", "Achievement: %s!"],

	# Pause & Result
	"pause_title": ["游戏暂停", "Paused"],
	"btn_resume": ["▶ 继续游戏", "▶ Resume"],
	"btn_settle": ["结束本局并上榜", "Finish & Save Score"],
	"btn_save_home": ["保存进度返回主页", "Save & Main Menu"],
	"btn_home": ["返回主页", "Main Menu"],
	"res_endless_done": ["★ 本局无尽已结算！", "★ Endless Run Saved!"],
	"res_weak_done": ["★ 弱项特训攻克成功！", "★ Practice Cleared!"],
	"res_win": ["过关啦！ %s", "Stage Clear! %s"],
	"res_fail_wall": ["哎呀，撞到墙啦！", "Oops! Hit the wall!"],
	"res_fail_self": ["哎呀，咬到自己尾巴啦！", "Oops! Bumped your tail!"],
	"res_fail_hunger": ["小蛇饿扁啦，再来一次！", "Snake got too hungry!"],
	"res_fail_zero": ["小蛇没力气啦，再来一次！", "Out of energy! Try again!"],
	"res_detail": ["成功凑成：%d 次   |   失误：%d 次   |   最高连击：%d", "Hits: %d   |   Misses: %d   |   Best Combo: %d"],
	"res_new_best": ["★ 新纪录！[%s] 得分 %d 分 · 荣登第 1 名！", "★ NEW RECORD! [%s] %d pts · Rank #1!"],
	"res_ranked": ["[%s] 本局得分 %d 分 · 榜单第 %d 名", "[%s] Score: %d pts · Rank #%d"],
	"res_unranked": ["[%s] 本局得分 %d 分", "[%s] Score: %d pts"],
	"btn_next_stage": ["▶ 下一关", "▶ Next Stage"],
	"btn_play_again": ["再玩一局", "Play Again"],
	"btn_retry_3star": ["重玩本关冲 3 星", "Retry for 3 Stars"],

	# Rest Guard & Parent Unlock
	"rest_title": ["护眼休息时间到！", "Eye Rest Break!"],
	"rest_desc": ["小蛇已经陪伴你玩满 10 分钟啦！\n请先休息 5 分钟，看看窗外远处的风景，进度已自动保存哦。", "You've played Endless mode for 10 minutes!\nPlease rest your eyes for 5 minutes. Your progress is saved."],
	"rest_cd": ["剩余休息时间：%02d:%02d", "Rest Remaining: %02d:%02d"],
	"rest_ready": ["休息时间已到，可以继续游玩啦！", "Break complete! Ready to play!"],
	"btn_rest_continue": ["休息好了，继续游玩", "Continue Playing"],
	"btn_parent_unlock": ["家长解锁", "Parent Unlock"],
	"btn_got_it": ["知道了", "Got It"],
	"parent_title": ["家长解锁验证（两位数乘法）", "Parent Verification (2-Digit Multiply)"],
	"parent_placeholder": ["请输入答案", "Enter Answer"],
	"parent_empty": ["请先输入计算结果", "Please enter an answer"],
	"parent_wrong": ["答案不对哦，已换一题，请家长再算一次", "Incorrect. New question generated."],
	"btn_del": ["退格", "Del"],
	"btn_confirm_unlock": ["确认解锁", "Unlock"],
	"btn_new_q": ["换一题", "New"],
	"btn_back": ["返回", "Back"],

	# Fruits
	"fruit_1": ["樱桃", "Cherry"],
	"fruit_2": ["草莓", "Strawberry"],
	"fruit_3": ["柠檬", "Lemon"],
	"fruit_4": ["青苹果", "Apple"],
	"fruit_5": ["蓝莓", "Blueberry"],
	"fruit_6": ["葡萄", "Grape"],
	"fruit_7": ["水蜜桃", "Peach"],
	"fruit_8": ["西瓜", "Watermelon"],
	"fruit_9": ["菠萝", "Pineapple"],

	# Skins & Unlock Descriptions
	"skin_candy_snake": ["糖果小绿蛇", "Mint Candy Snake"],
	"skin_strawberry_snake": ["草莓甜心蛇", "Strawberry Snake"],
	"skin_ocean_whale": ["海洋小蓝鲸", "Ocean Whale"],
	"skin_dino_bobo": ["恐龙波波", "Dino Bobo"],
	"skin_rainbow_gummy": ["彩虹软糖蛇", "Rainbow Gummy"],
	"skin_ice_penguin": ["雪糕小企鹅", "Ice Penguin"],
	"skin_bamboo_panda": ["森林小熊猫", "Bamboo Panda"],
	"skin_cloud_unicorn": ["云朵独角兽", "Cloud Unicorn"],
	"skin_honey_bee": ["小蜜蜂嗡嗡", "Honey Bee"],
	"skin_sunny_lion": ["阳光小狮子", "Sunny Lion"],
	"skin_pumpkin_elf": ["南瓜小精灵", "Pumpkin Elf"],
	"skin_star_dragon": ["星际小神龙", "Star Dragon"],

	"unlock_candy_snake": ["默认解锁", "Unlocked by default"],
	"unlock_strawberry_snake": ["累计凑成 10 次", "Make target 10 times"],
	"unlock_ocean_whale": ["累计凑成 25 次", "Make target 25 times"],
	"unlock_dino_bobo": ["累计凑成 50 次", "Make target 50 times"],
	"unlock_rainbow_gummy": ["单局达成 8 连击", "Reach 8 combo"],
	"unlock_ice_penguin": ["单局达成 15 连击", "Reach 15 combo"],
	"unlock_bamboo_panda": ["无尽模式达到 12 节", "Reach 12 segs in Endless"],
	"unlock_cloud_unicorn": ["无尽模式达到 25 节", "Reach 25 segs in Endless"],
	"unlock_honey_bee": ["点亮全部 9 种水果图鉴", "Unlock all 9 fruits"],
	"unlock_sunny_lion": ["累计凑成 100 次", "Make target 100 times"],
	"unlock_pumpkin_elf": ["开启撞墙失败凑成 15 次", "15 hits with Deadly Walls"],
	"unlock_star_dragon": ["开启撞墙+自撞失败凑成 10 次", "10 hits with Both Hard Rules"],

	# Backgrounds
	"bg_orchard": ["阳光果园", "Sunny Orchard"],
	"bg_beach": ["海风沙滩", "Sunny Beach"],
	"bg_sakura": ["樱花草坪", "Sakura Meadow"],
	"bg_snow": ["冰雪童话", "Snow Wonderland"],

	# Achievements
	"ach_first_10_t": ["初尝甜头", "First Ten"],
	"ach_first_10_d": ["累计凑成 10 次", "Make target 10 times"],
	"ach_master_50_t": ["凑十小能手", "Math Helper"],
	"ach_master_50_d": ["累计凑成 50 次", "Make target 50 times"],
	"ach_master_100_t": ["算术大明星", "Number Star"],
	"ach_master_100_d": ["累计凑成 100 次", "Make target 100 times"],
	"ach_combo_5_t": ["连击火花", "Combo Spark"],
	"ach_combo_5_d": ["单局达成 5 连击", "Reach 5 combo in one run"],
	"ach_combo_15_t": ["闪电连击王", "Combo Master"],
	"ach_combo_15_d": ["单局达成 15 连击", "Reach 15 combo in one run"],
	"ach_fruit_collector_t": ["水果收藏家", "Fruit Collector"],
	"ach_fruit_collector_d": ["点亮全部 9 种水果图鉴", "Unlock all 9 fruits"],
	"ach_endless_20_t": ["无尽探险家", "Endless Explorer"],
	"ach_endless_20_d": ["无尽模式单局达到 20 节", "Reach 20 segs in Endless"],
	"ach_brave_hard_t": ["勇敢挑战者", "Brave Challenger"],
	"ach_brave_hard_d": ["开启撞墙+自撞失败凑成 10 次", "10 hits with Both Hard Rules"],
}


func _ready() -> void:
	var saved: String = String(SaveManager.get_setting("language", "zh"))
	lang = "en" if saved == "en" else "zh"


func set_language(new_lang: String) -> void:
	var norm: String = "en" if new_lang == "en" else "zh"
	if norm == lang:
		return
	lang = norm
	SaveManager.set_setting("language", lang)
	language_changed.emit(lang)


func toggle_language() -> void:
	set_language("en" if lang == "zh" else "zh")


func t(key: String, args: Array = []) -> String:
	var pair: Variant = STRINGS.get(key, null)
	if pair == null or not (pair is Array) or pair.size() < 2:
		return key
	var raw: String = String(pair[1] if lang == "en" else pair[0])
	if args.is_empty():
		return raw
	return raw % args


func stage_name(stage_id: int) -> String:
	if lang == "en":
		return "Stage %d" % stage_id
	return GameData.get_stage(stage_id).display_name
