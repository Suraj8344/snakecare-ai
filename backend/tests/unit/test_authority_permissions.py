from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock
from uuid import uuid4

import pytest
from fastapi import HTTPException
from httpx import ASGITransport, AsyncClient
from sqlalchemy.exc import IntegrityError

from app.core.config import Settings
from app.main import create_app
from app.modules.ambulance_tracking.routes import commit, hospital
from app.modules.hospital_dashboard.doctor_routes import DoctorInput, enroll, roster


@pytest.mark.asyncio
async def test_doctor_enrollment_is_scoped_and_audited():
    hospital_id, manager_id, doctor_id = uuid4(), uuid4(), uuid4()
    manager = SimpleNamespace(id=manager_id, role="hospital_admin")
    facility = SimpleNamespace(id=hospital_id, name="Synthetic hospital")
    doctor = SimpleNamespace(
        id=doctor_id,
        role="patient",
        email_verified=True,
        status="active",
        display_name="Test doctor",
        email="test@example.com",
    )
    session = MagicMock()
    session.scalars = AsyncMock(return_value=[facility])
    session.scalar = AsyncMock(side_effect=[doctor, None])
    session.commit = AsyncMock()
    payload = DoctorInput(
        hospital_id=hospital_id, email=doctor.email, verification_reference="VERIFIED-001"
    )
    result = await enroll(payload, session, manager)
    assert result["status"] == "enrolled"
    assert doctor.role == "doctor"
    assert session.add.call_count == 2
    membership, audit = [call.args[0] for call in session.add.call_args_list]
    assert membership.hospital_id == hospital_id
    assert membership.assigned_by == manager_id
    assert audit.details["actor_user_id"] == str(manager_id)
    session.commit.assert_awaited_once()

    membership.id = uuid4()
    session.scalars = AsyncMock(side_effect=[[facility], [membership]])
    session.get = AsyncMock(return_value=doctor)
    result = await roster(session, manager)
    assert result["doctors"][0]["email"] == doctor.email
    assert result["hospitals"] == [{"id": str(hospital_id), "name": facility.name}]


@pytest.mark.asyncio
async def test_foreign_hospital_enrollment_never_changes_account():
    session = MagicMock()
    session.scalars = AsyncMock(return_value=[])
    payload = DoctorInput(
        hospital_id=uuid4(), email="test@example.com", verification_reference="VERIFIED-001"
    )
    with pytest.raises(HTTPException) as error:
        await enroll(payload, session, SimpleNamespace(id=uuid4(), role="hospital_admin"))
    assert error.value.status_code == 403
    session.add.assert_not_called()


@pytest.mark.asyncio
@pytest.mark.parametrize("role", ["government_admin", "patient", "doctor"])
async def test_non_hospital_roles_cannot_read_doctor_roster(role):
    session = MagicMock()
    with pytest.raises(HTTPException) as error:
        await roster(session, SimpleNamespace(id=uuid4(), role=role))
    assert error.value.status_code == 403
    session.scalars.assert_not_called()


@pytest.mark.asyncio
async def test_duplicate_assignment_rolls_back_transaction():
    session = MagicMock()
    session.commit = AsyncMock(side_effect=IntegrityError("insert", {}, Exception("duplicate")))
    session.rollback = AsyncMock()
    with pytest.raises(HTTPException) as error:
        await commit(session)
    assert error.value.status_code == 409
    session.rollback.assert_awaited_once()


@pytest.mark.asyncio
async def test_active_owned_hospital_is_available_for_assignment():
    facility = SimpleNamespace(is_active=True, managed_by_user_id=uuid4())
    session = MagicMock()
    session.get = AsyncMock(return_value=facility)
    assert await hospital(session, uuid4()) is facility


@pytest.mark.asyncio
async def test_authority_backend_readiness_with_reachable_database():
    app = create_app(Settings(environment="test", database_url="sqlite+aiosqlite:///:memory:"))
    async with app.router.lifespan_context(app):
        async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
            response = await client.get("/api/v1/ready")
    assert response.status_code == 200
    assert response.json()["status"] == "ready"


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "facility",
    [
        None,
        SimpleNamespace(is_active=False),
        SimpleNamespace(is_active=True, managed_by_user_id=None),
    ],
)
async def test_unmanaged_or_inactive_hospital_cannot_receive_assignment(facility):
    session = MagicMock()
    session.get = AsyncMock(return_value=facility)
    with pytest.raises(HTTPException) as error:
        await hospital(session, uuid4())
    assert error.value.status_code == 404


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "target",
    [
        None,
        SimpleNamespace(email_verified=False),
        SimpleNamespace(email_verified=True, status="active", role="government_admin"),
    ],
)
async def test_unverified_or_privileged_account_cannot_be_enrolled(target):
    hospital_id = uuid4()
    session = MagicMock()
    session.scalars = AsyncMock(return_value=[SimpleNamespace(id=hospital_id)])
    session.scalar = AsyncMock(return_value=target)
    payload = DoctorInput(
        hospital_id=hospital_id, email="test@example.com", verification_reference="VERIFIED-001"
    )
    with pytest.raises(HTTPException) as error:
        await enroll(payload, session, SimpleNamespace(id=uuid4(), role="hospital_admin"))
    assert error.value.status_code == 409
    session.add.assert_not_called()
