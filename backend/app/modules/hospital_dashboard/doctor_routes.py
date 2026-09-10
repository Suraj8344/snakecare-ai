from uuid import UUID

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import select

from app.api.dependencies import DatabaseSession
from app.modules.ambulance_tracking.routes import commit
from app.modules.auth.dependencies import CurrentUser
from app.modules.auth.models import AuthAuditEvent, User
from app.modules.hospital_coordination.models import HospitalFacility
from app.modules.hospital_dashboard.models import HospitalDoctor

router = APIRouter(prefix="/hospital-doctors", tags=["hospital-staff"])


class DoctorInput(BaseModel):
    hospital_id: UUID
    email: str = Field(min_length=3, max_length=320)
    verification_reference: str = Field(min_length=3, max_length=120, pattern=r".*\S.*")


async def managed(session: DatabaseSession, user: CurrentUser) -> list[HospitalFacility]:
    if user.role != "hospital_admin":
        raise HTTPException(403, "Only hospital authorities can manage doctors.")
    return list(
        await session.scalars(
            select(HospitalFacility).where(
                HospitalFacility.managed_by_user_id == user.id,
                HospitalFacility.is_active.is_(True),
            )
        )
    )


@router.get("")
async def roster(session: DatabaseSession, user: CurrentUser):
    facilities = await managed(session, user)
    members = await session.scalars(
        select(HospitalDoctor).where(HospitalDoctor.hospital_id.in_([h.id for h in facilities]))
    )
    doctors = []
    for member in members:
        doctor = await session.get(User, member.user_id)
        if doctor:
            doctors.append(
                {
                    "id": str(member.id),
                    "name": doctor.display_name,
                    "email": doctor.email,
                    "hospital_id": str(member.hospital_id),
                    "verification_reference": member.verification_reference,
                }
            )
    return {
        "hospitals": [{"id": str(h.id), "name": h.name} for h in facilities],
        "doctors": doctors,
    }


@router.post("", status_code=201)
async def enroll(payload: DoctorInput, session: DatabaseSession, user: CurrentUser):
    facilities = await managed(session, user)
    if payload.hospital_id not in [h.id for h in facilities]:
        raise HTTPException(403, "Select a hospital managed by your account.")
    target = await session.scalar(
        select(User).where(User.email == payload.email.strip().lower()).with_for_update()
    )
    if target is None or not target.email_verified or target.status != "active":
        raise HTTPException(409, "The doctor must first register and verify their email.")
    if target.role not in {"patient", "doctor"} or target.id == user.id:
        raise HTTPException(409, "This account cannot be enrolled as a doctor.")
    existing = await session.scalar(
        select(HospitalDoctor).where(HospitalDoctor.user_id == target.id)
    )
    if existing:
        raise HTTPException(409, "This doctor already has a hospital membership.")
    member = HospitalDoctor(
        user_id=target.id,
        hospital_id=payload.hospital_id,
        assigned_by=user.id,
        verification_reference=payload.verification_reference,
    )
    session.add(member)
    target.role = "doctor"
    session.add(
        AuthAuditEvent(
            user_id=target.id,
            event_type="hospital_doctor_enrolled",
            outcome="success",
            details={"actor_user_id": str(user.id), "hospital_id": str(payload.hospital_id)},
        )
    )
    await commit(session)
    return {"id": str(member.id), "status": "enrolled"}
