# Variables de configuration
NETWORK=projet-net
DB_CONTAINER=db
BACKEND_CONTAINER=backend-node
FRONTEND_CONTAINER=frontend-node

DB_IMAGE=mysql:8.0
BACKEND_IMAGE=amaltalha/projet-node
FRONTEND_IMAGE=amaltalha/projet-frontend

BACKEND_PORT=5001
DB_PORT=3307
FRONTEND_PORT=5173

# Couleurs ANSI
GREEN=\033[0;32m
YELLOW=\033[1;33m
NC=\033[0m

# Étape 1 : Créer le réseau Docker s'il n'existe pas
network:
	@echo "$(YELLOW)[INFO] Création du réseau Docker si nécessaire...$(NC)"
	@docker network inspect $(NETWORK) >/dev/null 2>&1 || docker network create $(NETWORK)

# Étape 2 : Télécharger les images depuis Docker Hub
pull-images:
	@echo "$(YELLOW)[INFO] Téléchargement des images Docker depuis Docker Hub...$(NC)"
	@docker pull $(DB_IMAGE)
	@docker pull $(BACKEND_IMAGE)
	@docker pull $(FRONTEND_IMAGE)

# Étape 3 : Lancer MySQL
db: network pull-images
	@echo "$(YELLOW)[INFO] Lancement du conteneur MySQL...$(NC)"
	@docker run -d --rm --name $(DB_CONTAINER) \
		--network $(NETWORK) \
		-e MYSQL_ALLOW_EMPTY_PASSWORD=true \
		-e MYSQL_DATABASE=stage \
		-p $(DB_PORT):3306 \
		$(DB_IMAGE)

# Étape 4 : Lancer le backend après MySQL
backend: db
	@echo "$(YELLOW)[INFO] Attente de MySQL...$(NC)"
	@while ! docker run --rm --network $(NETWORK) busybox sh -c "nc -z db 3306"; do \
		echo "⏳ En attente que MySQL soit prêt..."; \
		sleep 2; \
	done
	@echo "$(GREEN)[OK] MySQL est prêt, lancement du backend...$(NC)"
	@docker run -d --name $(BACKEND_CONTAINER) \
		--network $(NETWORK) \
		-e DB_HOST=$(DB_CONTAINER) \
		-e DB_USER=root \
		-e DB_PASSWORD= \
		-e DB_NAME=stage \
		-e DB_PORT=3306 \
		-e JWT_SECRET=maSuperCleSecrete123! \
		-e JWT_EXPIRES_IN=1d \
		-e DEFAULT_ADMIN_EMAIL=talha.amal@etu.uae.ac.ma \
		-e DEFAULT_ADMIN_PASSWORD=pass123 \
		-e DEFAULT_ADMIN_NAME=amal \
		-e DEFAULT_ADMIN_LASTNAME=talha \
		-p $(BACKEND_PORT):5001 \
		$(BACKEND_IMAGE)

	@echo "$(YELLOW)[INFO] Initialisation de l'admin...$(NC)"
	@docker exec $(BACKEND_CONTAINER) node src/initAdmin.js

	@echo "$(GREEN)[OK] Backend lancé sur http://localhost:$(BACKEND_PORT)$(NC)"

# Étape 5 : Lancer le frontend après le backend
frontend: backend
	@echo "$(YELLOW)[INFO] Lancement du frontend...$(NC)"
	@docker run -d --name $(FRONTEND_CONTAINER) \
		--network $(NETWORK) \
		-p $(FRONTEND_PORT):5173 \
		$(FRONTEND_IMAGE)

	@echo "$(GREEN)[OK] Frontend lancé sur http://localhost:$(FRONTEND_PORT)$(NC)"

# Étape 6 : tout lancer
run: frontend
	@echo "$(GREEN)[OK] Application complète disponible :$(NC)"
	@echo "  → Backend : http://localhost:$(BACKEND_PORT)"
	@echo "  → Frontend : http://localhost:$(FRONTEND_PORT)"

# Arrêter les conteneurs
stop:
	@echo "$(YELLOW)[INFO] Arrêt des conteneurs...$(NC)"
	@docker stop $(FRONTEND_CONTAINER) 2>/dev/null || true
	@docker stop $(BACKEND_CONTAINER) 2>/dev/null || true
	@docker stop $(DB_CONTAINER) 2>/dev/null || true
	@echo "$(GREEN)[OK] Conteneurs arrêtés.$(NC)"

# Nettoyer (conteneurs + réseau)
clean: stop
	@echo "$(YELLOW)[INFO] Suppression du réseau Docker...$(NC)"
	@docker network rm $(NETWORK) 2>/dev/null || true
	@echo "$(GREEN)[OK] Nettoyage terminé.$(NC)"

.PHONY: run frontend backend db stop clean network pull-images
