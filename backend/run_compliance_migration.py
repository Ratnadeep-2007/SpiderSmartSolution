import os
import asyncio
from dotenv import load_dotenv
from sqlalchemy.ext.asyncio import create_async_engine
from sqlalchemy import text

# Load environment
load_dotenv(".env")
db_url = os.getenv("DATABASE_URL")

async def run_migration():
    if not db_url:
        print("Error: DATABASE_URL not found in .env")
        return

    print("Connecting to database...")
    engine = create_async_engine(db_url)
    
    # Read sql script
    sql_path = "compliance_migration.sql"
    if not os.path.exists(sql_path):
        print(f"Error: {sql_path} file not found.")
        return

    with open(sql_path, "r", encoding="utf-8") as f:
        sql_content = f.read()

    print("Executing compliance migration SQL...")
    async with engine.begin() as conn:
        # Split sql into separate commands (divided by semicolon) to ensure clean execution
        # but running them in the same transaction block.
        # We can also just run the whole content if SQLAlchemy supports it.
        # Let's execute the full content block.
        # We will strip lines and handle comments.
        commands = []
        current_command = []
        for line in sql_content.splitlines():
            # Skip full comment lines
            if line.strip().startswith("--") or not line.strip():
                continue
            current_command.append(line)
            if line.strip().endswith(";"):
                commands.append("\n".join(current_command))
                current_command = []

        for idx, cmd in enumerate(commands, 1):
            if cmd.strip():
                print(f"Running command {idx}...")
                await conn.execute(text(cmd))
        
        print("Compliance schema migration complete!")

if __name__ == "__main__":
    asyncio.run(run_migration())
