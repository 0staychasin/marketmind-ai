# MarketMind AI — Udhëzues për prezantim

## 1. Përshkrimi i projektit

MarketMind AI është një prototip web për një biznes të vogël që shet produkte. Ai e vendos katalogun, stokun, shitjet dhe treguesit e performancës në një panel të vetëm. Qëllimi i demonstrimit është të tregojë si të dhënat e zakonshme të biznesit mund të kthehen në informata të kuptueshme për vendimmarrje.

**Stack-u teknik**
- Frontend: HTML, CSS dhe JavaScript.
- Backend: Python me FastAPI.
- Databaza: SQLite.
- API dokumentohet automatikisht te `/docs`; kontrolli i shëndetit te `/api/health`.

## 2. Të dhënat e demonstrimit

Workspace-i quhet **Demo Company**. Produktet, klientët dhe transaksionet janë të dhëna sintetike/testuese, jo shitje të një biznesi real. Janë krijuar që profesori të mund të provojë funksionet pa përdorur të dhëna personale ose financiare reale.

Katalogu fillestar përmban:
| Produkti | Kategoria | Çmimi | Stoku fillestar |
|---|---|---:|---:|
| Kufje Wireless Pro | Elektronikë | €49.99 | 18 |
| Orë Smart Fit | Elektronikë | €79.90 | 4 |
| Çantë Urban | Aksesorë | €34.50 | 26 |
| Atlete Sport | Veshje | €59.00 | 8 |
| Llambë Smart Home | Shtëpi | €25.00 | 3 |
| Bluze Basic | Veshje | €19.99 | 42 |

Për grafikun mujor, aplikacioni shton një histori sintetike transaksionesh përgjatë 12 muajve të fundit. Kjo e bën të mundur demonstrimin e trendit dhe krahasimit mujor edhe kur nuk ka histori reale shitjesh. Seed-i ekzekutohet vetëm një herë për databazë përmes shenjuesit `demo_sales_history_v1`; nuk duhet të shtojë kopje të njëjta në çdo rinisje.

## 3. Demonstrimi praktik (5–7 minuta)

### Hapi 1 — Hape Overview
Trego kartat kryesore:
- Total revenue: shuma e vlerës së transaksioneve të regjistruara.
- Units sold: numri i njësive të shitura.
- Products: numri i produkteve në katalog.
- Low stock alerts: produktet me 5 ose më pak njësi në stok.

Thuaj: “Këto shifra mblidhen nga databaza. Paneli nuk i shkruan manualisht; ato përditësohen kur regjistrohet një shitje.”

### Hapi 2 — Shpjego trendin mujor
Zgjidh periudhën 12 muaj dhe ndërro metrikën Revenue / Units sold.

Thuaj: “Backend-i i grupon transaksionet sipas muajit. Për secilin muaj llogarit sasinë e shitur dhe shumën e shitjeve. Muajt pa transaksione paraqiten me zero.”

Shënim: grafiku fillestar përdor të dhëna sintetike demonstrimi. Mos i paraqit si rezultate reale të një kompanie.

### Hapi 3 — Regjistro një shitje
Te Sales & revenue:
1. Zgjidh “Kufje Wireless Pro”.
2. Vendos sasinë 3.
3. Kliko Record sale.

Llogaritja: **3 × €49.99 = €149.97**. Backend-i e ruan transaksionin dhe e ul stokun nga 18 në 15 njësi. Kthehu te Overview dhe trego se të ardhurat, njësitë e shitura dhe aktiviteti i fundit rifreskohen.

### Hapi 4 — Demonstro kontrollin e stokut
Provo të regjistrosh më shumë njësi se sa ka në dispozicion, p.sh. 100 njësi të Kufjeve Wireless Pro pas shitjes së mësipërme.

Pritet: sistemi e refuzon transaksionin me gabimin “Stok i pamjaftueshëm” dhe nuk e regjistron shitjen. Kjo demonstron një rregull biznesi që mbron saktësinë e stokut.

