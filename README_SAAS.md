# MarketMind AI — SaaS platform branch

This branch preserves the original Render/FastAPI demo on `main` and introduces the React + TypeScript + Supabase SaaS implementation.

## Stack
React, TypeScript, Vite, Tailwind CSS, Supabase Auth/PostgreSQL/RLS, Recharts, Lucide.

## Setup
1. Create a Supabase project.
2. Run `supabase/migrations/202612200001_initial_saas.sql` in the Supabase SQL Editor (or with Supabase CLI).
3. Copy `.env.example` to `.env.local` and set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` (publishable/anon key only).
4. Run `npm install`, then `npm run dev`.

Do not expose the Supabase service-role key in browser code.

## Security model
Every business-owned row carries `business_id`; RLS checks membership using the authenticated user. Sales are written through the `record_sale` SQL RPC, which locks the product row, checks available stock, writes a sale and sale item, decrements stock, and writes a stock movement in one transaction. Inventory changes use `adjust_stock`.

## Demo data
A new authenticated user can create a business and add sample catalog items marked as demo data from the app. Demo rows are ordinary records in that user's own business workspace and can be deleted/edited like their own data.

## Deployment
The existing Render service tracks `main`; this branch is intentionally separate and is not deployed to the old public URL. Configure a new Vercel project (Vite build, output `dist`) after Supabase environment variables are ready.

## Current implementation notes
This is the SaaS implementation branch. Supabase project credentials are required to run live authentication and persistence. It is not considered production-ready until the migration is applied and auth, tenant-isolation, POS concurrency, and deployment tests pass against the actual Supabase project.
