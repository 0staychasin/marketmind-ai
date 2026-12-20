-- Security hardening for MarketMind AI.
-- Membership creation must only happen through the SECURITY DEFINER
-- create_business() RPC; otherwise any signed-in user could self-assign
-- as owner of a business by inserting a business_members row.
drop policy if exists "creator creates business membership" on public.business_members;

-- Stock movements are audit records. Clients must not forge them directly;
-- record_sale() and adjust_stock() write them atomically after membership checks.
drop policy if exists "member creates stock movements" on public.stock_movements;

-- Ensure the trusted RPCs are the only client-facing write path for these records.
revoke insert, update, delete on public.business_members from anon, authenticated;
revoke insert, update, delete on public.sales from anon, authenticated;
revoke insert, update, delete on public.sale_items from anon, authenticated;
revoke insert, update, delete on public.stock_movements from anon, authenticated;

grant select on public.business_members to authenticated;
grant select on public.sales to authenticated;
grant select on public.sale_items to authenticated;
grant select on public.stock_movements to authenticated;
