extends TextureRect

# ============================================
# CONFIGURATION FIRESTORE
# ============================================
const FIRESTORE_PROJECT_ID := "mcd-mobile-web-jeu" 
const FIRESTORE_COLLECTION := "Voitures"
const TOKENS_COLLECTION := "SystemTokens"
const TOKEN_DOCUMENT_ID := "godot_device"

# ============================================
# CONFIGURATION NOTIFICATION
# ============================================
const SERVER_URL = "http://localhost:3000/send-notification"
var device_token = ""  # Vide au début, sera récupéré depuis Firestore

# ============================================
# NODES UI
# ============================================
@onready var cout_spinbox: SpinBox = $VBoxContainer/HBoxContainer/CoutSpinBox
@onready var envoyer_button: Button = $VBoxContainer/EnvoyerButton
@onready var info_label: RichTextLabel = $VBoxContainer/InfoLabel

# ============================================
# NODES HTTP
# ============================================
@onready var http_firestore := HTTPRequest.new()
@onready var http_notification := HTTPRequest.new()
@onready var http_update := HTTPRequest.new()
@onready var http_token := HTTPRequest.new()  # NOUVEAU: pour récupérer le token

# ============================================
# VARIABLES
# ============================================
var voitures_data := []
var voiture_selectionnee: Dictionary = {}
var cout_reparation: float = 0.0
var etape_actuelle := "initialisation"  # Pour suivre l'état

func _ready() -> void:
	# Ajouter les HTTPRequest comme enfants
	add_child(http_firestore)
	add_child(http_notification)
	add_child(http_update)
	add_child(http_token)  # AJOUT IMPORTANT
	
	# Connecter les signaux
	http_firestore.request_completed.connect(_on_firestore_request_completed)
	http_notification.request_completed.connect(_on_notification_request_completed)
	http_update.request_completed.connect(_on_update_request_completed)
	http_token.request_completed.connect(_on_token_request_completed)  # NOUVEAU
	
	# Connecter le bouton
	if envoyer_button:
		envoyer_button.pressed.connect(_on_envoyer_button_pressed)
		envoyer_button.disabled = true
		envoyer_button.text = "⏳ Chargement..."
	
	# Configuration du SpinBox
	if cout_spinbox:
		cout_spinbox.min_value = 0
		cout_spinbox.max_value = 999999999
		cout_spinbox.allow_greater = true
		cout_spinbox.allow_lesser = false
		cout_spinbox.step = 100
		cout_spinbox.value = 500
		cout_spinbox.suffix = " Ar"
		cout_spinbox.editable = true
		cout_spinbox.rounded = true
	
	print("🚗 SYSTÈME DE NOTIFICATION DE VOITURES")
	
	if info_label:
		update_info_label("🔧 Initialisation en cours...")
	
	# ÉTAPE 1 : Récupérer le token depuis Firestore
	etape_actuelle = "token"
	fetch_godot_token()

# ============================================
# RÉCUPÉRATION DU TOKEN DEPUIS FIRESTORE
# ============================================
func fetch_godot_token() -> void:
	var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/%s/%s" % [
		FIRESTORE_PROJECT_ID,
		TOKENS_COLLECTION,
		TOKEN_DOCUMENT_ID
	]
	
	print("\n🔑 Récupération du token depuis Firestore...")
	print("URL:", url)
	
	if info_label:
		update_info_label("🔑 Connexion à Firebase...")
	
	var headers = ["Content-Type: application/json"]
	var err = http_token.request(url, headers, HTTPClient.METHOD_GET)
	
	if err != OK:
		print("❌ Erreur requête token:", err)
		if info_label:
			update_info_label("❌ Erreur connexion Firebase")

