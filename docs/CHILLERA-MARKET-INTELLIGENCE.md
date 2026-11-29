# Chillera Market Intelligence — MVP

## Cel
Wewnętrzny system monitorowania publicznych katalogów i autoryzowanych feedów aptecznych. Nie jest publiczną reklamą leków ani rekomendacją terapii.

## Aktualny model danych (Supabase)
- `market_sources`: rejestr źródeł i status pobierania.
- `market_products`: produkt rynkowy (nazwa, producent, THC/CBD, gramatura, źródło).
- `market_pharmacies`: placówki i dane lokalizacyjne; rekordy wymagają weryfikacji.
- `market_observations`: migawki informacji o cenie/dostępności z poziomem dowodu i czasem obserwacji.
- `market_collection_runs`: log każdej próby pobrania.
- `market_source_snapshots`: hash odpowiedzi i ograniczony fragment źródła do audytu parsera.
- Istniejący `pokemony_market_catalog` pozostaje katalogiem referencyjnym.

## Statusy i dowody
- `unknown`: źródło nie potwierdza stanu aptecznego.
- `public_listing`: produkt widnieje w publicznym cenniku.
- `pharmacy_confirmed`: apteka potwierdziła stan.
- `partner_feed`: dane z autoryzowanego feedu partnera.
- `official_data`: oficjalne dane, po ocenie podstawy prawnej.

Samo pojawienie się produktu w cenniku MN8 nie oznacza dostępności w konkretnej aptece. Ilość opakowań pozostaje NULL, dopóki źródło jej nie udostępni.

## Źródła zarejestrowane
- MN8 / Konopiarz: publiczny cennik; pierwszy adapter pobiera stronę i zapisuje pozycje cennikowe.
- KtoMaLek i GdziePoLek: wpisy rejestru źródeł; integracja wyłączona do czasu uzyskania zgody/umowy/API.

## Uruchomienie
Vercel Environment Variables:
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY` (server-side secret; the current Vercel project does not yet have this variable, so the collector and admin API will return 503 until it is added)
- `SUPABASE_SERVICE_ROLE_KEY` (server-side only; nigdy NEXT_PUBLIC)
- `CRON_SECRET` (Vercel Cron Authorization: Bearer)
- `MARKET_ADMIN_TOKEN` (panel /market-monitor; generated for the preview branch)
- `MARKET_PARTNER_TOKENS` (JSON map of source slug to individual partner token; only issue a token after a data-sharing agreement)

Cron w `vercel.json`: `/api/cron/collect`, codziennie 05:00 UTC. Po wdrożeniu sprawdź logi funkcji i wynik pierwszego uruchomienia. Jeśli parser nie rozpozna wierszy MN8, run zostanie oznaczony jako error, a schemat i źródłowy błąd pozostaną widoczne w panelu.

## Feed partnerski — kontrakt danych
Endpoint: `POST /api/market/ingest`. Header: `Authorization: Bearer <partner-token>`. The token is selected by `source_slug` from `MARKET_PARTNER_TOKENS`. The source must already exist and be enabled in `market_sources`.
Autoryzowany feed powinien przekazywać rekordy w postaci:
```json
{
  "product": {"name":"...", "producer":"...", "thc_percent":20, "cbd_label":"<1%", "package_grams":10},
  "pharmacy": {"external_id":"...", "name":"...", "address":"...", "city":"..."},
  "availability": {"status":"in_stock", "quantity_packages":null, "price_pln":250, "observed_at":"2026-11-29T05:00:00Z"}
}
```
Wartości ilościowe są opcjonalne. Feed musi mieć udokumentowaną zgodę na przetwarzanie i jasno określoną częstotliwość aktualizacji.

## Ograniczenia MVP
- Adapter MN8 zbiera cennik publiczny, a nie stany aptek.
- KtoMaLek/GdziePoLek nie są scrapowane; wymagają autoryzowanego dostępu.
- Nie publikować konsumenckiej mapy stanów ani funkcji rezerwacji przed oceną prawną (Prawo farmaceutyczne, reklama leków Rx, regulaminy i licencje źródeł).
- Nie przechowywać danych pacjentów ani danych recept.
