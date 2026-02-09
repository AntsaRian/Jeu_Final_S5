extends TextureRect

@onready var http := $HTTPRequest

# REMPLACEZ CE PROJECT_ID PAR LE VOTRE
const PROJECT_ID := "mcd-mobile-web-jeu"
const COLLECTION := "Voitures"

func _ready() -> void:
	http.request_completed.connect(_on_request_completed)
	fetch_voitures()

func fetch_voitures() -> void:
	# URL corrigée pour l'API Firestore REST
	var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/%s" % [PROJECT_ID, COLLECTION]
	
	print("📡 URL:", url)
	
	var headers = [
		"Content-Type: application/json"
	]
	
	var err = http.request(url, headers, HTTPClient.METHOD_GET)
	
	if err != OK:
		print("❌ Erreur requête HTTP :", err)

func _on_request_completed(result, response_code, headers, body):
	print("📥 Réponse reçue - Code:", response_code)
	
	if response_code != 200:
		print("❌ Erreur Firestore:", response_code)
		var body_text = body.get_string_from_utf8()
		print("Body:", body_text)
		return

	var body_text = body.get_string_from_utf8()
	print("📦 Body reçu:", body_text)
	
	var json = JSON.parse_string(body_text)
	
	if json == null:
		print("❌ Erreur parsing JSON")
		return
	
	print("✅ JSON parsé avec succès")
	
	if not json.has("documents"):
		print("ℹ️ Aucune voiture trouvée")
		print("Structure JSON reçue:", json)
		return
	
	print("🚗 Nombre de voitures trouvées:", len(json["documents"]))
	
	for doc in json["documents"]:
		print("--- Document ---")
		print("ID:", doc.get("name", "N/A"))
		
		var fields = doc["fields"]
		
		# Récupération sécurisée des champs
		var modele = fields.get("modele", {}).get("stringValue", "Inconnu")
		var panne_id = fields.get("panneId", {}).get("stringValue", "Inconnu")
		var created_at = fields.get("createdAt", {}).get("stringValue", fields.get("createdAt", {}).get("timestampValue", "Inconnu"))
		
		print("   Modèle :", modele)
		print("   Panne ID :", panne_id)
		print("   Créée le :", created_at)