func _on_token_request_completed(result, response_code, headers, body):
	print("📥 Réponse Token - Code:", response_code)
	
	if response_code == 200:
		var body_text = body.get_string_from_utf8()
		var json = JSON.parse_string(body_text)
		
		if json and json.has("fields"):
			var fields = json["fields"]
			if fields.has("fcmToken"):
				var token_data = fields["fcmToken"]
				device_token = token_data.get("stringValue", "")
				
				if device_token != "":
					print("✅ Token récupéré:", device_token)
					
					if info_label:
						update_info_label("✅ Token chargé!\n📡 Chargement des voitures...")
					
					# ÉTAPE 2 : Récupérer les voitures
					etape_actuelle = "voitures"
					fetch_voitures()
				else:
					print("❌ Token vide dans Firestore")
					if info_label:
						update_info_label("❌ Token non trouvé\n👉 Active les notifications dans Ionic")
			else:
				print("❌ Pas de champ 'fcmToken' dans Firestore")
				if info_label:
					update_info_label("❌ Pas de token sauvegardé\n👉 Active les notifications dans Ionic")
		else:
			print("❌ Erreur parsing token")
			if info_label:
				update_info_label("❌ Erreur de données")
	
	elif response_code == 404:
		print("⚠️ Document token non trouvé")
		if info_label:
			update_info_label("⚠️ Token non configuré\n👉 1. Ouvre Ionic\n👉 2. Active notifications\n👉 3. Relance Godot")
	
	else:
		print("❌ Erreur récupération token:", response_code)
		if info_label:
			update_info_label("❌ Erreur serveur Firebase")

# ============================================
# MISE À JOUR DE L'AFFICHAGE
# ============================================
func update_info_label(message: String) -> void:
	if info_label:
		info_label.text = "[color=cyan]" + message + "[/color]"

# ============================================
# RÉCUPÉRATION DES VOITURES DEPUIS FIRESTORE
# ============================================
func fetch_voitures() -> void:
	print("\n📡 Récupération des voitures depuis Firestore...")
	
	# Construire l'URL pour récupérer toutes les voitures
	var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/Voitures" % [FIRESTORE_PROJECT_ID]
	
	var headers = ["Content-Type: application/json"]
	var err = http_firestore.request(url, headers, HTTPClient.METHOD_GET)
	
	if err != OK:
		print("❌ Erreur requête Firestore:", err)
		if info_label:
			update_info_label("❌ Erreur chargement voitures")
	else:
		print("✅ Requête envoyée pour récupérer les voitures")

func _on_firestore_request_completed(result, response_code, headers, body):
	if response_code != 200:
		print("❌ Erreur Firestore:", response_code)
		print("Body:", body.get_string_from_utf8())
		if info_label:
			update_info_label("❌ Erreur Firestore (code: %d)" % response_code)
		return
	
	var body_text = body.get_string_from_utf8()
	var json = JSON.parse_string(body_text)
	
	if json == null:
		print("❌ Erreur parsing JSON")
		if info_label:
			update_info_label("❌ Erreur données")
		return
	
	if not json.has("documents"):
		print("ℹ️ Aucune voiture trouvée dans Firestore")
		if info_label:
			update_info_label("ℹ️ Aucune voiture enregistrée")
		return
	
	print("✅ %d voiture(s) trouvée(s)" % len(json["documents"]))
	
	# Stocker les données des voitures
	voitures_data.clear()
	
	for doc in json["documents"]:
		var fields = doc["fields"]
		
		var doc_name = doc.get("name", "")
		var doc_id = doc_name.split("/")[-1] if doc_name else "Inconnu"
		
		# Récupérer les champs principaux
		var modele = fields.get("modele", {}).get("stringValue", "Inconnu")
		var type_vehicule = fields.get("typeVehicule", {}).get("stringValue", "particulier")
		var etat = fields.get("etat", {}).get("stringValue", "en attente")
		var created_at = fields.get("createdAt", {}).get("stringValue", 
						  fields.get("createdAt", {}).get("timestampValue", "Inconnu"))
		var updated_at = fields.get("updatedAt", {}).get("stringValue",
						  fields.get("updatedAt", {}).get("timestampValue", ""))
		
		# Récupérer le coût
		var cout_existant = 0
		if fields.has("cout"):
			var cout_field = fields["cout"]
			if cout_field.has("integerValue"):
				cout_existant = int(cout_field["integerValue"])
			elif cout_field.has("doubleValue"):
				cout_existant = int(cout_field["doubleValue"])
		
		# Créer l'objet voiture de base
		var voiture = {
			"id": doc_id,
			"modele": modele,
			"typeVehicule": type_vehicule,
			"etat": etat,
			"createdAt": created_at,
			"updatedAt": updated_at,
			"cout": cout_existant,
			"pannes": []  # Liste des pannes (vide pour l'instant)
		}
		
		# Ajouter d'abord la voiture
		voitures_data.append(voiture)
		
		# Puis récupérer les pannes de la sous-collection (en parallèle)
		fetch_pannes_pour_voiture(doc_id)
	
	# Afficher le résultat
	print("📊 Voitures chargées (en attente des détails des pannes):", len(voitures_data))
	
	# Sélectionner la première voiture si disponible
	if voitures_data.size() > 0:
		voiture_selectionnee = voitures_data[2]
		update_interface_voiture_selectionnee()
	else:
		if info_label:
			update_info_label("ℹ️ Aucune voiture disponible")

