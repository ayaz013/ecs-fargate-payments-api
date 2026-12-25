from __future__ import annotations

from threading import Lock
from typing import Dict, Optional, Tuple

from .models import Gateway, Payment, PaymentRequest, PaymentStatus

CURRENCY_ROUTES = {"INR": Gateway.razorpay}
DEFAULT_GATEWAY = Gateway.stripe
DECLINE_TEST_AMOUNT = 4_000_002


def route(request: PaymentRequest) -> Gateway:
    """Pick a gateway: an explicit choice wins, then currency rules, then the default."""
    return request.gateway or CURRENCY_ROUTES.get(request.currency, DEFAULT_GATEWAY)


class PaymentStore:
    """In-memory store with idempotency keys. Swap for DynamoDB in a later iteration."""

    def __init__(self) -> None:
        self._payments: Dict[str, Payment] = {}
        self._idempotency: Dict[str, Tuple[PaymentRequest, str]] = {}
        self._lock = Lock()

    def create(self, request: PaymentRequest, idempotency_key: Optional[str] = None) -> Tuple[Payment, bool]:
        """Return (payment, created). Replays with the same key return the original payment."""
        with self._lock:
            if idempotency_key and idempotency_key in self._idempotency:
                original_request, payment_id = self._idempotency[idempotency_key]
                if original_request != request:
                    raise IdempotencyConflict(idempotency_key)
                return self._payments[payment_id], False

            status = PaymentStatus.declined if request.amount_minor == DECLINE_TEST_AMOUNT else PaymentStatus.authorised
            payment = Payment(
                amount_minor=request.amount_minor,
                currency=request.currency,
                gateway=route(request),
                status=status,
                reference=request.reference,
            )
            self._payments[payment.id] = payment
            if idempotency_key:
                self._idempotency[idempotency_key] = (request, payment.id)
            return payment, True

    def get(self, payment_id: str) -> Optional[Payment]:
        return self._payments.get(payment_id)


class IdempotencyConflict(Exception):
    pass
