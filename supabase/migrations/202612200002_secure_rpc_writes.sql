-- Correct RPC execution context: trusted database functions perform multi-table writes atomically,
-- while explicitly checking the caller's business membership before bypassing table RLS.
create or replace function public.create_business(p_name text,p_industry text,p_country text,p_currency text)
returns uuid language plpgsql security definer set search_path=public
as $$
declare new_id uuid;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if length(trim(coalesce(p_name,''))) < 2 then raise exception 'Business name is required'; end if;
 insert into public.businesses(name,industry,country,currency)
 values(trim(p_name),coalesce(p_industry,'Other'),trim(coalesce(p_country,'')),coalesce(p_currency,'EUR'))
 returning id into new_id;
 insert into public.business_members(business_id,user_id,role) values(new_id,auth.uid(),'owner');
 return new_id;
end; $$;
grant execute on function public.create_business(text,text,text,text) to authenticated;

create or replace function public.record_sale(p_business_id uuid,p_product_id uuid,p_quantity integer)
returns uuid language plpgsql security definer set search_path=public
as $$
declare p public.products%rowtype; new_sale uuid; new_stock integer; line_total numeric(14,2);
begin
 if auth.uid() is null or not public.is_business_member(p_business_id) then raise exception 'Not authorized'; end if;
 if p_quantity is null or p_quantity <= 0 then raise exception 'Quantity must be positive'; end if;
 select * into p from public.products where id=p_product_id and business_id=p_business_id and active=true for update;
 if not found then raise exception 'Product not found'; end if;
 if p.stock_quantity < p_quantity then raise exception 'Insufficient stock: % available',p.stock_quantity; end if;
 new_stock:=p.stock_quantity-p_quantity; line_total:=round(p.selling_price*p_quantity,2);
 insert into public.sales(business_id,total,created_by) values(p_business_id,line_total,auth.uid()) returning id into new_sale;
 update public.products set stock_quantity=new_stock,updated_at=now() where id=p_product_id and business_id=p_business_id;
 insert into public.sale_items(business_id,sale_id,product_id,product_name,quantity,unit_price,unit_cost,line_total)
 values(p_business_id,new_sale,p_product_id,p.name,p_quantity,p.selling_price,p.cost_price,line_total);
 insert into public.stock_movements(business_id,product_id,movement_type,quantity_change,stock_after,note,sale_id,created_by)
 values(p_business_id,p_product_id,'sale',-p_quantity,new_stock,'Stock deducted by sale',new_sale,auth.uid());
 return new_sale;
end; $$;
grant execute on function public.record_sale(uuid,uuid,integer) to authenticated;

create or replace function public.adjust_stock(p_business_id uuid,p_product_id uuid,p_quantity_change integer,p_note text default '')
returns integer language plpgsql security definer set search_path=public
as $$
declare current_stock integer; resulting_stock integer; kind text;
begin
 if auth.uid() is null or not public.is_business_member(p_business_id) then raise exception 'Not authorized'; end if;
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
