# Kalkar Kompakt – Hinweise für Claude

Hier steht nur, was für dieses Repo gilt. Überblick über die App: `README.md`.

**Das Repo ist öffentlich.** Nichts hineinschreiben, was intern ist: keine
Anschreiben und Absprachen mit Anbietern, keine Abo-Nummern, keine privaten
Kontaktdaten, keine Kopien fremder Seiten als Testdaten (nur gekürzt auf das, was
der Parser liest).

## Ordnerstruktur und Werkzeuge

Das Repo folgt der werkbank: Regeln in `tool/werkbank/STANDARD.md`, Einstellungen in
`tool/werkbank.conf`. `tool/werkbank/` ist eine Kopie des werkbank-Repos und
wird hier nie bearbeitet; aktualisiert wird mit `~/dev/open-source/werkbank/install.sh <repo>` und
einem PR.

- Doku als Markdown in `docs/`, Bilder in `docs/images/<thema>/`.
- Projektwerkzeuge in eigenen Ordnern: `tool/seed/` (Daten), `tool/map/` (Karte),
  `tool/deploy/` (Web-Auslieferung).
- Keine Ausnahmen von der Ordnerstruktur; `supabase/` und `store/` sind Standard.

## Eine Flutter-App für alles

Seit Dezember 2026 kommen iPhone, iPad, Android und Web aus einer Codebasis.
Aufbau: `docs/architektur.md`.

- Erst das Wichtigste, Einzelheiten auf Antippen: Bausteine in
  `lib/shell/blocks.dart` (`FoldRow`, `ShortList`), keine eigenen Karten bauen.
- Gestaltung über Horizont; Schalter und Auswahl folgen dem System. Die
  Tableiste schwebt überall als Kapsel (`FloatingTabs`); was unten steht,
  richtet sich nach `MediaQuery.paddingOf(context).bottom`.
  Darüber liegt der gemeinsame Look von Tourenfuchs, Morgenausgabe und Busclear
  (`lib/theme/surface.dart`, `lib/theme/app_theme.dart`): Karten immer als
  `AppCard` (Schatten statt Umriss, nie `Card`), Blätter immer über
  `showAppSheet`, Zeilen darin in `SheetCard`, Abschnittstitel als
  `SectionTitle`. Auswahl ist nur getönt.
- Karte: immer nur ein Thema (`lib/features/map/map_topics.dart`), vier
  stehen auf der Karte, der Rest im Themenblatt. Keine weiteren Filter.
- Ansprache „Sie“, keine Ausrufezeichen, Texte in `lib/l10n/app_{de,en}.arb`.
- Neue Quelle: Eintrag in `assets/seed/quellen.json` (Lizenz an der Quelle prüfen, Datum
  nachziehen). Die Landingpage hat eine Kopie davon (`data/kompakt_quellen.json`).
- „Kein Angebot der Stadt Kalkar“ und die Quellen müssen in App und Store
  stehen (Google-Richtlinie zu Behördeninfos).
- `dart fix --apply` nicht über das ganze Projekt: Es zerstört Code mit der
  neuen Konstruktor-Syntax.

## Befehle

```bash
flutter run                       # ansehen, --route=/abfall startet auf einer Seite
tool/release.sh verify --quick    # vor jedem Push, dieselben Prüfungen wie die CI
tool/release.sh push              # pushen und den geprüften Stand markieren
tool/release.sh ios --upload      # Build zu TestFlight (interne Gruppe)
tool/release.sh android           # signiertes Bundle, dann upload-play
tool/release.sh web               # Web-App nach kalkar-it.de/kompakt/app/
tool/release.sh release --dry-run # Changelog, verify, Tag v<version>
```

## CI

`.github/workflows/web.yml`: auf PRs `verify --quick`, außer der Stand ist
schon geprüft (`werkbank/verify`); auf `main` nur Bau und Auslieferung der
Web-App über den Branch `kompakt-build` der Landingpage.
