# DevOps-Lab — Chaîne CI/CD complète sur Azure

> Projet personnel de montée en compétence DevOps / Cloud, mené de bout en bout : d'une API Python jusqu'à un **déploiement automatisé en production** sur Azure Container Apps.

![Azure](https://img.shields.io/badge/Azure-Container_Apps-0078D4?logo=microsoftazure&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Conteneurisation-2496ED?logo=docker&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.11-3776AB?logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-API_REST-009688?logo=fastapi&logoColor=white)
![CI/CD](https://img.shields.io/badge/CI%2FCD-Azure_Pipelines-2560E0?logo=azuredevops&logoColor=white)
![Tests](https://img.shields.io/badge/Tests-pytest-0A9EDC?logo=pytest&logoColor=white)

---

## Pourquoi ce projet

Ce dépôt n'est pas un tutoriel recopié : c'est un **laboratoire construit pas à pas**, avec l'objectif de maîtriser concrètement la chaîne DevOps complète — et de préparer les certifications **Microsoft AZ-104** (Azure Administrator) et **AZ-400** (DevOps Engineer Expert).

L'application est volontairement simple (une API REST minimale). **Ce n'est pas l'application qui compte, c'est tout ce qu'il y a autour** : le versionnement, les tests, l'automatisation, la conteneurisation, le déploiement et la gouvernance.

---

## Ce qui a été réalisé

Une chaîne complète, **du commit à la production, sans intervention manuelle** :

```
Commit sur main
      │
      ▼
┌─────────────────────────────────────────────┐
│  Pipeline Azure DevOps (azure-pipelines.yml) │
│                                              │
│  Stage CI  ──► tests pytest                  │
│      │  (si et seulement si succès)          │
│      ▼                                        │
│  Stage CD  ──► docker build                  │
│              ──► push vers Azure ACR         │
│              ──► déploiement Container Apps  │
└─────────────────────────────────────────────┘
      │
      ▼
  Application en ligne (HTTPS, URL publique)
```

**Points clés de l'implémentation :**

- **Déploiement conditionnel** : le stage CD ne s'exécute que si les tests passent **et** uniquement depuis la branche `main` (jamais depuis une Pull Request).
- **Traçabilité des versions** : chaque image est taguée avec l'identifiant de build (`$(Build.BuildId)`), ce qui permet de savoir exactement quel code tourne en production et de revenir en arrière.
- **Authentification sans secret en clair** : le pipeline s'authentifie à Azure via une **Service Connection** (Service Principal), limitée au seul groupe de ressources du projet — principe de moindre privilège.
- **Branch policy** : aucune Pull Request ne peut être fusionnée dans `main` si les tests échouent. La règle est appliquée par la machine, pas par la discipline humaine.

---

## Architecture

```
Développeur
    │  git push / Pull Request
    ▼
Azure Repos ──────► Azure Pipelines
                          │
                    ┌─────┴─────┐
                    │           │
                  Tests      Build image
                              │
                              ▼
                    Azure Container Registry (privé)
                              │  pull
                              ▼
                    Azure Container Apps
                              │
                              ▼
                    🌐 API en ligne (HTTPS)
```

**Stack technique**

| Couche | Technologie |
|---|---|
| Application | Python 3.11, FastAPI, Uvicorn |
| Tests | pytest, TestClient (httpx) |
| Conteneurisation | Docker (image `python:3.11-slim`) |
| Registre | Azure Container Registry (ACR) |
| Exécution | Azure Container Apps (serverless) |
| CI/CD | Azure Pipelines (YAML multi-stages) |
| Versionnement | Git, Pull Requests, branch policies |

---

## Structure du dépôt

```
.
├── app/                     # Code de l'application (FastAPI)
│   └── main.py
├── tests/                   # Tests automatisés
│   └── test_health.py
├── docs/                    # Documentation du projet
├── infra/                   # Infrastructure as Code (à venir : Bicep / Terraform)
├── azure-pipelines.yml      # Pipeline CI/CD (2 stages)
├── Dockerfile               # Image de production
├── .dockerignore
├── pytest.ini               # Configuration des tests
├── requirements.txt         # Dépendances de PRODUCTION
└── requirements-dev.txt     # Dépendances de développement/test
```

**Détail qui compte :** les dépendances sont **séparées** entre production et développement. L'image de production n'embarque ni pytest ni httpx — image plus légère, surface d'attaque réduite.

---

## Le Dockerfile, commenté

```dockerfile
FROM python:3.11-slim

WORKDIR /app

# Copier D'ABORD les dépendances : tant que requirements.txt ne change pas,
# Docker réutilise cette couche en cache → reconstructions ~25x plus rapides
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app ./app

EXPOSE 8000

# 0.0.0.0 (et non 127.0.0.1) : indispensable pour que l'app soit
# joignable depuis l'extérieur du conteneur
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

Mesuré sur ce projet : premier build **32 s**, reconstruction sans changement de dépendances **1,2 s** grâce au cache de couches.

---

## Lancer le projet en local

```bash
# 1. Environnement virtuel
python -m venv .venv
source .venv/bin/activate          # Windows : .\.venv\Scripts\Activate.ps1

# 2. Dépendances (dev)
pip install -r requirements-dev.txt

# 3. Tests
pytest

# 4. Lancer l'API
uvicorn app.main:app --reload
# → http://127.0.0.1:8000/health   et   /docs (Swagger auto-généré)
```

**Avec Docker :**

```bash
docker build -t devops-lab-api .
docker run -p 8000:8000 devops-lab-api
```

---

## Déployer sur Azure

> Remplacez les valeurs entre `<>` par les vôtres. Aucun secret n'est versionné dans ce dépôt.

```bash
# Groupe de ressources
az group create --name <RESOURCE_GROUP> --location <REGION>

# Registre de conteneurs
az acr create --resource-group <RESOURCE_GROUP> --name <ACR_NAME> --sku Basic

# Environnement + application
az containerapp env create --name <ENV_NAME> --resource-group <RESOURCE_GROUP> --location <REGION>

az containerapp create \
  --name <APP_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --environment <ENV_NAME> \
  --image <ACR_NAME>.azurecr.io/devops-lab-api:1.0.0 \
  --registry-server <ACR_NAME>.azurecr.io \
  --target-port 8000 \
  --ingress external
```

**Nettoyage** (bonne pratique FinOps — ne jamais laisser tourner des ressources inutilisées) :

```bash
az group delete --name <RESOURCE_GROUP> --yes
```

---

## Compétences couvertes — lien avec AZ-104 et AZ-400

Ce projet a été construit comme support pratique de préparation aux certifications Microsoft.

### AZ-400 — DevOps Engineer Expert

| Domaine de l'examen | Mise en pratique dans ce projet |
|---|---|
| Développement d'une stratégie de contrôle de version | Git, stratégie de branches, Pull Requests, squash merge, branch policies |
| Implémentation de l'intégration continue | Pipeline YAML multi-stages, tests automatisés bloquants |
| Implémentation de la livraison continue | Stage CD conditionnel, déploiement automatisé sur Container Apps |
| Gestion des dépendances et des artefacts | Séparation prod/dev, registre d'images privé, versionnement par tags |
| Stratégie de sécurité et conformité | Service Principal à portée limitée, aucun secret dans le code, `.gitignore`/`.dockerignore` |
| Instrumentation et feedback | Lecture des logs de pipeline et de conteneur, diagnostic d'incidents |

### AZ-104 — Azure Administrator

| Domaine de l'examen | Mise en pratique dans ce projet |
|---|---|
| Identités et gouvernance | Service Principal, Personal Access Token, principe de moindre privilège |
| Ressources Azure | Resource Groups, resource providers, régions, gestion du cycle de vie |
| Calcul (conteneurs) | Azure Container Registry, Azure Container Apps, révisions |
| Surveillance | Log Analytics (workspace ACA), logs système et applicatifs |

---

## Incidents rencontrés et résolus

Un projet réel se mesure aussi aux problèmes qu'on sait diagnostiquer. Extraits du parcours :

| Symptôme | Cause identifiée | Résolution |
|---|---|---|
| `TasksOperationsNotAllowed` sur `az acr build` | ACR Tasks non autorisé sur l'abonnement | Build sur l'agent (`docker build`) puis push |
| `UNAUTHORIZED` au déploiement | Container App sans identifiants du registre privé | `az containerapp registry set` |
| Déploiement déclenché depuis une Pull Request | Absence de condition de branche | `eq(variables['Build.SourceBranch'],'refs/heads/main')` |
| `ActivationFailed` / `ProbeFailed` | Sonde de démarrage sur `/` (route inexistante → 404) | Ajout d'une route racine dans l'API |
| Deux versions servies simultanément | Mode multi-révisions actif | `az containerapp revision set-mode --mode single` |
| `ModuleNotFoundError` en CI | Racine du projet absente du `PYTHONPATH` | `pytest.ini` avec `pythonpath = .` |

---

## Prochaines étapes

- [ ] **Infrastructure as Code** : décrire l'infrastructure en Bicep, puis Terraform
- [ ] **Sécurité** : remplacer l'admin user de l'ACR par une **Managed Identity** (accès sans secret) ; intégrer Azure Key Vault
- [ ] **DevSecOps** : scans de dépendances, de code et d'images dans le pipeline
- [ ] **Observabilité** : Application Insights, alertes, tableaux de bord
- [ ] **Stratégies de déploiement** : blue/green et canary via les révisions Container Apps
- [ ] **Kubernetes** : portage sur AKS

---

## Notes

- Projet **personnel d'apprentissage** — indépendant de tout contexte professionnel.
- Aucun secret, identifiant ou ressource réelle n'est versionné dans ce dépôt.
- Le parcours a été documenté étape par étape (une fiche de synthèse par jalon).

---

**Auteur** — Ousmane Cisse · [LinkedIn](www.linkedin.com/in/cisse-ousmane) · En préparation : AZ-104 → AZ-400
