# POKEMONY THC — architektura MVP

## Cel
Moduł kolekcjonersko-edukacyjny w ekosystemie Chillera, dostępny pod ścieżką `/pokemony`. Pierwszy etap jest statycznym, responsywnym MVP bez checkoutu i bez zachęt do używania produktów.

## Moduły
- Pokédex: wyszukiwanie i filtrowanie profili odmian.
- Karty: wizualne karty kolekcjonerskie z identyfikatorem serii.
- Daily Review: miejsce na osadzone materiały wideo i recenzje edukacyjne.
- Biblioteka: kannabinoidy, terpeny, genetyka, badania jakości, bezpieczeństwo i prawo.
- Moja kolekcja: lokalny album demonstracyjny; później synchronizacja konta.
- Twórcy: profile autorów i partnerów po uzyskaniu zgody na publikację.

## Zasady danych
Każdy profil w wersji produkcyjnej powinien mieć: nazwę, producenta/źródło nazwy, genetykę (jeśli potwierdzona), profil terpenowy, wyniki laboratoryjne przypisane do partii, źródła, datę weryfikacji i status weryfikacji. Nieznane pola pozostają puste lub jawnie oznaczone jako niezweryfikowane. Nie wolno generować wartości THC/CBD, efektów ani twierdzeń medycznych.

## Docelowa architektura
- UI: obecny frontend Chillera, moduł pod `/pokemony`.
- Auth: istniejący system kont Chillera, jeśli jest skonfigurowany; nie tworzyć drugiego loginu.
- DB: Supabase, oddzielne tabele domenowe i polityki RLS.
- Media: Supabase Storage / YouTube embeds z prawami do publikacji.
- Admin: panel redakcyjny z rolami i historią zmian.
- Deployment: obecny projekt Vercel `chillera`, bez osobnego hostingu.

## Proponowany model danych
- `strain_profiles`: id, slug, display_name, breeder, lineage, family_label, description, verification_status, created_at, updated_at.
- `strain_sources`: id, profile_id, source_type, source_url, publisher, published_at, checked_at, notes.
- `lab_reports`: id, profile_id, batch_code, thc_percent, cbd_percent, terpene_profile_json, lab_name, report_url, tested_at, verified_at.
- `collector_cards`: id, profile_id, series_code, card_number, artwork_path, rarity_label, published_at.
- `user_collections`: user_id, card_id, saved_at; dostęp tylko dla właściciela przez RLS.
- `editorial_content`: id, title, content_type, author_id, source_urls, video_url, published_at, status.
- `creator_profiles`: id, display_name, bio, links_json, consent_status, published_at.

## Etapy
1. MVP UI: ukończone wstępnie — nawigacja, Pokédex, karty, wyszukiwarka, filtry, szczegóły karty, lokalna kolekcja.
2. Supabase: migracje, RLS, konto Chillera, panel redakcyjny.
3. Dane: import wyłącznie ze źródeł potwierdzonych; workflow weryfikacji i audyt.
4. Media: YouTube i materiały partnerów za ich zgodą.
5. Produkcja: testy mobile, dostępność, polityka prywatności, regulamin, kontrola treści i zgodności prawnej.

## Granice MVP
Brak sklepu, checkoutu, ofert, promocji, instrukcji używania, porad dawkowania, medycznych obietnic i mechanik nagradzających konsumpcję. Wiek i komunikaty prawne należy zweryfikować przed publicznym uruchomieniem.