# ============================================
# RÉCUPÉRATION DES PANNES POUR UNE VOITURE
# ============================================
func fetch_pannes_pour_voiture(voiture_id: String) -> void:
	var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/Voitures/%s/pannes" % [FIRESTORE_PROJECT_ID, voiture_id]
	
	print("📡 Récupération des pannes pour voiture:", voiture_id)
	
	var headers = ["Content-Type: application/json"]
	var http_request = HTTPRequest.new()
	add_child(http_request)
	
	http_request.connect("request_completed", Callable(self, "_on_pannes_request_completed").bind(voiture_id))
	var err = http_request.request(url, headers, HTTPClient.METHOD_GET)
	
	if err != OK:
		print("❌ Erreur requête pannes:", err)

func _on_pannes_request_completed(result, response_code, headers, body, voiture_id: String):
	if is_instance_of(result, HTTPRequest):
		var sender = result
		sender.queue_free()
		
	if response_code != 200:
		print("❌ Erreur récupération pannes pour", voiture_id, ":", response_code)
		return
	
	var body_text = body.get_string_from_utf8()
	var json = JSON.parse_string(body_text)
	
	if json == null or not json.has("documents"):
		print("ℹ️ Aucune panne trouvée pour voiture:", voiture_id)
		return
	
	var pannes = []
	for doc in json["documents"]:
		var fields = doc["fields"]
		var nom_panne = fields.get("nom", {}).get("stringValue", "Panne inconnue")
		pannes.append(nom_panne)
		print("Panne: "+nom_panne)
	
	print("✅ %d panne(s) trouvée(s) pour voiture %s" % [len(pannes), voiture_id])
	
	# Mettre à jour la voiture avec ses pannes
	for i in range(voitures_data.size()):
		if voitures_data[i]["id"] == voiture_id:
			voitures_data[i]["pannes"] = pannes
			
			# Si c'est la voiture sélectionnée, mettre à jour l'interface
			if voiture_selectionnee and voiture_selectionnee["id"] == voiture_id:
				voiture_selectionnee["pannes"] = pannes
				update_interface_voiture_selectionnee()
			break
			
# ============================================
# MISE À JOUR DE L'INTERFACE
# ============================================
func update_interface_voiture_selectionnee() -> void:
	if not voiture_selectionnee:
		return
	
	if envoyer_button:
		envoyer_button.disabled = false
		envoyer_button.text = "🔧 Terminer réparation"
	
	if info_label:
		var info_text = "[b]✅ Système prêt![/b]\n\n"
		info_text += "[color=yellow]🚗 Voiture sélectionnée:[/color]\n"
		info_text += "• Modèle: [b]%s[/b]\n" % voiture_selectionnee["modele"]
		info_text += "• Type: %s\n" % voiture_selectionnee["typeVehicule"]
		info_text += "• État: %s\n" % voiture_selectionnee["etat"]
		info_text += "• ID: %s\n" % voiture_selectionnee["id"]
		
		# Afficher les pannes
		var pannes_liste = voiture_selectionnee.get("pannes", [])
		if pannes_liste.size() > 0:
			info_text += "• Pannes: "
			for i in range(pannes_liste.size()):
				info_text += pannes_liste[i]
				if i < pannes_liste.size() - 1:
					info_text += ", "
			info_text += "\n"
		else:
			info_text += "• Pannes: Chargement...\n"
		
		info_text += "• Coût actuel: %d Ar\n\n" % voiture_selectionnee["cout"]
		info_text += "[color=lightblue]💰 Définir le coût final:[/color]"
		
		update_info_label(info_text)
	
	print("🚗 Voiture mise à jour:", voiture_selectionnee["modele"], "| État:", voiture_selectionnee["etat"])

