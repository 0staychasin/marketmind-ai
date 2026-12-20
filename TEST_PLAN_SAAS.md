# MarketMind SaaS verification plan

## Build
- Install dependencies with npm install.
- Run npm run build.
- Run locally with npm run dev after configuring Supabase.

## Auth and onboarding
- Register a new user; verify the confirmation email flow if enabled.
- Sign in, reload the browser, and verify the Supabase session persists.
- Create a business; verify its owner membership row exists.
- Sign out and verify protected workspace content is not shown.
- Test forgot-password email and password update.

## Tenant isolation (two separate test users)
- User A creates Business A and adds a product.
- User B creates Business B.
- Verify User B cannot select, update, delete, or infer User A's products, sales, sale items, stock movements, or business details through the Supabase client/API.
- Verify a user cannot call record_sale or adjust_stock using a business_id they do not belong to.
- Verify business_id cannot be spoofed on product writes due to RLS membership checks.

## POS and inventory
- Create a product with stock 5 and selling price 12.50.
- Record a sale of quantity 2; verify total 25.00, stock 3, one sale item, and one stock movement of -2.
- Attempt to sell quantity 4; verify the RPC rejects it and no sale is created.
- Attempt a negative stock adjustment below zero; verify it is rejected.
- Restock +10; verify stock and movement audit row.

## Analytics and reports
- Record transactions on multiple dates and products.
- Verify revenue is sum of saved transaction totals, units are sum of sale item quantities, and average order value is revenue divided by transaction count.
- Verify product contribution percentages use the selected period's actual revenue.
- Verify gross profit is only displayed when sale item cost snapshots exist.
- Verify CSV exports contain the selected business's rows only.

## Demo data
- On an empty business workspace, click Load sample data.
- Verify five products and sample transactions are created in that business only.
- Verify the demo action is not shown after data exists.
- Clearly identify these records as sample/demo data during an evaluator presentation.

Live integration and tenant-isolation tests still require an actual Supabase project and two test accounts.
