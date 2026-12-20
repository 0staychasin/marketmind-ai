drop policy if exists "owner manages membership" on public.business_members;
-- Membership writes are intentionally performed only through the create_business
-- SECURITY DEFINER RPC. No client-side membership mutation policy is required.
