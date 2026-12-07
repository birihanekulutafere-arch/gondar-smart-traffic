"""
Gondar Smart Traffic - Aiven MySQL Deployment Script
Executes aiven_setup.sql using existing backend database configuration
"""

import sys
import os

# Add backend to path
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))

from sqlalchemy import create_engine, text
from database import _resolve_database_url

def execute_sql_script(sql_file_path):
    """Execute SQL script on Aiven MySQL using backend database configuration."""
    
    print("=" * 80)
    print("GONDAR SMART TRAFFIC - AIVEN MYSQL DEPLOYMENT")
    print("=" * 80)
    
    # Get database URL from backend configuration
    database_url = _resolve_database_url()
    
    # Mask password in display
    display_url = database_url
    if '@' in display_url:
        parts = display_url.split('@')
        if ':' in parts[0]:
            user_pass = parts[0].split('://')[-1]
            user = user_pass.split(':')[0]
            display_url = display_url.replace(user_pass, f"{user}:****")
    
    print(f"\n📊 Database: {display_url}")
    print(f"📄 SQL Script: {sql_file_path}")
    print("-" * 80)
    
    try:
        # Create engine with SSL configuration
        engine = create_engine(database_url, pool_pre_ping=True)
        
        # Read SQL script
        with open(sql_file_path, 'r', encoding='utf-8') as f:
            sql_content = f.read()
        
        # Split by semicolon and execute statements
        statements = [s.strip() for s in sql_content.split(';') if s.strip() and not s.strip().startswith('--')]
        
        with engine.connect() as connection:
            print("\n🔄 Executing SQL statements...\n")
            
            for idx, statement in enumerate(statements, 1):
                # Skip pure comments
                if statement.startswith('--') or not statement:
                    continue
                
                # Clean up statement
                clean_stmt = '\n'.join([line for line in statement.split('\n') if not line.strip().startswith('--')])
                if not clean_stmt.strip():
                    continue
                
                try:
                    result = connection.execute(text(clean_stmt))
                    connection.commit()
                    
                    # Try to fetch results (for SELECT statements)
                    try:
                        rows = result.fetchall()
                        if rows:
                            for row in rows:
                                print(f"  ✓ {dict(row)}")
                    except:
                        pass
                    
                    # Show success for CREATE/ALTER statements
                    if any(keyword in clean_stmt.upper() for keyword in ['CREATE TABLE', 'ALTER TABLE', 'ADD COLUMN']):
                        action = "CREATE TABLE" if "CREATE TABLE" in clean_stmt.upper() else "ALTER TABLE"
                        print(f"  ✓ {action} executed successfully")
                        
                except Exception as e:
                    # Ignore "already exists" errors (idempotent)
                    if "already exists" in str(e).lower() or "duplicate" in str(e).lower():
                        print(f"  ⚠ Skipped (already exists)")
                    else:
                        print(f"  ✗ Error: {e}")
                        raise
        
        print("\n" + "=" * 80)
        print("✅ DEPLOYMENT SUCCESSFUL - Running verification queries...")
        print("=" * 80)
        
        # Run verification queries
        with engine.connect() as connection:
            # Show tables
            print("\n📋 TABLES IN DATABASE:")
            result = connection.execute(text("""
                SELECT TABLE_NAME, TABLE_ROWS, 
                       ROUND((DATA_LENGTH + INDEX_LENGTH) / 1024 / 1024, 2) AS size_mb
                FROM INFORMATION_SCHEMA.TABLES
                WHERE TABLE_SCHEMA = DATABASE()
                  AND TABLE_NAME IN ('users', 'fines', 'roads', 'notifications', 'device_tokens')
                ORDER BY TABLE_NAME
            """))
            for row in result:
                print(f"  • {row[0]:<20} Rows: {row[1]:<6} Size: {row[2]} MB")
            
            # Show user roles
            print("\n👥 USER ROLES DISTRIBUTION:")
            result = connection.execute(text("""
                SELECT role, COUNT(*) as count, 
                       GROUP_CONCAT(username SEPARATOR ', ') as users
                FROM users 
                GROUP BY role 
                ORDER BY role
            """))
            for row in result:
                print(f"  • {row[0]:<10} Count: {row[1]:<3} Users: {row[2] or 'None'}")
            
            # Verify 'birihanekulu' is preserved
            print("\n🔐 VERIFYING SUPER-USER:")
            result = connection.execute(text("""
                SELECT username, role, created_at 
                FROM users 
                WHERE username = 'birihanekulu'
            """))
            biri = result.fetchone()
            if biri:
                print(f"  ✓ 'birihanekulu' found with role: {biri[1]}")
            else:
                print(f"  ⚠ 'birihanekulu' not found (needs to be created)")
        
        print("\n" + "=" * 80)
        print("✅ AIVEN MYSQL DEPLOYMENT COMPLETE!")
        print("=" * 80)
        return True
        
    except Exception as e:
        print(f"\n❌ ERROR: {e}")
        import traceback
        traceback.print_exc()
        return False

if __name__ == "__main__":
    script_dir = os.path.dirname(os.path.abspath(__file__))
    sql_script = os.path.join(script_dir, "aiven_setup.sql")
    
    if not os.path.exists(sql_script):
        print(f"❌ SQL script not found: {sql_script}")
        sys.exit(1)
    
    success = execute_sql_script(sql_script)
    sys.exit(0 if success else 1)
