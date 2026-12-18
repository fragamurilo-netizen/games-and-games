class_name PhotoProgress
extends RefCounted
## Janela de carregamento das fotos reais (3.43): abre ao tocar em baixar as fotos e fica na
## tela até a última foto, com a barra, quantas já foram e quantas foram salvas. Dá para
## seguir jogando (a busca continua por trás) ou parar. Tocar de novo em baixar reabre.


static func open(job: RealPhotoFetcher) -> void:
	if job == null or job.total <= 0 or UIManager.main == null:
		return
	var box := UIKit.vbox(16)
	box.custom_minimum_size.x = 460
	var title := UIKit.label(I18n.t("Baixando as fotos"), "Title")
	box.add_child(title)
	var bar := UIKit.bar(job.done, maxi(1, job.total), UIColors.D_ACCENT, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(bar)
	var count := UIKit.label("", "Body")
	box.add_child(count)
	var note := UIKit.label(I18n.t("Pode seguir jogando: a busca continua por trás e a janela volta ao tocar em baixar."), "Small", true)
	box.add_child(note)
	var buttons := UIKit.hbox(12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var stop := UIKit.button(I18n.t("Parar"), "GhostButton", func():
		if RealPhotoFetcher.current == job:
			job.cancel()
		UIManager.close_modal()
		UIManager.toast(I18n.t("Parando depois das fotos que já estão a caminho.")))
	var hide := UIKit.button(I18n.t("Seguir jogando"), "PrimaryButton", UIManager.close_modal)
	buttons.add_child(stop)
	buttons.add_child(hide)
	box.add_child(buttons)
	var paint := func(done: int, total: int, ok: int):
		if not is_instance_valid(bar):
			return
		bar.max_value = maxi(1, total)
		bar.value = done
		count.text = I18n.t("%d de %d · %d salvas") % [done, total, ok]
	paint.call(job.done, job.total, job.ok)
	job.progress.connect(paint)
	job.finished.connect(func(ok: int, total: int, missing: Array):
		if not is_instance_valid(bar):
			UIManager.toast(I18n.t("%d de %d salvas") % [ok, total], UIColors.GREEN if ok > 0 else UIColors.MUTED)
			return
		paint.call(total, total, ok)
		title.text = I18n.t("Fotos baixadas")
		count.text = I18n.t("%d de %d salvas") % [ok, total] + (I18n.t(" · %d sem foto") % missing.size() if not missing.is_empty() else "")
		stop.visible = false
		hide.text = I18n.t("OK"))
	UIManager.show_modal(box, false, false)
