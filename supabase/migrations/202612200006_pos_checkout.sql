-- MarketMind: multi-item POS checkout with atomic stock and payment handling.
alter table public.sales
  add column if not exists subtotal numeric(14,2) not null default 0,
  add column if not exists discount_pct numeric(5,2) not null default 0,
  add column if not exists cost_total numeric(14,2) not null default 0,
  add column if not exists payment_method text not null default 'cash',
  add column if not exists amount_paid numeric(14,2) not null default 0,
  add column if not exists change_given numeric(14,2) not null default 0,
  add column if not exists status text not null default 'completed';

update public.sales s
set subtotal = s.total,
    amount_paid = s.total,
    cost_total = coalesce((
      select round(sum(coalesce(i.unit_cost, 0) * i.quantity), 2)
      from public.sale_items i
      where i.sale_id = s.id and i.business_id = s.business_id
    ), 0)
where s.subtotal = 0 and s.total > 0;

alter table public.sales
  drop constraint if exists sales_discount_pct_check,
  drop constraint if exists sales_payment_method_check,
  drop constraint if exists sales_status_check,
  drop constraint if exists sales_amount_paid_check,
  drop constraint if exists sales_change_given_check;

alter table public.sales
  add constraint sales_discount_pct_check check (discount_pct >= 0 and discount_pct <= 100),
  add constraint sales_payment_method_check check (payment_method in ('cash', 'card')),
  add constraint sales_status_check check (status in ('completed', 'voided')),
  add constraint sales_amount_paid_check check (amount_paid >= 0),
  add constraint sales_change_given_check check (change_given >= 0);

create index if not exists sales_business_created_status_idx
  on public.sales (business_id, created_at desc, status);

