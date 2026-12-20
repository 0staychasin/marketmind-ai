-- MarketMind SaaS schema. Run in Supabase SQL Editor or via Supabase CLI.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  created_at timestamptz not null default now()
);
create table if not exists public.businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  industry text not null default 'Other',
  country text not null default '',
  currency text not null default 'EUR',
  logo_url text,
  default_low_stock_threshold integer not null default 5 check(default_low_stock_threshold >= 0),
  created_at timestamptz not null default now()
);
create table if not exists public.business_members (
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'owner' check(role in ('owner','manager','staff')),
  created_at timestamptz not null default now(),
  primary key(business_id,user_id)
);
create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null,
  sku text,
  category text not null default 'Uncategorized',
  description text not null default '',
  selling_price numeric(14,2) not null check(selling_price >= 0),
  cost_price numeric(14,2) check(cost_price is null or cost_price >= 0),
  stock_quantity integer not null default 0 check(stock_quantity >= 0),
  low_stock_threshold integer not null default 5 check(low_stock_threshold >= 0),
  image_url text,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(business_id,sku)
);
create table if not exists public.sales (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  transaction_number bigint generated always as identity,
  total numeric(14,2) not null default 0 check(total >= 0),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);
create table if not exists public.sale_items (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  sale_id uuid not null references public.sales(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete restrict,
  product_name text not null,
  quantity integer not null check(quantity > 0),
  unit_price numeric(14,2) not null check(unit_price >= 0),
  unit_cost numeric(14,2),
  line_total numeric(14,2) not null check(line_total >= 0)
);
create table if not exists public.stock_movements (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete restrict,
  movement_type text not null check(movement_type in ('sale','restock','adjustment')),
  quantity_change integer not null,
  stock_after integer not null check(stock_after >= 0),
  note text not null default '',
  sale_id uuid references public.sales(id) on delete set null,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);
create index if not exists products_business_idx on public.products(business_id);
create index if not exists products_business_category_idx on public.products(business_id,category);
create index if not exists sales_business_date_idx on public.sales(business_id,created_at desc);
create index if not exists sale_items_business_product_idx on public.sale_items(business_id,product_id);
create index if not exists stock_movements_business_date_idx on public.stock_movements(business_id,created_at desc);

create or replace function public.is_business_member(target_business uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.business_members m where m.business_id=target_business and m.user_id=auth.uid()) $$;
revoke all on function public.is_business_member(uuid) from public;
grant execute on function public.is_business_member(uuid) to authenticated;

alter table public.profiles enable row level security;
alter table public.businesses enable row level security;
alter table public.business_members enable row level security;
alter table public.products enable row level security;
alter table public.sales enable row level security;
alter table public.sale_items enable row level security;
alter table public.stock_movements enable row level security;

create policy "profile self read" on public.profiles for select to authenticated using(id=auth.uid());
create policy "profile self insert" on public.profiles for insert to authenticated with check(id=auth.uid());
create policy "profile self update" on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
create policy "members read own businesses" on public.businesses for select to authenticated using(public.is_business_member(id));
create policy "owners update business" on public.businesses for update to authenticated using(exists(select 1 from public.business_members m where m.business_id=id and m.user_id=auth.uid() and m.role='owner')) with check(public.is_business_member(id));
create policy "creator creates business membership" on public.business_members for insert to authenticated with check(user_id=auth.uid() and role='owner');
create policy "members read membership" on public.business_members for select to authenticated using(public.is_business_member(business_id));
create policy "owner manages membership" on public.business_members for delete to authenticated using(exists(select 1 from public.business_members m where m.business_id=business_id and m.user_id=auth.uid() and m.role='owner' and m.user_id<>user_id));
create policy "member reads products" on public.products for select to authenticated using(public.is_business_member(business_id));
create policy "member inserts products" on public.products for insert to authenticated with check(public.is_business_member(business_id));
create policy "member updates products" on public.products for update to authenticated using(public.is_business_member(business_id)) with check(public.is_business_member(business_id));
create policy "member deletes products" on public.products for delete to authenticated using(public.is_business_member(business_id));
create policy "member reads sales" on public.sales for select to authenticated using(public.is_business_member(business_id));
create policy "member reads sale items" on public.sale_items for select to authenticated using(public.is_business_member(business_id));
create policy "member reads stock movements" on public.stock_movements for select to authenticated using(public.is_business_member(business_id));
create policy "member creates stock movements" on public.stock_movements for insert to authenticated with check(public.is_business_member(business_id));

-- Create a business and owner membership atomically after signup/onboarding.
create or replace function public.create_business(p_name text,p_industry text,p_country text,p_currency text)
returns uuid language plpgsql security invoker set search_path=public
as $$
declare new_id uuid;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 insert into public.businesses(name,industry,country,currency) values(trim(p_name),p_industry,trim(p_country),p_currency) returning id into new_id;
 insert into public.business_members(business_id,user_id,role) values(new_id,auth.uid(),'owner');
 return new_id;
end; $$;
grant execute on function public.create_business(text,text,text,text) to authenticated;

-- Atomic POS transaction: stock is decremented only when sufficient stock exists.
create or replace function public.record_sale(p_business_id uuid,p_product_id uuid,p_quantity integer)
returns uuid language plpgsql security invoker set search_path=public
as $$
declare p public.products%rowtype; new_sale uuid; new_stock integer; line_total numeric(14,2);
begin
 if not public.is_business_member(p_business_id) then raise exception 'Not authorized'; end if;
 if p_quantity is null or p_quantity <= 0 then raise exception 'Quantity must be positive'; end if;
 select * into p from public.products where id=p_product_id and business_id=p_business_id and active=true for update;
 if not found then raise exception 'Product not found'; end if;
 if p.stock_quantity < p_quantity then raise exception 'Insufficient stock: % available',p.stock_quantity; end if;
 new_stock := p.stock_quantity-p_quantity;
 line_total := round(p.selling_price*p_quantity,2);
 insert into public.sales(business_id,total,created_by) values(p_business_id,line_total,auth.uid()) returning id into new_sale;
 update public.products set stock_quantity=new_stock,updated_at=now() where id=p_product_id and business_id=p_business_id;
 insert into public.sale_items(business_id,sale_id,product_id,product_name,quantity,unit_price,unit_cost,line_total)
 values(p_business_id,new_sale,p_product_id,p.name,p_quantity,p.selling_price,p.cost_price,line_total);
 insert into public.stock_movements(business_id,product_id,movement_type,quantity_change,stock_after,note,sale_id,created_by)
 values(p_business_id,p_product_id,'sale',-p_quantity,new_stock,'Stock deducted by sale',new_sale,auth.uid());
 return new_sale;
end; $$;
grant execute on function public.record_sale(uuid,uuid,integer) to authenticated;

-- Restock and manual adjustment both create an audit movement.
create or replace function public.adjust_stock(p_business_id uuid,p_product_id uuid,p_quantity_change integer,p_note text default '')
returns integer language plpgsql security invoker set search_path=public
as $$
declare current_stock integer; resulting_stock integer; kind text;
begin
 if not public.is_business_member(p_business_id) then raise exception 'Not authorized'; end if;
 if p_quantity_change=0 then raise exception 'Quantity change cannot be zero'; end if;
 select stock_quantity into current_stock from public.products where id=p_product_id and business_id=p_business_id for update;
 if not found then raise exception 'Product not found'; end if;
 resulting_stock:=current_stock+p_quantity_change;
 if resulting_stock<0 then raise exception 'Stock cannot become negative'; end if;
 update public.products set stock_quantity=resulting_stock,updated_at=now() where id=p_product_id and business_id=p_business_id;
 kind:=case when p_quantity_change>0 then 'restock' else 'adjustment' end;
 insert into public.stock_movements(business_id,product_id,movement_type,quantity_change,stock_after,note,created_by)
 values(p_business_id,p_product_id,kind,p_quantity_change,resulting_stock,coalesce(p_note,''),auth.uid());
 return resulting_stock;
end; $$;
grant execute on function public.adjust_stock(uuid,uuid,integer,text) to authenticated;

-- Profile is provisioned for each new auth user.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path=public
as $$ begin insert into public.profiles(id,full_name) values(new.id,coalesce(new.raw_user_meta_data->>'full_name','')); return new; end; $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();
