extends PanelContainer

func afficher_replique(nom: String, replique: String, portrait: Texture2D) -> void:
	%Nom.text = nom
	%Replique.text = replique
	%Portrait.visible = portrait != null
	%Portrait.texture = portrait
