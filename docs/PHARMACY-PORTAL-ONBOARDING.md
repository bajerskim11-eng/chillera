# Portal apteki — Apteka Pod Bazyliką

## Route
- Staff portal: `/pharmacy`
- Private market monitoring: `/market-monitor`

## Tenant and permissions
A pilot tenant `apteka-pod-bazylika` is created in `pharmacy_organizations`. Its address and licence number are intentionally blank until the pharmacy confirms the legal entity and location.

Roles in `pharmacy_members`:
- `owner`: Chillera project owner / full operational oversight for this pharmacy.
- `manager`: pharmacy manager; purchasing, staff and operational administration.
- `pharmacist`: pharmacist; purchasing and stock/batch operations.
- `technician`: receiving and operational inventory actions allowed by pharmacy procedures.
- `logistics`: supplier/order coordination.
- `viewer`: read-only.

## Activate staff access
1. Add `SUPABASE_ANON_KEY` to Vercel Preview environment. It is the public anon/publishable key, never the service-role key.
2. Invite staff in Supabase Authentication (or create accounts through the pharmacy's approved identity process).
3. After the user accepts the invite, find their UUID in Authentication > Users.
4. Add membership using the SQL Editor. Replace the email, role and display name:
```sql
insert into public.pharmacy_members(pharmacy_id,user_id,role,display_name)
select p.id,u.id,'manager','Imię i nazwisko'
from public.pharmacy_organizations p
join auth.users u on lower(u.email)=lower('manager@example.pl')
where p.slug='apteka-pod-bazylika'
on conflict(pharmacy_id,user_id)
do update set role=excluded.role,display_name=excluded.display_name,active=true;
```
Repeat for each staff account. Give `owner` only to the project administrator; pharmacy staff should receive the minimum role required for their duties.

## MVP functions
- Email/password sign-in using Supabase Auth.
- Tenant membership check and row-level security.
- Supplier register.
- Purchase order drafts with grams, supplier, quoted wholesale price and expected date.
- Delivery receipt with batch number, expiry, quantity, supplier and document references.
- Batch inventory and expiry overview.
- Immutable stock movement and audit logs.

## Important boundaries
- The portal does not store patient identifiers, prescriptions, diagnoses or treatment history.
- It is a logistics and internal stock-support layer, not a replacement for the pharmacy management system, statutory controlled-medicine registers, accounting, or professional release/dispensing workflow.
- Receipt is recorded as `quarantine`; it is not shown as stock released for dispensing.
- Inventory balances are changed through append-only stock movements, not direct editing of the ledger.
- The pharmacy manager and pharmacist remain responsible for verifying product, batch, quality documentation, legal records and all statutory actions.
- Do not use the portal as an external public stock/advertising page for prescription medicines.

## Environment variables (Preview)
- `SUPABASE_URL`
- `SUPABASE_ANON_KEY` — public client key; safe to expose to authenticated browser clients.
- `SUPABASE_SERVICE_ROLE_KEY` — server-only secret; never prefix with `NEXT_PUBLIC_`.
- `CRON_SECRET`
- `MARKET_ADMIN_TOKEN`
- `MARKET_PARTNER_TOKENS` only for separately approved partner feeds.

The staff portal will display a configuration error until `SUPABASE_ANON_KEY` is set and staff memberships are provisioned.
