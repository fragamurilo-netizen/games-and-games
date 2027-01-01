extends RefCounted
## A escolha de câmera antes da luta. No celular ela troca entre o desenho 2D e o 3D. No computador a luta é
## sempre em 3D, e o mesmo lugar escolhe o enquadramento de quem joga.


static func segment(view: String, chosen: Callable) -> Control:
	if not AppSettings.only_3d():
		return UIKit.segment([["2d", "2D"], ["octagon3d", "3D"]], view, chosen)
	var cameras: Array = []
	for i in AppSettings.PLAYER_CAMERAS.size():
		cameras.append([str(i), I18n.t(AppSettings.PLAYER_CAMERAS[i])])
	return UIKit.segment(cameras, str(AppSettings.player_camera), func(key: String): AppSettings.set_player_camera(int(key)))
