"""add tentative_by to plans

Revision ID: b7a4e2f19c05
Revises: 8e3b6c1d9f42
Create Date: 2026-12-22 12:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'b7a4e2f19c05'
down_revision: Union[str, Sequence[str], None] = '8e3b6c1d9f42'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    op.add_column('plans', sa.Column('tentative_by', sa.Uuid(), sa.ForeignKey('users.id'), nullable=True))
    # Maybe plans from before this column were marked by whoever added them.
    op.execute("UPDATE plans SET tentative_by = created_by WHERE is_tentative")


def downgrade() -> None:
    """Downgrade schema."""
    op.drop_column('plans', 'tentative_by')
