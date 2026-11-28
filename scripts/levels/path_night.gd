extends Level
## 第六段·去旧图书馆的小路（深夜）。第一次来的时候先出日期卡“11月29日 凌晨”。


func keep_black(_spawn: String) -> bool:
	return Game.flag("card_day3_due")


func enter(_spawn: String) -> void:
	if Game.flag("card_day3_due"):
		Game.set_flag("card_day3_due", false)
		hero.frozen = true
		await Game.main.date_card("card.day3")
		await Game.main.fade_in(1.0)
		hero.frozen = false
