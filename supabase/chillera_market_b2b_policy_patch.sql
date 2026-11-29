-- Policy correction for cross-company visibility.
-- Verified company state is granted only after manual license review.
-- Do not join another company's private company row from a buyer-facing RLS policy.

drop policy if exists market_products_verified_market_read on public.market_b2b_products;
create policy market_products_verified_market_read on public.market_b2b_products for select to authenticated
using(product_status='active'
 and exists(select 1 from public.market_company_members m
   join public.market_companies viewer on viewer.id=m.company_id
   where m.user_id=(select auth.uid()) and m.member_status='active'
   and viewer.verification_status='verified'
   and viewer.company_type in ('pharmacy','producer','wholesaler','distributor')));

drop policy if exists market_offers_verified_pharmacy_read on public.market_b2b_offers;
create policy market_offers_verified_pharmacy_read on public.market_b2b_offers for select to authenticated
using((offer_status='published'
 and exists(select 1 from public.market_company_members m
   join public.market_companies buyer on buyer.id=m.company_id
   where m.user_id=(select auth.uid()) and m.member_status='active'
   and buyer.company_type='pharmacy' and buyer.verification_status='verified'))
 or exists(select 1 from public.market_company_members m
   where m.company_id=seller_company_id and m.user_id=(select auth.uid()) and m.member_status='active'));

drop policy if exists market_inquiries_pharmacy_insert on public.market_trade_inquiries;
create policy market_inquiries_pharmacy_insert on public.market_trade_inquiries for insert to authenticated
with check(created_by=(select auth.uid())
 and exists(select 1 from public.market_company_members m
   join public.market_companies buyer on buyer.id=m.company_id
   where m.company_id=buyer_company_id and m.user_id=(select auth.uid()) and m.member_status='active'
   and m.member_role in ('owner','manager','pharmacist','buyer')
   and buyer.company_type='pharmacy' and buyer.verification_status='verified')
 and exists(select 1 from public.market_company_licenses l
   where l.company_id=buyer_company_id and l.verification_status='verified'
   and (l.valid_until is null or l.valid_until>=current_date))
 and exists(select 1 from public.market_b2b_offers o
   where o.id=offer_id and o.seller_company_id=seller_company_id and o.offer_status='published'));