# ============================================
# GESTION DU BOUTON
# ============================================
func _on_envoyer_button_pressed() -> void:
	if voiture_selectionnee.is_empty():
		print("❌ Aucune voiture sélectionnée")
		return
	
	if device_token == "":
		print("❌ Aucun token disponible")
		if info_label:
			update_info_label("❌ Token manquant!\n👉 Active les notifications dans Ionic")
		return
	
	# Récupérer le coût
	cout_reparation = cout_spinbox.value
	print("💰 Coût saisi: %d Ar" % cout_reparation)
	
	# Désactiver le bouton
	if envoyer_button:
		envoyer_button.disabled = true
		envoyer_button.text = "⏳ Traitement..."
	
	if info_label:
		update_info_label("⏳ Mise à jour du coût...")
	
	# Insérer le coût
	insert_cout(voiture_selectionnee["id"], cout_reparation)

# ============================================
# INSERTION DU COÛT DANS FIRESTORE
# ============================================
func insert_cout(voiture_id: String, cout: float) -> void:
	print("\n📝 Insertion du coût dans Firestore...")
	print("   Voiture ID: %s" % voiture_id)
	print("   Coût: %.2f Ar" % cout)
	
	var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/%s/%s?updateMask.fieldPaths=cout" % [
		FIRESTORE_PROJECT_ID,
		FIRESTORE_COLLECTION,
		voiture_id
	]
	
	var headers = ["Content-Type: application/json"]
	
	var payload = {
		"fields": {
			"cout": {
				"doubleValue": cout
			}
		}
	}
	
	var json_string = JSON.stringify(payload)
	var error = http_update.request(url, headers, HTTPClient.METHOD_PATCH, json_string)
	
	if error != OK:
		print("❌ Erreur requête update: %d" % error)
		if info_label:
			update_info_label("❌ Erreur mise à jour")

