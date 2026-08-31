from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)

def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}

def test_health_status_value():
    response = client.get("/health")
    assert response.json()["status"] == "ok"   # la valeur attendue du champ "status"