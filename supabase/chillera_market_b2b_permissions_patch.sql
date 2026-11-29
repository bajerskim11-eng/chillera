-- Tighten onboarding request privileges and keep inquiries immutable from client UI.
drop policy if exists market_inquiries_party_update on public.market_trade_inquiries;
revoke update on public.market_trade_inquiries from authenticated;

revoke all on public.market_onboarding_requests from anon,authenticated;
grant select (id,submitted_by,company_type,company_name,review_status,created_at)
  on public.market_onboarding_requests to authenticated;
grant insert (submitted_by,company_type,company_name,nip,krs,contact_name,contact_email,contact_phone,license_type,license_number,issuing_authority,document_path)
  on public.market_onboarding_requests to authenticated;
