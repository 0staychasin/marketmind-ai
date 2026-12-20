"""SQLite storage and demo seed data."""
import os, sqlite3
from pathlib import Path
DB_PATH=Path(os.getenv("MARKETMIND_DB",Path(__file__).resolve().parent.parent/"marketmind.db"))
DB_PATH.parent.mkdir(parents=True,exist_ok=True)
def connect():
 c=sqlite3.connect(DB_PATH,timeout=15); c.row_factory=sqlite3.Row
 c.execute("PRAGMA foreign_keys=ON"); c.execute("PRAGMA busy_timeout=15000")
 return c
def init_db():
 with connect() as db:
  db.executescript("""
  CREATE TABLE IF NOT EXISTS products(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,category TEXT NOT NULL,price REAL NOT NULL CHECK(price>=0),tags TEXT NOT NULL DEFAULT '',sales_count INTEGER NOT NULL DEFAULT 0,stock_quantity INTEGER NOT NULL DEFAULT 0 CHECK(stock_quantity>=0));
  CREATE TABLE IF NOT EXISTS customers(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,email TEXT NOT NULL UNIQUE,interests TEXT NOT NULL DEFAULT '',segment TEXT NOT NULL DEFAULT 'I ri');
  CREATE TABLE IF NOT EXISTS campaigns(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,channel TEXT NOT NULL,audience TEXT NOT NULL,message TEXT NOT NULL,status TEXT NOT NULL DEFAULT 'Draft',created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);
  CREATE TABLE IF NOT EXISTS sales(id INTEGER PRIMARY KEY AUTOINCREMENT,product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE RESTRICT,quantity INTEGER NOT NULL CHECK(quantity>0),unit_price REAL NOT NULL CHECK(unit_price>=0),total REAL NOT NULL CHECK(total>=0),created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);
  """)
  columns={row["name"] for row in db.execute("PRAGMA table_info(products)")}
  if "stock_quantity" not in columns:
   db.execute("ALTER TABLE products ADD COLUMN stock_quantity INTEGER NOT NULL DEFAULT 0")
   db.executemany("UPDATE products SET stock_quantity=? WHERE id=?", [(18,1),(4,2),(26,3),(8,4),(3,5),(42,6)])
  if db.execute("SELECT COUNT(*) FROM products").fetchone()[0]==0:
   db.executemany("INSERT INTO products(name,category,price,tags,stock_quantity) VALUES(?,?,?,?,?)",[
   ("Kufje Wireless Pro","Elektronikë",49.99,"teknologji,audio,wireless",18),("Orë Smart Fit","Elektronikë",79.90,"teknologji,fitness,smart",4),("Çantë Urban","Aksesorë",34.50,"mode,çantë,urban",26),("Atlete Sport","Veshje",59.00,"sport,fitness,veshje",8),("Llambë Smart Home","Shtëpi",25.00,"teknologji,shtepi,smart",3),("Bluze Basic","Veshje",19.99,"mode,veshje,basic",42)])
  if db.execute("SELECT COUNT(*) FROM customers").fetchone()[0]==0:
   db.executemany("INSERT INTO customers(name,email,interests,segment) VALUES(?,?,?,?)",[
   ("Arta Krasniqi","arta@example.com","teknologji,fitness","Aktiv"),("Blerim Gashi","blerim@example.com","mode,veshje","I rregullt"),("Drita Berisha","drita@example.com","smart,shtepi,teknologji","Aktiv"),("Erion Hoxha","erion@example.com","sport,fitness","I ri")])
  if db.execute("SELECT COUNT(*) FROM sales").fetchone()[0]==0:
   for pid,q in [(1,32),(2,24),(3,18),(4,27),(5,14),(6,21)]:
    p=db.execute("SELECT price FROM products WHERE id=?",(pid,)).fetchone()
    if p: db.execute("INSERT INTO sales(product_id,quantity,unit_price,total) VALUES(?,?,?,?)",(pid,q,p["price"],round(q*p["price"],2)))
