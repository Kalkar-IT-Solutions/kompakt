# Betrieb

## Repos und Hosting

| Teil | Wo |
| --- | --- |
| iPhone und iPad | App Store Connect, `de.kalkarit.kompakt` |
| Android | Google Play, `de.kalkarit.kompakt` |
| App | `Kalkar-IT-Solutions/kompakt` |
| Web-Auslieferung | `Kalkar-IT-Solutions/landing-page`, Webspace bei do.de (FTPS-Upload aus `pages.yml`): Teaser `kalkar-it.de/kompakt/` (Hugo-Seite der Landingpage), Web-App `kalkar-it.de/kompakt/app/` (`/informiert/` leitet auf den Teaser) |
| Backend | Edge Function `kalkar-kompakt` im Supabase-Projekt `knx-monitor` (Tabellen `kompakt_*`) |

## Web veröffentlichen

`tool/deploy/publish_web.sh` baut die Web-App und legt sie in den Branch `kompakt-build` der
Landingpage (ein Commit, jedes Mal neu), zusammen mit
`tool/deploy/landing-dispatch.yml`, das `pages.yml` auf `main` startet; der
Workflow legt den Ordner unter `/kompakt/app/` und lädt per FTPS zu do.de.
Die `.htaccess` der Landingpage schickt `Cache-Control: no-cache`, neue
Fassungen kommen sofort an.

- **Von Hand** (eigene Git-Zugangsdaten): `tool/release.sh web`
- **Als Release**: `tool/release.sh release --dry-run`, dann `--upload`.
- **Automatisch aus der CI** nach jedem Merge auf `main`, sobald der
  Deploy-Key eingerichtet ist (einmalig, Admin-Rechte):

  ```bash
  ssh-keygen -t ed25519 -N "" -C "kompakt CI" -f /tmp/kompakt_deploy
  ```

  ```bash
  gh repo deploy-key add /tmp/kompakt_deploy.pub -R Kalkar-IT-Solutions/landing-page --allow-write --title "kompakt CI"
  ```

  ```bash
  gh secret set LANDING_DEPLOY_KEY -R Kalkar-IT-Solutions/kompakt < /tmp/kompakt_deploy && rm /tmp/kompakt_deploy /tmp/kompakt_deploy.pub
  ```

Andere Betreiber bauen und laden die Web-App selbst hoch (README, „Selbst
hosten“).

## Apps bauen und hochladen

- **iOS:** `tool/release.sh ios --upload` baut, lädt zu TestFlight und gibt den
  Build der internen Gruppe. Signatur über Team und App-Store-Connect-Schlüssel
  (`tool/werkbank/STANDARD.md`, „Hochladen“).
- **Android:** `tool/release.sh android`, dann `tool/release.sh upload-play`
  (interner Test, Entwurf). Der Upload-Schlüssel liegt in
  `~/keys/kompakt-upload.jks`, `android/key.properties` (ignoriert) verweist
  darauf, Vorlage `android/key.properties.example`. Ohne sie signiert der
  Release-Build mit dem Debug-Schlüssel, und Play lehnt ihn ab.
- **Texte und Bilder** stehen in `store/`; `store/README.md` nennt den Stand.
- Jedes Jahr im Dezember: Abfallkalender und Ferien des neuen Jahres einpflegen
  (`docs/daten.md`), sonst endet der Kalender am 31. Dezember.

## Backend

```bash
node --test supabase/tests/*_test.ts
```

```bash
supabase functions deploy kalkar-kompakt --project-ref erruhlqtrnuxgguvbein --no-verify-jwt --use-api
```

Danach `supabase/.temp/` löschen (steht in `.gitignore`).

Secrets für Straßen.NRW (Mobilithek, Maschinenzertifikat als `.p12`): einmal in PEM
umwandeln (openssl fragt nach dem Passwort; mit OpenSSL 3 aus Homebrew `-legacy` dazu)
und setzen. Wirkt ohne neues Deployment beim nächsten Start der Function.

```bash
mkdir -p ~/.config/kalkar-kompakt && chmod 700 ~/.config/kalkar-kompakt
openssl pkcs12 -in certificate.p12 -clcerts -nokeys -out ~/.config/kalkar-kompakt/mobilithek-cert.pem
openssl pkcs12 -in certificate.p12 -nocerts -nodes -out ~/.config/kalkar-kompakt/mobilithek-key.pem && chmod 600 ~/.config/kalkar-kompakt/*.pem
supabase secrets set --project-ref erruhlqtrnuxgguvbein MOBILITHEK_CERT="$(cat ~/.config/kalkar-kompakt/mobilithek-cert.pem)" MOBILITHEK_KEY="$(cat ~/.config/kalkar-kompakt/mobilithek-key.pem)"
```
Andere Adresse: `--dart-define=KALKAR_API_BASE_URL=…`.

