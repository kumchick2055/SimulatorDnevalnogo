extends Spatial


func set_text(number, title):
	$Number.text = number
	$Title.text = title
	if number.empty():
		$Number.hide()
		$Divider.hide()
		$Title.translation.x = 0.0
	var available = 0.92 if number.empty() else 0.71
	$Title.pixel_size = min(0.0035, available / max(1.0, $Title.font.get_string_size(title).x))
