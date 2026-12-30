# Architektur

Eine Flutter-Codebasis für iPhone, iPad, Android und Web, Zustand mit
Riverpod, Routen mit go_router, Aussehen aus Horizont.

## Entscheidungen

- **Flutter für alle Plattformen** (Dezember 2026). Die reine Web-App vom
  November 2026 ist damit überholt: Erinnerungen, Karte und Bedienung sollen
  sich auf jedem Gerät wie eine App des Systems anfühlen, bei einer Codebasis.
- **Erst kurz, dann genau.** Jede Seite zeigt je Eintrag Name, Einordnung und
  Status. Adressen, Zeiten, Quellen und Meldewege klappen auf. Lange Listen
  zeigen die ersten Einträge und eine Schaltfläche für den Rest.
- **Schwebende Tableiste** (Dezember 2026): auf dem Handy überall dieselbe
  Kapsel (`FloatingTabs` in `lib/shell/app_shell.dart`). Die Seite läuft
  darunter durch und bekommt ihre Höhe als unteren Rand (`MediaQuery.padding`).
- **Gewohnheiten des Systems.** iOS: Cupertino-Auswahl und -Schalter;
  Android und Web: Material. Schrift, Farben und
  Abstände bleiben überall Horizont.
- **Karten mit Schatten** (Dezember 2026): derselbe Look wie Tourenfuchs,
  Morgenausgabe und Busclear, bewusst abweichend vom Horizont-Leitfaden
  (Linie statt Schatten). Karten heben sich ab, im Dunkeln und bei „Kontrast
  erhöhen“ mit feiner Linie; Knöpfe sind Kapseln, Blätter liegen auf dem
  Seitengrund und schließen über denselben runden Knopf.
- **Navigation nach Breite:** bis 600 fünf Tabs, ab 600 eine Schiene, ab 1200
  eine Seitenleiste mit allen Bereichen (`lib/shell/areas.dart`).
- **Karte nach Themen:** statt 17 einzelner Filter ist immer genau ein Thema
  zu sehen. Vier häufige liegen als Chips auf der Karte, alle zehn mit Anzahl
  im Themenblatt. Nadeln bündeln sich nach Abstand auf dem Bildschirm, damit
  sie sich nie überdecken; Haltestellen und Sperrungen bleiben einzeln.
- **Supabase** als Backend für Quellen ohne CORS, für Straßen.NRW
  (Zertifikat), Meldungen (Datenbank) und VRR live (nur Live-Abfragen). Fällt
  es aus, läuft die App mit ihren Dateien und dem letzten Stand weiter.
- **Hash-Routen im Web** (`#/abfall`): keine Rewrite-Regeln nötig.
- **MapLibre im Web selbst gehostet** (`web/maplibre/`), damit die Seite
  nichts von fremden Servern nachlädt.
- **Erinnerungen** plant die App auf dem Gerät, ohne Server. Im Web gibt es
  stattdessen eine Kalenderdatei.

## Aufbau

```
lib/
  app.dart, main.dart
  core/       Tage, Feiertage, Öffnungszeiten, Abruf mit letztem Stand,
              Sprache, Darstellung, Teilen, Kalenderdatei, Erinnerungen
  shell/      Navigation, Seitengerüst, Bausteine (blocks.dart), Routen
  theme/      Horizont-Produktfarbe, Symbole, Kartenfarben
  l10n/       Texte (de Vorlage, en); gen/ wird erzeugt
  features/   je Bereich ein Ordner: Modell, Repository, Provider, Seite
assets/seed/  Daten der App (Quellen in jeder Datei)
web/maplibre/ MapLibre GL JS und PMTiles
store/        Texte und Bilder für App Store und Google Play
supabase/functions/kalkar-kompakt/   Backend (Edge Function)
```
