from fastapi import FastAPI

app = FastAPI()         # crée l'instance de l'application
@app.get("/")
def root():
    return {"message": "DevOps-Lab API", "health": "/health"}
@app.get("/health")     # méthode GET + chemin de l'endpoint
def health():
    return  {"status": "ok"}       # le dictionnaire attendu