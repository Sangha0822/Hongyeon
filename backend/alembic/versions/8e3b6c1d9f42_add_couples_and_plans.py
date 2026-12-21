"""add couples and plans

Revision ID: 8e3b6c1d9f42
Revises: 5d2f8a91c3e4
Create Date: 2026-12-21 12:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = '8e3b6c1d9f42'
down_revision: Union[str, Sequence[str], None] = '5d2f8a91c3e4'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    op.create_table(
        'couples',
        sa.Column('id', sa.Uuid(), primary_key=True),
        sa.Column('user_a_id', sa.Uuid(), sa.ForeignKey('users.id'), nullable=False),
        sa.Column('user_b_id', sa.Uuid(), sa.ForeignKey('users.id'), nullable=False),
        sa.Column('anniversary', sa.Date(), nullable=True),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
        sa.Column('ended_at', sa.DateTime(timezone=True), nullable=True),
        sa.UniqueConstraint('user_a_id', 'user_b_id'),
    )
    op.create_table(
        'plans',
        sa.Column('id', sa.Uuid(), primary_key=True),
        sa.Column('couple_id', sa.Uuid(), sa.ForeignKey('couples.id', ondelete='CASCADE'), nullable=False),
        sa.Column('created_by', sa.Uuid(), sa.ForeignKey('users.id'), nullable=False),
        sa.Column('title', sa.String(40), nullable=False),
        sa.Column('kind', sa.String(20), nullable=False),
        sa.Column('start_date', sa.Date(), nullable=False),
        sa.Column('end_date', sa.Date(), nullable=True),
        sa.Column('place', sa.String(40), nullable=True),
        sa.Column('note', sa.String(200), nullable=True),
        sa.Column('is_tentative', sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index('ix_plans_couple_id', 'plans', ['couple_id'])

    # Couples paired today get a couple row (lower id first, the same order the app uses),
    # and their shared date moves onto it.
    op.execute("""
        INSERT INTO couples (id, user_a_id, user_b_id, anniversary, created_at)
        SELECT gen_random_uuid(), u.id, u.partner_id, COALESCE(u.anniversary, p.anniversary), now()
        FROM users u JOIN users p ON p.id = u.partner_id
        WHERE u.id < u.partner_id
    """)
    op.execute("UPDATE users SET anniversary = NULL WHERE partner_id IS NOT NULL")


def downgrade() -> None:
    """Downgrade schema."""
    # Put current couples' dates back on both partners' rows before the couples go.
    op.execute("""
        UPDATE users u SET anniversary = c.anniversary
        FROM couples c
        WHERE c.ended_at IS NULL AND u.partner_id IS NOT NULL AND (u.id = c.user_a_id OR u.id = c.user_b_id)
    """)
    op.drop_index('ix_plans_couple_id', table_name='plans')
    op.drop_table('plans')
    op.drop_table('couples')
