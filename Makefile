# Raccourcis du devcontainer. « make » seul affiche la liste.
# Les commandes adb posent leurs questions elles-mêmes (voir scripts/adb.sh).

ADB_SCRIPT := scripts/adb.sh

.DEFAULT_GOAL := help
.PHONY: help connect pair tcp watch status disconnect

help: ## Affiche cette liste
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) \
		| awk -F':.*## ' '{ printf "  make %-11s %s\n", $$1, $$2 }'

connect: ## Connecte le téléphone en Wi-Fi (appairage si besoin)
	@bash $(ADB_SCRIPT) connect

pair: ## Appaire le téléphone (une seule fois)
	@bash $(ADB_SCRIPT) pair

tcp: ## Passe le téléphone connecté en adb TCP sur un port fixe
	@bash $(ADB_SCRIPT) tcp

watch: ## Surveille la connexion et la relance si elle tombe
	@bash $(ADB_SCRIPT) watch

status: ## Affiche les appareils connectés et l'adresse mémorisée
	@bash $(ADB_SCRIPT) status

disconnect: ## Ferme les connexions adb
	@bash $(ADB_SCRIPT) disconnect
