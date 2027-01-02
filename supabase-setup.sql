create table if not exists public.editor_users (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.products (
  id text primary key,
  name text not null,
  barcode text not null default '',
  category text not null default 'عام',
  supplier text not null default 'عام',
  unit text not null default 'قطعة',
  cost numeric(12, 2) not null default 0,
  retail_price numeric(12, 2) not null default 0,
  wholesale_price numeric(12, 2) not null default 0,
  description text not null default '',
  images jsonb not null default '[]'::jsonb,
  visible boolean not null default true,
  updated_at timestamptz not null default now()
);

create or replace view public.store_catalog as
select id, name, category, unit, retail_price, description, images
from public.products
where visible;

alter table public.editor_users enable row level security;
alter table public.products enable row level security;

create or replace function public.is_store_editor()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.editor_users
    where user_id = (select auth.uid())
  );
$$;

revoke all on function public.is_store_editor() from public, anon;
grant execute on function public.is_store_editor() to authenticated;

drop policy if exists "Editors can read their own editor membership" on public.editor_users;
create policy "Editors can read their own editor membership"
  on public.editor_users for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Anyone can read visible products" on public.products;
drop policy if exists "Editors can manage products" on public.products;

revoke all on public.editor_users from public, anon, authenticated;
grant select on public.editor_users to authenticated;

revoke all on public.products from public, anon, authenticated;
revoke all on public.store_catalog from public;
grant select on public.store_catalog to anon, authenticated;

create or replace function public.get_editor_products()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not (select public.is_store_editor()) then
    raise exception 'Editor access required' using errcode = '42501';
  end if;

  return coalesce(
    (select jsonb_agg(to_jsonb(p)) from public.products as p),
    '[]'::jsonb
  );
end;
$$;

create or replace function public.save_editor_products(p_products jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not (select public.is_store_editor()) then
    raise exception 'Editor access required' using errcode = '42501';
  end if;
  if jsonb_typeof(p_products) is distinct from 'array' then
    raise exception 'Products must be a JSON array' using errcode = '22023';
  end if;

  insert into public.products (
    id, name, barcode, category, supplier, unit, cost,
    retail_price, wholesale_price, description, images, visible, updated_at
  )
  select
    x.id, x.name, coalesce(x.barcode, ''), coalesce(x.category, 'عام'),
    coalesce(x.supplier, 'عام'), coalesce(x.unit, 'قطعة'),
    coalesce(x.cost, 0), coalesce(x.retail_price, 0),
    coalesce(x.wholesale_price, 0), coalesce(x.description, ''),
    coalesce(x.images, '[]'::jsonb), coalesce(x.visible, true), now()
  from jsonb_to_recordset(p_products) as x(
    id text, name text, barcode text, category text, supplier text,
    unit text, cost numeric, retail_price numeric, wholesale_price numeric,
    description text, images jsonb, visible boolean
  )
  on conflict (id) do update set
    name = excluded.name,
    barcode = excluded.barcode,
    category = excluded.category,
    supplier = excluded.supplier,
    unit = excluded.unit,
    cost = excluded.cost,
    retail_price = excluded.retail_price,
    wholesale_price = excluded.wholesale_price,
    description = excluded.description,
    images = excluded.images,
    visible = excluded.visible,
    updated_at = now();
end;
$$;

create or replace function public.delete_editor_product(p_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not (select public.is_store_editor()) then
    raise exception 'Editor access required' using errcode = '42501';
  end if;
  delete from public.products where id = p_id;
end;
$$;

revoke all on function public.get_editor_products() from public, anon;
revoke all on function public.save_editor_products(jsonb) from public, anon;
revoke all on function public.delete_editor_product(text) from public, anon;
grant execute on function public.get_editor_products() to authenticated;
grant execute on function public.save_editor_products(jsonb) to authenticated;
grant execute on function public.delete_editor_product(text) to authenticated;

-- Create the editor account in Supabase Authentication first, then add its user UUID:
-- insert into public.editor_users (user_id)
-- select id from auth.users where email = 'editor@example.com'
-- on conflict (user_id) do nothing;
