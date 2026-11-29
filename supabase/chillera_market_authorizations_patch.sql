-- Authorization evidence for resellers and distributors.
create table if not exists public.market_b2b_product_authorizations (
 id uuid primary key default gen_random_uuid(),
 product_id uuid not null references public.market_b2b_products(id) on delete cascade,
 seller_company_id uuid not null references public.market_companies(id) on delete cascade,
 authorization_type text not null,
 document_path text,
 valid_until date,
 verification_status text not null default 'pending' check (verification_status in ('pending','verified','rejected','expired')),
 verified_at timestamptz,
 verified_by uuid references auth.users(id),
 created_at timestamptz not null default now(),
 unique(product_id,seller_company_id)
);
create index if not exists market_product_authorizations_seller_idx
 on public.market_b2b_product_authorizations(seller_company_id,verification_status);
alter table public.market_b2b_product_authorizations enable row level security;
drop policy if exists market_product_authorizations_member_read on public.market_b2b_product_authorizations;
create policy market_product_authorizations_member_read on public.market_b2b_product_authorizations for select to authenticated
using(exists(select 1 from public.market_company_members m where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active'));
revoke all on public.market_b2b_product_authorizations from anon,authenticated;
grant select on public.market_b2b_product_authorizations to authenticated;

-- An offer must reference an active product owned by the seller or a product
-- for which the seller has a separately verified distribution authorization.
drop policy if exists market_offers_seller_insert on public.market_b2b_offers;
create policy market_offers_seller_insert on public.market_b2b_offers for insert to authenticated
with check(
 exists(select 1 from public.market_company_members m join public.market_companies c on c.id=m.company_id
  where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active'
   and m.member_role in ('owner','manager','sales_rep') and c.verification_status='verified'
   and c.company_type in ('producer','wholesaler','distributor'))
 and exists(select 1 from public.market_b2b_products p where p.id=product_id and p.product_status='active'
  and (p.owner_company_id=seller_company_id or exists(select 1 from public.market_b2b_product_authorizations a
    where a.product_id=p.id and a.seller_company_id=seller_company_id and a.verification_status='verified'
    and (a.valid_until is null or a.valid_until>=current_date))))
 and (offer_status<>'published' or exists(select 1 from public.market_company_licenses l
  where l.company_id=seller_company_id and l.verification_status='verified'
  and (l.valid_until is null or l.valid_until>=current_date)))
);
drop policy if exists market_offers_seller_update on public.market_b2b_offers;
create policy market_offers_seller_update on public.market_b2b_offers for update to authenticated
using(exists(select 1 from public.market_company_members m where m.company_id=seller_company_id
 and m.user_id=(select auth.uid()) and m.member_status='active' and m.member_role in ('owner','manager','sales_rep')))
with check(
 exists(select 1 from public.market_company_members m join public.market_companies c on c.id=m.company_id
  where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active'
   and m.member_role in ('owner','manager','sales_rep') and c.verification_status='verified')
 and exists(select 1 from public.market_b2b_products p where p.id=product_id and p.product_status='active'
  and (p.owner_company_id=seller_company_id or exists(select 1 from public.market_b2b_product_authorizations a
    where a.product_id=p.id and a.seller_company_id=seller_company_id and a.verification_status='verified'
    and (a.valid_until is null or a.valid_until>=current_date))))
 and (offer_status<>'published' or exists(select 1 from public.market_company_licenses l
  where l.company_id=seller_company_id and l.verification_status='verified'
  and (l.valid_until is null or l.valid_until>=current_date)))
);
