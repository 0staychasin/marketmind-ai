"""SQLite storage and deterministic demo seed data."""
import calendar
import os
import sqlite3
from datetime import date, datetime
from pathlib import Path

DB_PATH = Path(os.getenv("MARKETMIND_DB", Path(__file__).resolve().parent.parent / "marketmind.db"))
DB_PATH.parent.mkdir(parents=True, exist_ok=True)


def connect():
    c = sqlite3.connect(DB_PATH, timeout=15)
    c.row_factory = sqlite3.Row
    c.execute("PRAGMA foreign_keys=ON")
    c.execute("PRAGMA busy_timeout=15000")
    return c


def init_db():
    with connect() as db:
        db.executescript("""
        CREATE TABLE IF NOT EXISTS products(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            price REAL NOT NULL CHECK(price>=0),
            tags TEXT NOT NULL DEFAULT '',
            sales_count INTEGER NOT NULL DEFAULT 0,
            stock_quantity INTEGER NOT NULL DEFAULT 0 CHECK(stock_quantity>=0)
        );
        CREATE TABLE IF NOT EXISTS customers(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            interests TEXT NOT NULL DEFAULT '',
            segment TEXT NOT NULL DEFAULT 'I ri'
        );
        CREATE TABLE IF NOT EXISTS campaigns(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            channel TEXT NOT NULL,
            audience TEXT NOT NULL,
            message TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'Draft',
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );
        CREATE TABLE IF NOT EXISTS sales(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
            quantity INTEGER NOT NULL CHECK(quantity>0),
            unit_price REAL NOT NULL CHECK(unit_price>=0),
            total REAL NOT NULL CHECK(total>=0),
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );
        CREATE TABLE IF NOT EXISTS app_meta(
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
        );
        """)

        columns = {row["name"] for row in db.execute("PRAGMA table_info(products)")}
        if "stock_quantity" not in columns:
            db.execute("ALTER TABLE products ADD COLUMN stock_quantity INTEGER NOT NULL DEFAULT 0")
            db.executemany(
                "UPDATE products SET stock_quantity=? WHERE id=?",
                [(18, 1), (4, 2), (26, 3), (8, 4), (3, 5), (42, 6)],
            )

        if db.execute("SELECT COUNT(*) FROM products").fetchone()[0] == 0:
            db.executemany(
                "INSERT INTO products(name,category,price,tags,stock_quantity) VALUES(?,?,?,?,?)",
                [
                    ("Kufje Wireless Pro", "Elektronikë", 49.99, "teknologji,audio,wireless", 18),
                    ("Orë Smart Fit", "Elektronikë", 79.90, "teknologji,fitness,smart", 4),
                    ("Çantë Urban", "Aksesorë", 34.50, "mode,çantë,urban", 26),
                    ("Atlete Sport", "Veshje", 59.00, "sport,fitness,veshje", 8),
                    ("Llambë Smart Home", "Shtëpi", 25.00, "teknologji,shtepi,smart", 3),
                    ("Bluze Basic", "Veshje", 19.99, "mode,veshje,basic", 42),
                ],
            )

        if db.execute("SELECT COUNT(*) FROM customers").fetchone()[0] == 0:
            db.executemany(
                "INSERT INTO customers(name,email,interests,segment) VALUES(?,?,?,?)",
                [
                    ("Arta Krasniqi", "arta@example.com", "teknologji,fitness", "Aktiv"),
                    ("Blerim Gashi", "blerim@example.com", "mode,veshje", "I rregullt"),
                    ("Drita Berisha", "drita@example.com", "smart,shtepi,teknologji", "Aktiv"),
                    ("Erion Hoxha", "erion@example.com", "sport,fitness", "I ri"),
                ],
            )

        if db.execute("SELECT COUNT(*) FROM sales").fetchone()[0] == 0:
            for product_id, quantity in [(1, 32), (2, 24), (3, 18), (4, 27), (5, 14), (6, 21)]:
                product = db.execute("SELECT price FROM products WHERE id=?", (product_id,)).fetchone()
                if product:
                    db.execute(
                        "INSERT INTO sales(product_id,quantity,unit_price,total) VALUES(?,?,?,?)",
                        (product_id, quantity, product["price"], round(quantity * product["price"], 2)),
                    )

        # Add a one-time, clearly labelled synthetic history so the monthly chart
        # demonstrates seasonality and comparisons on a fresh or existing demo DB.
        seeded = db.execute("SELECT value FROM app_meta WHERE key='demo_sales_history_v1'").fetchone()
        if not seeded and db.execute("SELECT COUNT(*) FROM products").fetchone()[0] >= 6:
            today = date.today()
            products = {
                row["id"]: row["price"]
                for row in db.execute("SELECT id, price FROM products WHERE id IN (1,2,3,4,6)")
            }
            start_month = today.month - 11
            start_year = today.year
            while start_month <= 0:
                start_month += 12
                start_year -= 1

            for month_offset in range(12):
                month_number = start_month + month_offset
                year = start_year
                while month_number > 12:
                    month_number -= 12
                    year += 1
                # Distinct monthly quantities create a realistic-looking demo trend.
                quantities = [
                    2 + (month_offset % 4),
                    1 + (month_offset % 3),
                    2 + ((month_offset + 1) % 3),
                    1 + (month_offset % 4),
                    3 + (month_offset % 2),
                ]
                for (product_id, quantity, day, hour) in zip(
                    [1, 2, 3, 4, 6], quantities, [3, 8, 12, 16, 18], [9, 11, 13, 15, 17]
                ):
                    if product_id not in products:
                        continue
                    last_day = calendar.monthrange(year, month_number)[1]
                    actual_day = min(day, last_day)
                    if year == today.year and month_number == today.month:
                        actual_day = min(actual_day, today.day)
                    created_at = datetime(
                        year, month_number, actual_day, hour, 0, 0
                    ).strftime("%Y-%m-%d %H:%M:%S")
                    db.execute(
                        "INSERT INTO sales(product_id,quantity,unit_price,total,created_at) VALUES(?,?,?,?,?)",
                        (
                            product_id,
                            quantity,
                            products[product_id],
                            round(quantity * products[product_id], 2),
                            created_at,
                        ),
                    )
            db.execute(
                "INSERT INTO app_meta(key,value) VALUES('demo_sales_history_v1',?)",
                (f"seeded-{today.isoformat()}-synthetic",),
            )
