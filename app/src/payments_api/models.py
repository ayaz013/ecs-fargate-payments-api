from __future__ import annotations

from datetime import datetime, timezone
from enum import Enum
from typing import Optional
from uuid import uuid4

from pydantic import BaseModel, Field, field_validator


class Gateway(str, Enum):
    stripe = "stripe"
    paypal = "paypal"
    razorpay = "razorpay"


class PaymentStatus(str, Enum):
    authorised = "authorised"
    declined = "declined"


class PaymentRequest(BaseModel):
    amount_minor: int = Field(
        gt=0, le=100_000_000, description="Amount in the smallest currency unit, e.g. paise or cents"
    )
    currency: str = Field(min_length=3, max_length=3, description="ISO 4217 code")
    gateway: Optional[Gateway] = Field(default=None, description="Leave empty to let the router choose")
    reference: Optional[str] = Field(default=None, max_length=64)

    @field_validator("currency")
    @classmethod
    def upper_alpha(cls, v: str) -> str:
        if not v.isalpha():
            raise ValueError("currency must be letters only")
        return v.upper()


class Payment(BaseModel):
    id: str = Field(default_factory=lambda: f"pay_{uuid4().hex[:20]}")
    amount_minor: int
    currency: str
    gateway: Gateway
    status: PaymentStatus
    reference: Optional[str] = None
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
