from fastapi.testclient import TestClient

from payments_api.main import app

client = TestClient(app)


def pay(body, key=None):
    headers = {"Idempotency-Key": key} if key else {}
    return client.post("/v1/payments", json=body, headers=headers)


def test_healthz():
    r = client.get("/healthz")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}
    assert r.headers["x-request-id"]


def test_inr_routes_to_razorpay():
    r = pay({"amount_minor": 249900, "currency": "inr"})
    assert r.status_code == 201
    body = r.json()
    assert body["gateway"] == "razorpay"
    assert body["currency"] == "INR"
    assert body["status"] == "authorised"


def test_default_gateway_and_explicit_choice():
    assert pay({"amount_minor": 1200, "currency": "USD"}).json()["gateway"] == "stripe"
    assert pay({"amount_minor": 1200, "currency": "USD", "gateway": "paypal"}).json()["gateway"] == "paypal"


def test_decline_test_amount():
    assert pay({"amount_minor": 4000002, "currency": "EUR"}).json()["status"] == "declined"


def test_get_payment_and_404():
    created = pay({"amount_minor": 500, "currency": "GBP"}).json()
    assert client.get(f"/v1/payments/{created['id']}").json()["id"] == created["id"]
    assert client.get("/v1/payments/pay_missing").status_code == 404


def test_idempotent_replay_returns_same_payment():
    first = pay({"amount_minor": 999, "currency": "USD"}, key="order-42")
    replay = pay({"amount_minor": 999, "currency": "USD"}, key="order-42")
    assert first.status_code == 201
    assert replay.status_code == 200
    assert replay.json()["id"] == first.json()["id"]


def test_idempotency_conflict():
    pay({"amount_minor": 100, "currency": "USD"}, key="order-43")
    assert pay({"amount_minor": 200, "currency": "USD"}, key="order-43").status_code == 409


def test_validation_errors():
    assert pay({"amount_minor": 0, "currency": "USD"}).status_code == 422
    assert pay({"amount_minor": 100, "currency": "US1"}).status_code == 422
    assert pay({"amount_minor": 100, "currency": "USD", "gateway": "bitcoin"}).status_code == 422
