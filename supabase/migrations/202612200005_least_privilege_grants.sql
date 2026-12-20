-- MarketMind AI: least-privilege database grants and internal function hardening.
-- RLS remains the row-level boundary; SQL grants additionally prevent table-wide operations.

revoke all privileges on table public.profiles from anon, authenticated;
revoke all privileges on table public.businesses from anon, authenticated;
revoke all privileges on table public.business_members from anon, authenticated;
revoke all privileges on table public.products from anon, authenticated;
revoke all privileges on table public.sales from anon, authenticated;
revoke all privileges on table public.sale_items from anon, authenticated;
revoke all privileges on table public.stock_movements from anon, authenticated;

grant select, insert, update on table public.profiles to authenticated;
grant select, update on table public.businesses to authenticated;
grant select on table public.business_members to authenticated;
grant select, insert, update, delete on table public.products to authenticated;
grant select on table public.sales to authenticated;
grant select on table public.sale_items to authenticated;
grant select on table public.stock_movements to authenticated;

-- Keep trusted RPCs available to signed-in users only.
revoke all on function public.is_business_member(uuid) from public, anon;
grant execute on function public.is_business_member(uuid) to authenticated;

revoke all on function public.create_business(text,text,text,text) from public, anon;
grant execute on function public.create_business(text,text,text,text) to authenticated;

revoke all on function public.record_sale(uuid,uuid,integer) from public, anon;
grant execute on function public.record_sale(uuid,uuid,integer) to authenticated;

revoke all on function public.adjust_stock(uuid,uuid,integer,text) from public, anon;
grant execute on function public.adjust_stock(uuid,uuid,integer,text) to authenticated;

-- Trigger-only helpers and platform event triggers are not API endpoints.
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.rls_auto_enable() from public, anon, authenticated;

-- Avoid per-row re-evaluation of auth.uid() in the basic profile and owner policies.
drop policy if exists "profile self read" on public.profiles;
create policy "profile self read" on public.profiles
  for select to authenticated using (id = (select auth.uid()));

drop policy if exists "profile self insert" on public.profiles;
create policy "profile self insert" on public.profiles
  for insert to authenticated with check (id = (select auth.uid()));

drop policy if exists "profile self update" on public.profiles;
create policy "profile self update" on public.profiles
  for update to authenticated using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

drop policy if exists "owners update business" on public.businesses;
create policy "owners update business" on public.businesses
  for update to authenticated
  using (exists (
    select 1 from public.business_members m
    where m.business_id = businesses.id
      and m.user_id = (select auth.uid())
      and m.role = 'owner'
  ))
  with check (public.is_business_member(businesses.id));
