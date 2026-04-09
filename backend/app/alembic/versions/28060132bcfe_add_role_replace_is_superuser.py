"""Add role column, replace is_superuser

Revision ID: 28060132bcfe
Revises: fe56fa70289e
Create Date: 2026-04-09 12:00:00.000000

"""
from alembic import op
import sqlalchemy as sa

# revision identifiers, used by Alembic.
revision = '28060132bcfe'
down_revision = 'fe56fa70289e'
branch_labels = None
depends_on = None


def upgrade():
    # Step 1: Add role column — default 'member' ensures existing rows are valid
    op.add_column('user', sa.Column('role', sa.String(), nullable=False, server_default='member'))
    # Step 2: Migrate existing superusers to admin role before dropping the old column
    op.execute("UPDATE \"user\" SET role = 'admin' WHERE is_superuser = true")
    # Step 3: Remove legacy boolean — role enum is now the single source of truth
    op.drop_column('user', 'is_superuser')
    # Step 4: Remove server default — app-level default (Pydantic) handles new rows
    op.alter_column('user', 'role', server_default=None)


def downgrade():
    op.add_column('user', sa.Column('is_superuser', sa.Boolean(), nullable=False, server_default=sa.text('false')))
    op.execute("UPDATE \"user\" SET is_superuser = true WHERE role = 'admin'")
    op.drop_column('user', 'role')
    op.alter_column('user', 'is_superuser', server_default=None)
