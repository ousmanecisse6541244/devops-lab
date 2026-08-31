# Image de base : Python 3.11 en version "slim" (légère)
FROM python:3.11-slim

# Répertoire de travail dans le conteneur
WORKDIR /app

# 1. Copier d'abord SEULEMENT le fichier des dépendances (optimisation cache)
COPY requirements.txt .

# 2. Installer les dépendances de PRODUCTION
RUN pip install --no-cache-dir -r requirements.txt

# 3. Copier le reste du code (le dossier app/)
COPY app ./app

# 4. Documenter le port utilisé par l'application
EXPOSE 8000

# 5. Commande de démarrage : lancer Uvicorn
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]