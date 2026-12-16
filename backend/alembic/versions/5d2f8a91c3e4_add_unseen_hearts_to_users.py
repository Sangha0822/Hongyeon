"""add unseen_hearts to users

Revision ID: 5d2f8a91c3e4
Revises: 077e8f944d3b
Create Date: 2026-12-16 22:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = '5d2f8a91c3e4'
down_revision: Union[str, Sequence[str], None] = '077e8f944d3b'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    # server_default fills the existing rows with 0.
    op.add_column('users', sa.Column('unseen_hearts', sa.Integer(), nullable=False, server_default='0'))


def downgrade() -> None:
    """Downgrade schema."""
    op.drop_column('users', 'unseen_hearts')