create or replace function public.create_sale(
  p_business_id uuid,
  p_items jsonb,
  p_discount_pct numeric default 0,
  p_payment_method text default 'cash',
  p_amount_paid numeric default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_requested_count integer := 0;
  v_found_count integer := 0;
  v_subtotal numeric(14,2) := 0;
  v_cost_total numeric(14,2) := 0;
  v_discount_pct numeric(5,2);
  v_discount_amount numeric(14,2);
  v_total numeric(14,2);
  v_paid numeric(14,2);
  v_change numeric(14,2) := 0;
  v_sale_id uuid;
  v_sale_number bigint;
  v_created_at timestamptz;
  v_line record;
  v_new_stock integer;
begin
  if auth.uid() is null then
    raise exception 'Duhet të kyçesh për të regjistruar shitje.';
  end if;
  if not public.is_business_member(p_business_id) then
    raise exception 'Nuk ke qasje në këtë biznes.';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'Shporta është bosh.';
  end if;
  if p_discount_pct is null or p_discount_pct < 0 or p_discount_pct > 100 then
    raise exception 'Zbritja duhet të jetë nga 0%% deri në 100%%.';
  end if;
  if p_payment_method not in ('cash', 'card') then
    raise exception 'Mënyra e pagesës nuk është valide.';
  end if;
  if exists (
    select 1
    from jsonb_to_recordset(p_items) as x(product_id uuid, quantity integer)
    where x.product_id is null or x.quantity is null or x.quantity <= 0
  ) then
    raise exception 'Produkti ose sasia në shportë nuk është valide.';
  end if;

  select count(*) into v_requested_count
  from (
    select x.product_id
    from jsonb_to_recordset(p_items) as x(product_id uuid, quantity integer)
    group by x.product_id
  ) requested;

  -- Lock product rows in a deterministic order to prevent concurrent overselling.
  perform p.id
  from public.products p
  join (
    select x.product_id, sum(x.quantity)::integer as quantity
    from jsonb_to_recordset(p_items) as x(product_id uuid, quantity integer)
    group by x.product_id
  ) requested on requested.product_id = p.id
  where p.business_id = p_business_id and p.active = true
  order by p.id
  for update of p;

  for v_line in
    select p.id as product_id, p.name, p.selling_price, p.cost_price,
           p.stock_quantity, sum(x.quantity)::integer as quantity
    from public.products p
    join jsonb_to_recordset(p_items) as x(product_id uuid, quantity integer)
      on x.product_id = p.id
    where p.business_id = p_business_id and p.active = true
    group by p.id, p.name, p.selling_price, p.cost_price, p.stock_quantity
    order by p.id
  loop
    v_found_count := v_found_count + 1;
    if v_line.stock_quantity < v_line.quantity then
      raise exception 'Stoku nuk mjafton për "%". Në dispozicion: %, kërkuar: %.',
        v_line.name, v_line.stock_quantity, v_line.quantity;
    end if;
    v_subtotal := v_subtotal + round(v_line.selling_price * v_line.quantity, 2);
    v_cost_total := v_cost_total + round(coalesce(v_line.cost_price, 0) * v_line.quantity, 2);
  end loop;

  if v_found_count <> v_requested_count then
    raise exception 'Një ose më shumë produkte nuk ekzistojnë ose nuk janë aktive në këtë biznes.';
  end if;

  v_discount_pct := round(p_discount_pct, 2);
  v_subtotal := round(v_subtotal, 2);
  v_cost_total := round(v_cost_total, 2);
  v_discount_amount := round(v_subtotal * v_discount_pct / 100, 2);
  v_total := round(v_subtotal - v_discount_amount, 2);

  if p_payment_method = 'cash' then
    if p_amount_paid is null or p_amount_paid < 0 then
      raise exception 'Shëno shumën e pranuar në para të gatshme.';
    end if;
    v_paid := round(p_amount_paid, 2);
    if v_paid < v_total then
      raise exception 'Pagesa nuk mjafton. Mungojnë %.',
        to_char(v_total - v_paid, 'FM999999990.00');
    end if;
    v_change := round(v_paid - v_total, 2);
  else
    v_paid := v_total;
    v_change := 0;
  end if;

  insert into public.sales (
    business_id, subtotal, discount_pct, total, cost_total,
    payment_method, amount_paid, change_given, status, created_by
  )
  values (
    p_business_id, v_subtotal, v_discount_pct, v_total, v_cost_total,
    p_payment_method, v_paid, v_change, 'completed', auth.uid()
  )
  returning id, transaction_number, created_at
  into v_sale_id, v_sale_number, v_created_at;

  for v_line in
    select p.id as product_id, p.name, p.selling_price, p.cost_price,
           p.stock_quantity, sum(x.quantity)::integer as quantity
    from public.products p
    join jsonb_to_recordset(p_items) as x(product_id uuid, quantity integer)
      on x.product_id = p.id
    where p.business_id = p_business_id and p.active = true
    group by p.id, p.name, p.selling_price, p.cost_price, p.stock_quantity
    order by p.id
  loop
    v_new_stock := v_line.stock_quantity - v_line.quantity;
    insert into public.sale_items (
      business_id, sale_id, product_id, product_name,
      quantity, unit_price, unit_cost, line_total
    )
    values (
      p_business_id, v_sale_id, v_line.product_id, v_line.name,
      v_line.quantity, v_line.selling_price, v_line.cost_price,
      round(v_line.selling_price * v_line.quantity, 2)
    );
    update public.products
    set stock_quantity = v_new_stock, updated_at = now()
    where id = v_line.product_id and business_id = p_business_id;
    insert into public.stock_movements (
      business_id, product_id, movement_type, quantity_change,
      stock_after, note, sale_id, created_by
    )
    values (
      p_business_id, v_line.product_id, 'sale', -v_line.quantity,
      v_new_stock, 'Shitje POS #' || v_sale_number, v_sale_id, auth.uid()
    );
  end loop;

  return jsonb_build_object(
    'sale_id', v_sale_id,
    'transaction_number', v_sale_number,
    'created_at', v_created_at,
    'subtotal', v_subtotal,
    'discount_pct', v_discount_pct,
    'discount_amount', v_discount_amount,
    'total', v_total,
    'cost_total', v_cost_total,
    'payment_method', p_payment_method,
    'amount_paid', v_paid,
    'change_given', v_change
  );
end;
$$;

revoke all on function public.create_sale(uuid, jsonb, numeric, text, numeric) from public, anon;
grant execute on function public.create_sale(uuid, jsonb, numeric, text, numeric) to authenticated;
