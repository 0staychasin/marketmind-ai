from pathlib import Path
import re
import sqlite3
from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field, field_validator
from .database import connect, init_db
from .recommender import recommend_products

BASE_DIR = Path(__file__).resolve().parent.parent
app = FastAPI(title="MarketMind AI", description="Platformë demonstrative për marketing inteligjent", version="2.0.0")
app.mount("/static", StaticFiles(directory=BASE_DIR / "static"), name="static")

class ProductIn(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    category: str = Field(min_length=2, max_length=60)
    price: float = Field(ge=0, le=10_000_000)
    tags: str = Field(default="", max_length=300)
    stock_quantity: int = Field(default=0, ge=0, le=1000000)

class CustomerIn(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    email: str = Field(min_length=5, max_length=254)
    interests: str = Field(default="", max_length=300)
    segment: str = Field(default="I ri", max_length=40)
    @field_validator("email")
    @classmethod
    def valid_email(cls, value):
        value = value.strip().lower()
        if not re.fullmatch(r"[A-Z0-9.!#$%&'*+/=?^`{|}~-]+@[A-Z0-9-]+(?:\.[A-Z0-9-]+)+", value, re.I):
            raise ValueError("Shkruaj një adresë email valide")
        return value

class CampaignIn(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    channel: str = Field(min_length=2, max_length=40)
    audience: str = Field(min_length=2, max_length=200)
    message: str = Field(min_length=2, max_length=1000)

class SaleIn(BaseModel):
    product_id: int = Field(gt=0)
    quantity: int = Field(gt=0, le=100000)

@app.on_event("startup")
def startup(): init_db()

@app.get("/")
def home(): return FileResponse(BASE_DIR / "static" / "index.html")

@app.get("/api/health")
def health(): return {"status": "ok", "app": "MarketMind AI", "version": app.version}

@app.get("/api/dashboard")
def dashboard():
    with connect() as db:
        products = db.execute("SELECT COUNT(*) FROM products").fetchone()[0]
        customers = db.execute("SELECT COUNT(*) FROM customers").fetchone()[0]
        campaigns = db.execute("SELECT COUNT(*) FROM campaigns").fetchone()[0]
        sales = db.execute("SELECT COALESCE(SUM(quantity),0) FROM sales").fetchone()[0]
        low_stock = db.execute("SELECT COUNT(*) FROM products WHERE stock_quantity <= 5").fetchone()[0]
        stock_units = db.execute("SELECT COALESCE(SUM(stock_quantity),0) FROM products").fetchone()[0]
        revenue = db.execute("SELECT COALESCE(SUM(total),0) FROM sales").fetchone()[0]
        top = db.execute("SELECT p.name, SUM(s.quantity) AS sales_count, ROUND(SUM(s.total),2) AS revenue FROM sales s JOIN products p ON p.id=s.product_id GROUP BY p.id,p.name ORDER BY sales_count DESC LIMIT 5").fetchall()
        top_revenue = db.execute("SELECT p.name, ROUND(SUM(s.total),2) AS revenue, SUM(s.quantity) AS sales_count FROM sales s JOIN products p ON p.id=s.product_id GROUP BY p.id,p.name ORDER BY revenue DESC LIMIT 5").fetchall()
        alerts = db.execute("SELECT id,name,stock_quantity FROM products WHERE stock_quantity <= 5 ORDER BY stock_quantity ASC LIMIT 8").fetchall()
    return {"products": products, "customers": customers, "campaigns": campaigns, "sales": sales, "estimated_revenue": round(revenue, 2), "stock_units": stock_units, "low_stock_count": low_stock, "low_stock_products": [dict(row) for row in alerts], "top_products": [dict(row) for row in top], "top_revenue_products": [dict(row) for row in top_revenue], "sales_source": "sample_and_recorded_transactions"}


@app.get("/api/analytics/monthly")
def monthly_analytics(months: int = 12):
    from datetime import date
    months = max(3, min(months, 24))
    today = date.today()
    start_year, start_month = today.year, today.month - months + 1
    while start_month <= 0:
        start_year -= 1
        start_month += 12
    start_key = f"{start_year:04d}-{start_month:02d}"
    with connect() as db:
        rows = db.execute("""
            SELECT strftime('%Y-%m', created_at) AS month,
                   COALESCE(SUM(quantity),0) AS units,
                   ROUND(COALESCE(SUM(total),0),2) AS revenue,
                   COUNT(*) AS transactions
            FROM sales
            WHERE strftime('%Y-%m', created_at) >= ?
            GROUP BY strftime('%Y-%m', created_at)
            ORDER BY month
        """, (start_key,)).fetchall()
    by_month = {r["month"]: dict(r) for r in rows}
    series = []
    year, month = start_year, start_month
    for _ in range(months):
        key = f"{year:04d}-{month:02d}"
        item = by_month.get(key, {"month": key, "units": 0, "revenue": 0, "transactions": 0})
        series.append(item)
        month += 1
        if month == 13:
            month, year = 1, year + 1
    current = series[-1]
    previous = series[-2]
    def change(now, before):
        if not before:
            return 100.0 if now > 0 else 0.0
        return round((now - before) / before * 100, 1)
    return {
        "months": series,
        "current_month": current,
        "previous_month": previous,
        "revenue_change_pct": change(current["revenue"], previous["revenue"]),
        "units_change_pct": change(current["units"], previous["units"]),
        "comparison_note": "Krahasimi bëhet me muajin paraprak; muajt pa shitje paraqiten me zero."
    }

@app.get("/api/products")
def get_products():
    with connect() as db:
        return [dict(row) for row in db.execute("SELECT p.*, COALESCE(SUM(s.quantity),0) AS recorded_sales FROM products p LEFT JOIN sales s ON s.product_id=p.id GROUP BY p.id ORDER BY p.id DESC")]

@app.post("/api/products", status_code=201)
def add_product(item: ProductIn):
    with connect() as db:
        cursor = db.execute("INSERT INTO products(name,category,price,tags,stock_quantity) VALUES(?,?,?,?,?)", (item.name.strip(), item.category.strip(), item.price, item.tags.strip(), item.stock_quantity))
        return dict(db.execute("SELECT * FROM products WHERE id=?", (cursor.lastrowid,)).fetchone())

@app.delete("/api/products/{product_id}")
def delete_product(product_id: int):
    with connect() as db:
        if db.execute("SELECT 1 FROM sales WHERE product_id=?", (product_id,)).fetchone():
            raise HTTPException(409, "Produkti ka shitje të regjistruara dhe nuk mund të fshihet")
        cursor = db.execute("DELETE FROM products WHERE id=?", (product_id,))
        if cursor.rowcount == 0: raise HTTPException(404, "Produkti nuk u gjet")
    return {"message": "Produkti u fshi"}

@app.get("/api/customers")
def get_customers():
    with connect() as db: return [dict(row) for row in db.execute("SELECT * FROM customers ORDER BY id DESC")]

@app.post("/api/customers", status_code=201)
def add_customer(item: CustomerIn):
    try:
        with connect() as db:
            cursor = db.execute("INSERT INTO customers(name,email,interests,segment) VALUES(?,?,?,?)", (item.name.strip(), item.email, item.interests.strip(), item.segment.strip()))
            return dict(db.execute("SELECT * FROM customers WHERE id=?", (cursor.lastrowid,)).fetchone())
    except sqlite3.IntegrityError:
        raise HTTPException(409, "Ky email ekziston tashmë")

@app.get("/api/recommendations/{customer_id}")
def get_recommendations(customer_id: int):
    with connect() as db:
        customer = db.execute("SELECT * FROM customers WHERE id=?", (customer_id,)).fetchone()
        if customer is None: raise HTTPException(404, "Klienti nuk u gjet")
        products = db.execute("SELECT p.*, COALESCE(SUM(s.quantity),0) AS sales_count FROM products p LEFT JOIN sales s ON s.product_id=p.id GROUP BY p.id").fetchall()
    return {"customer": customer["name"], "recommendations": recommend_products(customer, products)}

@app.get("/api/campaigns")
def get_campaigns():
    with connect() as db: return [dict(row) for row in db.execute("SELECT * FROM campaigns ORDER BY id DESC")]

@app.post("/api/campaigns", status_code=201)
def add_campaign(item: CampaignIn):
    with connect() as db:
        cursor = db.execute("INSERT INTO campaigns(name,channel,audience,message) VALUES(?,?,?,?)", (item.name.strip(), item.channel, item.audience.strip(), item.message.strip()))
        return dict(db.execute("SELECT * FROM campaigns WHERE id=?", (cursor.lastrowid,)).fetchone())

@app.post("/api/campaigns/generate")
def generate_campaign(payload: dict):
    product = str(payload.get("product", "produktet tona")).strip()[:100]
    audience = str(payload.get("audience", "klientët tanë")).strip()[:150]
    channel = str(payload.get("channel", "Instagram")).strip()[:40]
    if len(product) < 2 or len(audience) < 2: raise HTTPException(422, "Plotëso produktin dhe audiencën")
    templates = {
        "Instagram": f"✨ Zbulo {product}! E përzgjedhur për {audience}. Na shkruaj për më shumë informata dhe përfito nga oferta jonë. #MarketMind #Oferta",
        "Facebook": f"Po kërkon diçka të përshtatshme? {product} mund të jetë zgjedhja e duhur për {audience}. Kontakto ekipin tonë për detaje.",
        "TikTok": f"POV: Gjen {product} që të përshtatet! 🎯 Nëse je pjesë e {audience}, shikoje këtë ofertë. #TikTokFinds",
        "Email": f"Përshëndetje! Kemi një rekomandim për ty: {product}. Kjo ofertë është për {audience}. Na kontakto për detaje dhe disponueshmëri.",
    }
    return {"message": templates.get(channel, templates["Instagram"]), "method": "template_based_copy_assistant", "disclaimer": "Tekst i gjeneruar nga shabllone dhe rregulla; jo model gjuhësor i trajnuar."}

@app.get("/api/sales")
def get_sales():
    with connect() as db:
        return [dict(row) for row in db.execute("SELECT s.*,p.name AS product_name FROM sales s JOIN products p ON p.id=s.product_id ORDER BY s.id DESC LIMIT 100")]

@app.post("/api/sales", status_code=201)
def add_sale(item: SaleIn):
    with connect() as db:
        product = db.execute("SELECT id,price FROM products WHERE id=?", (item.product_id,)).fetchone()
        if product is None: raise HTTPException(404, "Produkti nuk u gjet")
        stock = db.execute("SELECT stock_quantity FROM products WHERE id=?", (item.product_id,)).fetchone()["stock_quantity"]
        if item.quantity > stock: raise HTTPException(409, f"Stok i pamjaftueshëm. Në dispozicion: {stock} njësi.")
        total = round(product["price"] * item.quantity, 2)
        cursor = db.execute("INSERT INTO sales(product_id,quantity,unit_price,total) VALUES(?,?,?,?)", (item.product_id, item.quantity, product["price"], total))
        db.execute("UPDATE products SET stock_quantity=stock_quantity-? WHERE id=?", (item.quantity, item.product_id))
        row = db.execute("SELECT s.*,p.name AS product_name FROM sales s JOIN products p ON p.id=s.product_id WHERE s.id=?", (cursor.lastrowid,)).fetchone()
        return dict(row)
