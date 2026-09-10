"""Hospital-owned doctor memberships."""

import sqlalchemy as sa

from alembic import op

revision = "20260910_0015"
down_revision = "20260908_0014"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "hospital_doctors",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False
        ),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False
        ),
        sa.Column("user_id", sa.Uuid(), sa.ForeignKey("users.id"), nullable=False, unique=True),
        sa.Column(
            "hospital_id", sa.Uuid(), sa.ForeignKey("hospital_facilities.id"), nullable=False
        ),
        sa.Column("assigned_by", sa.Uuid(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("verification_reference", sa.String(120), nullable=False),
    )
    op.create_index("ix_hospital_doctors_hospital_id", "hospital_doctors", ["hospital_id"])


def downgrade():
    op.drop_table("hospital_doctors")
