# MarketMind AI — Version 2.0

Projekt demonstrues për temën **AI në marketingun digjital dhe rekomandimin e produkteve**.

- Panel me statistika, katalog produktesh, klientë, shitje dhe fushata.
- Rekomandues content-based: krahason interesat me etiketat dhe përdor popullaritetin si faktor dytësor. Nuk është model ML i trajnuar.
- Gjenerimi i tekstit të fushatës përdor shabllone/rregulla, jo LLM.
- Backend: Python/FastAPI, SQLite, Pydantic. Frontend: HTML/CSS/JavaScript.
- API docs: /docs; health: /api/health.

Udhëzuesi për prezantimin para profesorit: `PRESENTATION_GUIDE_SQ.md`. Përfshin skenarin 5–7 minuta, shembuj llogaritjesh, pyetje/përgjigje dhe kufizimet e prototipit.\n\nLokalisht: `pip install -r requirements.txt`, pastaj `uvicorn app.main:app --reload`.

Render build: `pip install -r requirements.txt`
Render start: `uvicorn app.main:app --host 0.0.0.0 --port $PORT`

**Kufizime:** pa autentikim; SQLite në disk të përkohshëm mund të humbasë të dhënat gjatë rindërtimit/rinisjes. Për biznes real duhen PostgreSQL, autentikim, backup dhe auditim sigurie. Të dhënat fillestare janë shembull.
