from __future__ import annotations

import json
import logging
import os
import sys
import time
from typing import Optional
from uuid import uuid4

from fastapi import FastAPI, Header, HTTPException, Request, Response, status

from . import __version__
from .models import Payment, PaymentRequest
from .service import IdempotencyConflict, PaymentStore


class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        entry = {"level": record.levelname, "message": record.getMessage(), "logger": record.name}
        entry.update(getattr(record, "fields", {}))
        return json.dumps(entry)


handler = logging.StreamHandler(sys.stdout)
handler.setFormatter(JsonFormatter())
log = logging.getLogger("payments_api")
log.addHandler(handler)
log.setLevel(os.getenv("LOG_LEVEL", "INFO"))
log.propagate = False

app = FastAPI(title="Payments API", version=os.getenv("APP_VERSION", __version__))
store = PaymentStore()


@app.middleware("http")
async def access_log(request: Request, call_next):
    request_id = request.headers.get("x-request-id") or uuid4().hex
    started = time.perf_counter()
    response = await call_next(request)
    response.headers["x-request-id"] = request_id
    log.info(
        "request",
        extra={
            "fields": {
                "request_id": request_id,
                "method": request.method,
                "path": request.url.path,
                "status": response.status_code,
                "duration_ms": round((time.perf_counter() - started) * 1000, 2),
            }
        },
    )
    return response


@app.get("/healthz")
def healthz() -> dict:
    return {"status": "ok"}


@app.get("/version")
def version() -> dict:
    return {"version": app.version, "environment": os.getenv("ENVIRONMENT", "local")}


@app.post("/v1/payments", response_model=Payment, status_code=status.HTTP_201_CREATED)
def create_payment(
    body: PaymentRequest,
    response: Response,
    idempotency_key: Optional[str] = Header(default=None, max_length=128),
) -> Payment:
    try:
        payment, created = store.create(body, idempotency_key)
    except IdempotencyConflict:
        raise HTTPException(status.HTTP_409_CONFLICT, "Idempotency-Key reused with a different request") from None
    if not created:
        response.status_code = status.HTTP_200_OK
    return payment


@app.get("/v1/payments/{payment_id}", response_model=Payment)
def get_payment(payment_id: str) -> Payment:
    payment = store.get(payment_id)
    if payment is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Payment not found")
    return payment