### Hapi 5 — Trego alarmin e stokut
Në katalog, “Orë Smart Fit” ka 4 njësi dhe “Llambë Smart Home” ka 3 njësi. Të dyja shfaqen si stok i ulët sepse pragu aktual është 5 njësi ose më pak.

Thuaj: “Ky alarm e ndihmon pronarin të vërejë produktet që mund të kërkojnë furnizim.”

### Hapi 6 — Shpjego rekomandimet (nëse profesori pyet)
Rekomanduesi krahason interesat e profilit me etiketat e produkteve. Përputhja e etiketave është faktori kryesor; popullariteti i shitjeve është faktor dytësor.

Formula aktuale:
`score = (numri i interesave që përputhen / numri i interesave të klientit) × 0.85 + min(shitjet e produktit, 100) / 1000`

Ky është algoritëm i thjeshtë, i shpjegueshëm content-based. **Nuk është model machine learning i trajnuar dhe nuk përdor LLM.** Gjenerimi i tekstit të fushatës, nëse demonstrohet, përdor shabllone/rregulla.

## 4. Pyetje që profesori mund t’i bëjë

**Çfarë problemi zgjidh?**  
Informacioni i produkteve, stokut dhe shitjeve shpesh mbahet në vende të ndryshme. Prototipi i mbledh në një panel dhe e bën më të lehtë kontrollin e performancës.

**Si llogaritet të ardhura nga shitja?**  
Çmimi aktual i produktit shumëzohet me sasinë e shitur. Për shembull, 3 × €49.99 = €149.97.

**Si ruhet konsistenca e stokut?**  
Para regjistrimit, backend-i kontrollon stokun. Nëse sasia e kërkuar është më e madhe se stoku, kërkesa refuzohet. Nëse është e vlefshme, ruhet shitja dhe zbritet stoku.

**A është fitimi neto?**  
Jo. Versioni aktual llogarit të ardhurat nga shitjet, jo fitimin. Për fitim duhen edhe kostoja e blerjes së produktit dhe shpenzime të tjera.

**A janë këto shitje reale?**  
Jo. Janë të dhëna sintetike demonstrimi për të testuar funksionet dhe për të shfaqur trendin mujor.

**A është sistemi gati për përdorim komercial?**  
Jo ende. Ky është prototip demonstrues: aktualisht nuk ka autentikim dhe ndarje të sigurt të të dhënave sipas bizneseve. Për prodhim duhen autentikim, autorizim, PostgreSQL me ruajtje të qëndrueshme, backup, auditim dhe teste sigurie.

## 5. Kufizime të rëndësishme për t’u thënë saktë

- Shifrat e demo-s janë sintetike dhe nuk janë prova të performancës së një biznesi real.
- “Revenue” është vlera bruto e transaksioneve të regjistruara; nuk është fitim.
- Rekomandimet janë content-based me rregulla të qarta, jo AI e trajnuar.
- Teksti i fushatës gjenerohet nga shabllone.
- Aplikacioni aktual është prototip pa login dhe pa multi-tenant isolation.
- SQLite në hosting mund të mos jetë ruajtje e qëndrueshme nëse instanca rindërtohet ose riniset.

## 6. Fjalimi i shkurtër hyrës

“MarketMind AI është një prototip për menaxhimin dhe analizën e një biznesi të vogël. Ai lidh katalogun e produkteve, stokun dhe transaksionet me një panel që tregon të ardhurat, njësitë e shitura, produktet më të shitura dhe alarmet e stokut. Në këtë prezantim përdor të dhëna sintetike, që të demonstroj rrjedhën e punës pa ekspozuar të dhëna reale. Pjesa inteligjente është aktualisht një rekomandues i shpjegueshëm me përputhje etiketash; është prototip që mund të zgjerohet me autentikim, databazë të qëndrueshme dhe modele të trajnuara në një fazë të ardhshme.”