func _on_update_request_completed(
	result: int,
	response_code: int,
	headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	
	var response_text = body.get_string_from_utf8()
	
	print("\n📡 RÉPONSE UPDATE FIRESTORE")
	print("   Code HTTP: %d" % response_code)
	
	if response_code == 200:
		print("✅ Coût mis à jour avec succès dans Firestore!")
		
		# Mettre à jour localement
		voiture_selectionnee["cout"] = cout_reparation
		
		if info_label:
			update_info_label("✅ Coût mis à jour!\n⏳ Envoi notification...")
		
		# Envoyer la notification après 1 seconde
		await get_tree().create_timer(1.0).timeout
		envoyer_notification_voiture()
	else:
		print("❌ ERREUR %d" % response_code)
		print("   Réponse:", response_text)
		
		if envoyer_button:
			envoyer_button.disabled = false
			envoyer_button.text = "🔧 Terminer réparation"
		
		if info_label:
			update_info_label("❌ Erreur mise à jour")

# ============================================
# ENVOYER UNE NOTIFICATION AVEC LES DONNÉES
# ============================================
func envoyer_notification_voiture() -> void:
	if voiture_selectionnee.is_empty():
		print("❌ Aucune voiture disponible")
		return
	
	if device_token == "":
		print("❌ Token manquant pour notification")
		return
	
	var voiture = voiture_selectionnee
	
	var title = "✅ Réparation terminée : %s" % voiture["modele"]
	var body = "Coût: %d Ar | Type: %s" % [voiture["cout"], voiture["typeVehicule"]]
	
	var custom_data = {
		"title": "✅ Réparation terminée : %s" % voiture["modele"],
		"body": "Coût: %d Ar | Type: %s" % [voiture["cout"], voiture["typeVehicule"]],
		"voiture_id": voiture["id"],
		"modele": voiture["modele"],
		"typeVoiture": voiture["typeVehicule"],
		"cout": str(voiture["cout"])
	}
	
	send_notification(title, body, custom_data)

# ============================================
# ENVOYER UNE NOTIFICATION (GÉNÉRIQUE)
# ============================================
func send_notification(title: String, body: String, custom_data: Dictionary = {}) -> void:
	print("📤 Envoi notification...")
	print("   Titre: %s" % title)
	print("   Corps: %s" % body)
	print("   Token: %s..." % device_token)
	
	var headers = ["Content-Type: application/json"]
	
	# Données par défaut
	var default_data = {
		"type": "godot_game",
		"timestamp": str(Time.get_unix_time_from_system()),
		"source": "Godot Engine"
	}
	
	# Fusionner avec custom_data
	for key in custom_data:
		default_data[key] = custom_data[key]
	
	var payload = {
		"token": device_token,
		"title": title,
		"body": body,
		"data": default_data
	}
	
	var json_string = JSON.stringify(payload)
	var error = http_notification.request(SERVER_URL, headers, HTTPClient.METHOD_POST, json_string)
	
	if error != OK:
		print("❌ Erreur requête notification: %d" % error)

func _on_notification_request_completed(
	result: int,
	response_code: int,
	headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	
	var response_text = body.get_string_from_utf8()
	
	print("\n📡 RÉPONSE SERVEUR NOTIFICATION")
	print("   Code HTTP: %d" % response_code)
	
	if response_code == 200:
		print("🎉 NOTIFICATION ENVOYÉE AVEC SUCCÈS!")
		print("✅ Les données de la voiture ont été transmises")
		print("\n👀 VÉRIFIE TON APP IONIC !\n")
		
		if info_label:
			var info_text = "[b][color=green]🎉 SUCCÈS COMPLET![/color][/b]\n\n"
			info_text += "✅ Coût enregistré: [b]%d Ar[/b]\n" % cout_reparation
			info_text += "✅ Notification envoyée\n"
			info_text += "✅ Voiture: %s\n\n" % voiture_selectionnee["modele"]
			info_text += "[color=yellow]👀 Vérifie l'app Ionic![/color]"
			update_info_label(info_text)
		
		if envoyer_button:
			envoyer_button.disabled = false
			envoyer_button.text = "✅ Terminé!"
		
		var json = JSON.new()
		if json.parse(response_text) == OK:
			var data = json.get_data()
			if data.has("messageId"):
				print("📋 Message ID: %s" % data["messageId"])
	else:
		print("❌ ERREUR %d" % response_code)
		print("   Réponse: %s" % response_text)
		
		if envoyer_button:
			envoyer_button.disabled = false
			envoyer_button.text = "🔧 Réessayer"
		
		if info_label:
			update_info_label("❌ Erreur envoi notification")

# ============================================
# TESTS MANUELS (RACCOURCIS CLAVIER)
# ============================================
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		# R - Rafraîchir les voitures
		if event.keycode == KEY_R:
			print("\n🔄 Rafraîchissement...")
			if info_label:
				update_info_label("🔄 Rafraîchissement en cours...")
			fetch_voitures()
		
		# T - Recharger le token
		elif event.keycode == KEY_T:
			print("\n🔑 Rechargement du token...")
			if info_label:
				update_info_label("🔑 Rechargement token...")
			fetch_godot_token()
		
		# L - Lister les voitures
		elif event.keycode == KEY_L:
			print("\n📋 Liste des voitures:")
			for i in range(voitures_data.size()):
				var v = voitures_data[i]
				print("  %d. %s (ID: %s)" % [i + 1, v["modele"], v["id"]])