Ideen-Feed für Streuwerk (`feed.ts`, Vertrag in Streuwerks `docs/idea-feed.md`):
einmal je Woche „Kalkar diese Woche“ ab Montag 06:00. Adresse in Streuwerk
(Einrichtung › Kalkar IT › Ideen-Feeds):
`https://erruhlqtrnuxgguvbein.supabase.co/functions/v1/kalkar-kompakt/feed`.
Der Schlüssel ist das Secret `STREUWERK_FEED_KEY` (ohne Secret antwortet der
Feed 503); quittierte Wochen stehen in `kompakt_feed_picks`
(Migration `20261125090000_kompakt_feed.sql`, vor dem Deployment anwenden).

```bash
key=$(openssl rand -hex 32); echo "$key"   # in Streuwerk eintragen
supabase secrets set --project-ref erruhlqtrnuxgguvbein STREUWERK_FEED_KEY="$key"; unset key
```


## Meldungen moderieren

Nutzer melden Termine, Sperrungen, Vereine und Hofläden, und zu jedem
bekannten Eintrag eine Korrektur (`kind = 'correction'`): „gibt es nicht
mehr / fällt aus / aufgehoben“ blendet den Eintrag aus, „Angaben stimmen
nicht“ zeigt den Hinweis am Eintrag. Eine falsche Korrektur zieht man wie
jede Meldung mit `status = 'removed'` zurück. Andere bestätigen sie: Bei 3
Ja von verschiedenen Adressen und keinem Nein erscheint eine Meldung, bei 2
Nein ist sie abgelehnt. Tabellen und Regeln stehen in
`supabase/migrations/20261027060000_kompakt_reports.sql`, die Routen in
`supabase/functions/kalkar-kompakt/community.ts`. Zugriff nur über die
Function (RLS an, keine Policies); im Supabase-Dashboard (SQL Editor) mit
dem Projekt knx-monitor:

```sql
-- Offene und neue Meldungen
select id, kind, status, yes, no, payload, created_at
  from kompakt_reports order by created_at desc limit 50;

-- Eine Meldung zurückziehen (verschwindet nach höchstens 5 Minuten)
update kompakt_reports set status = 'removed', decided_at = now() where id = '…';

-- Zurückgehalten: von zwei verschiedenen Adressen als unangemessen gemeldet
select r.id, r.kind, r.payload, array_agg(f.reason) as gruende
  from kompakt_reports r join kompakt_flags f on f.report_id = r.id
 where r.status = 'held' group by r.id;
-- in Ordnung: zurück an die alte Stelle, alte Meldungen zählen nicht mehr
select kompakt_clear_flags('…');
-- unangemessen: 'removed' wie oben

-- Löschen auf Wunsch (mit den Antworten)
delete from kompakt_reports where id = '…';
```

Unangemessene Einträge anderer meldet jeder über „Melden oder ausblenden“
(`/reports/flag`, Tabelle `kompakt_flags`, Migration
`20261224090000_kompakt_flags.sql`). Der Eintrag verschwindet auf dem Gerät
sofort und für alle, sobald zwei verschiedene Adressen ihn gemeldet haben
(`status = 'held'`). Es kommt keine Benachrichtigung: zurückgehaltene
Einträge regelmäßig mit der Abfrage oben sichten.

Gespeichert werden nur Hashes der zufälligen Gerätenummer und der IP-Adresse
(diese mit täglich wechselndem Salz). Ein Gerät darf 5 Meldungen am Tag
senden, eine Adresse 10; Einträge anderer melden darf ein Gerät 10-mal, eine
Adresse 20-mal am Tag. Das Salz ist der Service-Schlüssel der Function;
ein eigenes Secret `KOMPAKT_SALT` hat Vorrang, wenn es gesetzt ist.

## Trinkgeld

Drei Verbrauchsgüter, in beiden Stores anzulegen: `de.kalkarit.kompakt.tip.small`,
`.medium` und `.large`. Sie schalten nichts frei. Fehlt eins, zeigt „Unterstützen“
den Abschnitt nicht. Im Web steht stattdessen der Link zu Buy Me a Coffee; in den
Apps nicht, das erlauben die Stores nicht. Ohne Käufe bauen:
`--dart-define=PURCHASES=false`.

## Prüfen vor dem Merge

```bash
tool/release.sh verify --quick
```

Dasselbe wie die CI: Ordnerstruktur, Texte, Format, Analyse, Tests ohne
Goldens, Parser des Backends.
