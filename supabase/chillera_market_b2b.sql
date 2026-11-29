-- Chillera Market B2B foundation
-- Private company data and commercial terms are accessible only to authenticated,
-- explicitly provisioned company members. Applications are reviewed manually.

create table if not exists public.market_companies (
 id uuid primary key default gen_random_uuid(),
 legal_name text not null, display_name text not null,
 company_type text not null check (company_type in ('pharmacy','producer','wholesaler','distributor','logistics')),
 nip text, krs text, country_code char(2) not null default 'PL',
 registered_address text, city text, contact_email text, contact_phone text,
 verification_status text not null default 'pending' check (verification_status in ('pending','verified','rejected','suspended')),
 verified_at timestamptz, verified_by uuid references auth.users(id),
 created_by uuid references auth.users(id), created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create unique index if not exists market_companies_nip_unique on public.market_companies(nip) where nip is not null and nip <> '';

create table if not exists public.market_company_members (
 id uuid primary key default gen_random_uuid(),
 company_id uuid not null references public.market_companies(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 member_role text not null check (member_role in ('owner','manager','sales_rep','pharmacist','buyer','logistics')),
 member_status text not null default 'active' check (member_status in ('pending','active','revoked')),
 created_at timestamptz not null default now(), unique(company_id,user_id)
);
create table if not exists public.market_company_licenses (
 id uuid primary key default gen_random_uuid(),
 company_id uuid not null references public.market_companies(id) on delete cascade,
 license_type text not null, license_number text not null, issuing_authority text,
 valid_from date, valid_until date, document_path text,
 verification_status text not null default 'pending' check (verification_status in ('pending','verified','rejected','expired')),
 verified_at timestamptz, verified_by uuid references auth.users(id), created_at timestamptz not null default now(),
 unique(company_id,license_type,license_number)
);
create table if not exists public.market_b2b_products (
 id uuid primary key default gen_random_uuid(),
 owner_company_id uuid not null references public.market_companies(id),
 product_name text not null, brand_name text, strain_name text,
 product_form text not null default 'dried_flower',
 thc_percent numeric(5,2), cbd_percent numeric(5,2), regulatory_reference text,
 product_status text not null default 'draft' check (product_status in ('draft','active','withdrawn')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.market_b2b_offers (
 id uuid primary key default gen_random_uuid(),
 seller_company_id uuid not null references public.market_companies(id),
 product_id uuid not null references public.market_b2b_products(id),
 seller_display_name text, batch_reference text,
 available_grams numeric(12,2) not null check (available_grams >= 0),
 minimum_order_grams numeric(12,2) not null default 1 check (minimum_order_grams > 0),
 price_pln_per_gram numeric(12,2) check (price_pln_per_gram >= 0),
 offer_status text not null default 'draft' check (offer_status in ('draft','published','paused','closed')),
 batch_coa_path text, valid_until date, last_confirmed_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.market_trade_inquiries (
 id uuid primary key default gen_random_uuid(),
 offer_id uuid not null references public.market_b2b_offers(id),
 buyer_company_id uuid not null references public.market_companies(id),
 seller_company_id uuid not null references public.market_companies(id),
 requested_grams numeric(12,2) not null check (requested_grams > 0),
 message text,
 inquiry_status text not null default 'new' check (inquiry_status in ('new','responded','negotiating','accepted','declined','cancelled','closed')),
 created_by uuid references auth.users(id), created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(), check (buyer_company_id <> seller_company_id)
);
create table if not exists public.market_leads (
 id uuid primary key default gen_random_uuid(),
 company_type text not null check (company_type in ('pharmacy','producer','wholesaler','distributor','logistics')),
 company_name text not null, contact_email text not null, contact_name text,
 lead_status text not null default 'new' check (lead_status in ('new','contacted','onboarding','verified','declined')),
 notes text, created_at timestamptz not null default now()
);
create unique index if not exists market_leads_company_email_unique on public.market_leads(lower(company_name),lower(contact_email));
create table if not exists public.market_onboarding_requests (
 id uuid primary key default gen_random_uuid(),
 submitted_by uuid not null references auth.users(id) on delete cascade,
 company_type text not null check (company_type in ('pharmacy','producer','wholesaler','distributor','logistics')),
 company_name text not null, nip text, krs text, contact_name text, contact_email text not null,
 contact_phone text, license_type text, license_number text, issuing_authority text, document_path text,
 review_status text not null default 'pending' check (review_status in ('pending','in_review','approved','rejected')),
 review_notes text, created_at timestamptz not null default now(), reviewed_at timestamptz,
 reviewed_by uuid references auth.users(id)
);
create index if not exists market_company_members_user_idx on public.market_company_members(user_id,member_status);
create index if not exists market_licenses_company_idx on public.market_company_licenses(company_id,verification_status);
create index if not exists market_products_owner_idx on public.market_b2b_products(owner_company_id,product_status);
create index if not exists market_offers_seller_status_idx on public.market_b2b_offers(seller_company_id,offer_status);
create index if not exists market_inquiries_buyer_idx on public.market_trade_inquiries(buyer_company_id,created_at desc);
create index if not exists market_inquiries_seller_idx on public.market_trade_inquiries(seller_company_id,created_at desc);
create index if not exists market_onboarding_user_idx on public.market_onboarding_requests(submitted_by,created_at desc);
create unique index if not exists market_onboarding_one_pending_per_company
 on public.market_onboarding_requests(submitted_by,lower(company_name))
 where review_status in ('pending','in_review');

create or replace function public.market_set_offer_seller_display_name()
returns trigger language plpgsql as $$
begin
 select c.display_name into new.seller_display_name from public.market_companies c where c.id=new.seller_company_id;
 return new;
end;
$$;
drop trigger if exists market_offer_seller_display_name on public.market_b2b_offers;
create trigger market_offer_seller_display_name before insert or update of seller_company_id
on public.market_b2b_offers for each row execute function public.market_set_offer_seller_display_name();

alter table public.market_companies enable row level security;
alter table public.market_company_members enable row level security;
alter table public.market_company_licenses enable row level security;
alter table public.market_b2b_products enable row level security;
alter table public.market_b2b_offers enable row level security;
alter table public.market_trade_inquiries enable row level security;
alter table public.market_leads enable row level security;
alter table public.market_onboarding_requests enable row level security;

drop policy if exists market_companies_member_read on public.market_companies;
create policy market_companies_member_read on public.market_companies for select to authenticated
using (exists(select 1 from public.market_company_members m where m.company_id=id and m.user_id=(select auth.uid()) and m.member_status='active'));
drop policy if exists market_members_self_read on public.market_company_members;
create policy market_members_self_read on public.market_company_members for select to authenticated using(user_id=(select auth.uid()));
drop policy if exists market_licenses_member_read on public.market_company_licenses;
create policy market_licenses_member_read on public.market_company_licenses for select to authenticated
using(exists(select 1 from public.market_company_members m where m.company_id=market_company_licenses.company_id and m.user_id=(select auth.uid()) and m.member_status='active'));

drop policy if exists market_products_verified_market_read on public.market_b2b_products;
create policy market_products_verified_market_read on public.market_b2b_products for select to authenticated
using(product_status='active'
 and exists(select 1 from public.market_companies owner where owner.id=owner_company_id and owner.verification_status='verified')
 and exists(select 1 from public.market_company_members m join public.market_companies viewer on viewer.id=m.company_id
  where m.user_id=(select auth.uid()) and m.member_status='active' and viewer.verification_status='verified'
  and viewer.company_type in ('pharmacy','producer','wholesaler','distributor')));
drop policy if exists market_products_owner_insert on public.market_b2b_products;
create policy market_products_owner_insert on public.market_b2b_products for insert to authenticated
with check(exists(select 1 from public.market_company_members m join public.market_companies c on c.id=m.company_id
 where m.company_id=owner_company_id and m.user_id=(select auth.uid()) and m.member_status='active'
 and m.member_role in ('owner','manager','sales_rep') and c.verification_status='verified'
 and c.company_type in ('producer','wholesaler','distributor')));
drop policy if exists market_products_owner_update on public.market_b2b_products;
create policy market_products_owner_update on public.market_b2b_products for update to authenticated
using(exists(select 1 from public.market_company_members m where m.company_id=owner_company_id and m.user_id=(select auth.uid()) and m.member_status='active' and m.member_role in ('owner','manager','sales_rep')))
with check(exists(select 1 from public.market_company_members m join public.market_companies c on c.id=m.company_id
 where m.company_id=owner_company_id and m.user_id=(select auth.uid()) and m.member_status='active'
 and m.member_role in ('owner','manager','sales_rep') and c.verification_status='verified'));

drop policy if exists market_offers_verified_pharmacy_read on public.market_b2b_offers;
create policy market_offers_verified_pharmacy_read on public.market_b2b_offers for select to authenticated
using((offer_status='published'
 and exists(select 1 from public.market_companies s where s.id=seller_company_id and s.verification_status='verified')
 and exists(select 1 from public.market_company_members m join public.market_companies b on b.id=m.company_id
  where m.user_id=(select auth.uid()) and m.member_status='active' and b.company_type='pharmacy' and b.verification_status='verified'))
 or exists(select 1 from public.market_company_members m where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active'));
drop policy if exists market_offers_seller_insert on public.market_b2b_offers;
create policy market_offers_seller_insert on public.market_b2b_offers for insert to authenticated
with check(exists(select 1 from public.market_company_members m join public.market_companies c on c.id=m.company_id
 where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active'
 and m.member_role in ('owner','manager','sales_rep') and c.verification_status='verified'
 and c.company_type in ('producer','wholesaler','distributor'))
 and (offer_status<>'published' or exists(select 1 from public.market_company_licenses l where l.company_id=seller_company_id
  and l.verification_status='verified' and (l.valid_until is null or l.valid_until>=current_date))));
drop policy if exists market_offers_seller_update on public.market_b2b_offers;
create policy market_offers_seller_update on public.market_b2b_offers for update to authenticated
using(exists(select 1 from public.market_company_members m where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active' and m.member_role in ('owner','manager','sales_rep')))
with check(exists(select 1 from public.market_company_members m join public.market_companies c on c.id=m.company_id
 where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active'
 and m.member_role in ('owner','manager','sales_rep') and c.verification_status='verified')
 and (offer_status<>'published' or exists(select 1 from public.market_company_licenses l where l.company_id=seller_company_id
  and l.verification_status='verified' and (l.valid_until is null or l.valid_until>=current_date))));

drop policy if exists market_inquiries_party_read on public.market_trade_inquiries;
create policy market_inquiries_party_read on public.market_trade_inquiries for select to authenticated
using(exists(select 1 from public.market_company_members m where m.company_id=buyer_company_id and m.user_id=(select auth.uid()) and m.member_status='active')
 or exists(select 1 from public.market_company_members m where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active'));
drop policy if exists market_inquiries_pharmacy_insert on public.market_trade_inquiries;
create policy market_inquiries_pharmacy_insert on public.market_trade_inquiries for insert to authenticated
with check(created_by=(select auth.uid())
 and exists(select 1 from public.market_company_members m join public.market_companies c on c.id=m.company_id
  where m.company_id=buyer_company_id and m.user_id=(select auth.uid()) and m.member_status='active'
  and m.member_role in ('owner','manager','pharmacist','buyer') and c.company_type='pharmacy' and c.verification_status='verified')
 and exists(select 1 from public.market_company_licenses l where l.company_id=buyer_company_id and l.verification_status='verified'
  and (l.valid_until is null or l.valid_until>=current_date))
 and exists(select 1 from public.market_b2b_offers o join public.market_companies s on s.id=o.seller_company_id
  where o.id=offer_id and o.seller_company_id=seller_company_id and o.offer_status='published' and s.verification_status='verified'));
drop policy if exists market_inquiries_party_update on public.market_trade_inquiries;
create policy market_inquiries_party_update on public.market_trade_inquiries for update to authenticated
using(exists(select 1 from public.market_company_members m where m.company_id=buyer_company_id and m.user_id=(select auth.uid()) and m.member_status='active' and m.member_role in ('owner','manager','pharmacist','buyer'))
 or exists(select 1 from public.market_company_members m where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active' and m.member_role in ('owner','manager','sales_rep')))
with check(exists(select 1 from public.market_company_members m where m.company_id=buyer_company_id and m.user_id=(select auth.uid()) and m.member_status='active')
 or exists(select 1 from public.market_company_members m where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active'));

drop policy if exists market_onboarding_submit_own on public.market_onboarding_requests;
create policy market_onboarding_submit_own on public.market_onboarding_requests for insert to authenticated
with check(submitted_by=(select auth.uid()));
drop policy if exists market_onboarding_read_own on public.market_onboarding_requests;
create policy market_onboarding_read_own on public.market_onboarding_requests for select to authenticated
using(submitted_by=(select auth.uid()));

revoke all on public.market_companies,public.market_company_members,public.market_company_licenses,public.market_b2b_products,
 public.market_b2b_offers,public.market_trade_inquiries,public.market_leads,public.market_onboarding_requests from anon,authenticated;
grant select on public.market_companies,public.market_company_members,public.market_company_licenses,
 public.market_b2b_products,public.market_b2b_offers,public.market_trade_inquiries to authenticated;
grant insert,update on public.market_b2b_products,public.market_b2b_offers,public.market_trade_inquiries to authenticated;
grant select,insert on public.market_onboarding_requests to authenticated;

insert into public.market_leads(company_type,company_name,contact_email,lead_status,notes)
values('pharmacy','Apteka Pod Bazyliką','aptekabazylika@gmail.com','new',
 'Kontakt pilotażowy wskazany przez właściciela projektu. Podmiot, zezwolenie i zainteresowanie udziałem wymagają potwierdzenia; nie utworzono konta ani nie nadano statusu zweryfikowanego.')
on conflict (lower(company_name),lower(contact_email)) do nothing;
