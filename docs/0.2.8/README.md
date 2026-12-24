# mancAgram 0.2.8 · Prüfbericht

Die Aufnahmen zeigen Flutter-Widgets der App mit synthetischen Konten, Testbildern aus den App-Motiven und simulierten Telegram-Antworten. Die Suchansicht reserviert 292 logische Pixel für die Systemtastatur. Die freie Fläche im Bild ist dieser reservierte Bereich. Es sind keine Aufnahmen von physischen Geräten.

| Ansicht | Rustic Wood | Pastel Ink |
|---|---|---|
| Eigenes Profil | [Dunkel](dark-own.png) | [Hell](light-own.png) |
| Profil mit Banner | [Dunkel](dark-banner.png) | [Hell](light-banner.png) |
| Banner positionieren | [Dunkel](dark-position.png) | [Hell](light-position.png) |
| Fremdes Profil | [Dunkel](dark-other.png) | [Hell](light-other.png) |
| Owner-Kopf | [Dunkel](dark-owner-header.png) | [Hell](light-owner-header.png) |
| Owner-Verwaltung | [Dunkel](dark-owner.png) | [Hell](light-owner.png) |
| Suche | [Dunkel](dark-search.png) | [Hell](light-search.png) |
| Editor | [Dunkel](dark-editor.png) | [Hell](light-editor.png) |

## Visuelle Kontrolle

Maßgeblich für den zweiten Vergleich waren die zwei zuletzt bereitgestellten Profilbilder mit und ohne persönliches Banner. Die fünf feinen Kurven und Lichtsterne folgen der unteren Bannerkante. Der Durchmesser des mittigen Profilbilds orientiert sich an 203 von 565 Einheiten der Inhaltsbreite. Die gemeinsame Komponente passt die Konturen an die Profilfarben an. Name, Benutzername und Status folgen direkt darunter. Die eigene Verwaltung ersetzt die fremden Aktionen. Identität, Bildinhalte, Status, individuelle Rahmenfarben und verfügbare Funktionen variieren. Die Aufnahmen zeigen das App-Fenster ohne echte Gerätestatusleiste.

Bei 375 × 780 und gleicher Skalierung ergab der Pixelvergleich für beide Motive zwischen den Flutter-Zielplattformen keine Unterschiede bei Profilen und Editor. Die Suchansichten unterschieden sich jeweils in acht Pixeln. Das Suchfeld und die beiden X sind oben, die neun scrollbaren Kategorien über der Tastatur. Die Telegram-Vorlage verwendet eine andere Typografie, Gerätebreite und Systemtastatur.

## Bannerposition

Im eigenen Profil den gespeicherten Banner lange drücken und „Banner positionieren“ auswählen. Die Vorschau verwendet den Profilkopf einschließlich Foto und Lichtlinien. Verschieben, Zoomen und Zurücksetzen ändern zunächst nur die Vorschau. Speichern bewahrt die Bilddatei. Bei bereits synchronisierten Bannern sendet die App die normierte Position, den Zoom und eine Prüfsumme an Blitz. Ein zwischenzeitlich ausgetauschtes Motiv verhindert das Speichern einer veralteten Position. Für rein lokale Banner bleibt die Position lokal. Ältere Ausschnitte enthalten keine außerhalb des damaligen Zuschnitts liegenden Bildteile. Alte App-Versionen kennen die Positionsdaten noch nicht.

Tests mit zwei simulierten Konten prüfen Freigabe, unveränderte Bilddaten, Neustart des lokalen Testdienstes, Zurücksetzen bei Bildwechsel und Schutz gegen veraltete Änderungen. Der Live-Abgleich auf zwei Geräten mit echter Anmeldung steht aus.

## Football und Ordnerleiste

Football verwendet ohne explizite Sprachauswahl Deutsch. Eine bewusst gewählte Sprache einschließlich Original bleibt erhalten. Auch ältere Lesezeichen werden beim Anzeigen übersetzt. Die App übernimmt Titel, Kurztext und vorhandenen Artikeltext aus dem Feed. Nicht im Feed enthaltene Inhalte externer Webseiten werden nicht abgerufen. Die Artikel behalten ihre Quellen, Bilder und Links. Tests mit simulierten TDLib-Antworten prüfen den Namensschutz, den Wiederholungsfall und den Cache. Die Erkennung von Eigennamen ist heuristisch. Die Qualität der Live-Übersetzung und Verfügbarkeit im jeweiligen Telegram-Konto bleiben offen. Bei Fehlern bleibt der Originaltext sichtbar.

Alle Schaltflächen einschließlich Alle, Neu und Archiv sind Teil derselben horizontalen Sortierliste. Die alte Reihenfolge wird beim Laden ergänzt. Tests simulieren Ziehen auf beiden Zielplattformen, Öffnen der Ordnererstellung sowie Speichern und Wiedereinlesen der Reihenfolge. Ein Update mit vorhandenen Konten auf echten Geräten steht aus.

## Prüfstand

- Flutter-Analyse ohne Befund. Alle 298 Flutter-Tests bestanden. Zwei zunächst fehlgeschlagene Breitenprüfungen für kurze Bot-Texte wurden durch die Korrektur der Textbreite behoben und im vollständigen Lauf erneut geprüft.
- Reaktionen, Erwähnungen, Suchfilter, Gruppenzugriff, Slash-Befehle und Login-Oberflächen wurden mit simulierten Telegram-Daten geprüft. Telegram bestimmt die sichtbaren Reaktionsidentitäten. Öffentliche Beiträge sind an Telegram-Limits gebunden. Es werden keine Stars ausgegeben. Mini Apps öffnen über die HTTPS-Adresse aus TDLib im In-App-Browser. Apps mit eigener nativer Telegram-JavaScript-Brücke sind damit nicht vollständig abgedeckt.
- Große Hochformate erhalten gegenüber dem vorherigen Darstellungsmaß einen zusätzlichen Faktor von 0,8. Breite Banner werden begrenzt. Caption und Zeitangaben nutzen einen deckenden Hintergrund. Getestet wurden unter anderem Größenregeln, lange formatierte Texte und deckende Flächen. Echte Bot-Filmkarten und sämtliche Gerätegrößen stehen noch aus.
- Connect wird nach bestätigter Telegram-Identität angeboten. Die Freigabe neu gespeicherter Profilgestaltung ist separat wählbar. Der Client verwendet den geschützten Gerätespeicher für gültige Sitzungen. Bei Ablauf fordert er eine neue signierte Bestätigung an. Bestehende Profil- und Gruppendaten werden bei erlaubtem Zugriff geladen.
- Neun lokale Backend-Tests. Der HTTPS-Integrationstest nutzte zwei synthetische Identitäten, echte lokale HTTP-Anfragen über TLS und temporären Speicher. Er prüfte unter anderem Profilfreigaben, Eigentümerzugriff, Gruppendesign, Story-Reaktion, Upload, Vorschau, Veröffentlichung, Download, Rücknahme und erneutes Laden einer gespeicherten Kopie. Kein privater Chatinhalt wurde übertragen.
- Live wurde ausschließlich die Erreichbarkeit geprüft. Der Dienst lieferte HTTP 200 für Health-Check und öffentlichen Katalog sowie 401 für die Owner-Liste ohne Sitzung. Keine echten Publikationen im Produktivsystem.
- Offen bleiben Anmeldung und sichere Sitzungswiederherstellung auf echten Geräten, reale Push- und Telegram-Ereignisse, reguläre und exklusive Stories mit echten Rollen, Profilabgleich über zwei echte Konten, Mini-App-Interaktion, Galerie und Dateiauswahl der Betriebssysteme, echter Blitz-Neustart, Sicherungswiederherstellung und Updates über bestehende Installationen. Die Apple-Signierung erfolgt bei der persönlichen Sideload-Installation.

## Katalog bedienen

Unter dem Owner Dashboard stehen „Designs hochladen“ und „Veröffentlichte Designs verwalten“. Nach der Kategorieauswahl erzeugen Galerie, Dateien oder ZIP zunächst Entwürfe. Für Standard Designs und Sprechblasen stehen der Editor und JSON-Import zur Verfügung. Reine Bilder werden dort abgewiesen. Bildformate sind JPEG, PNG und WebP. Es gelten 16 MiB je Upload, 48 ZIP-Einträge und 48 MiB entpackt. Die Bilder werden auf höchstens 2560 Pixel Kantenlänge optimiert. Die Vorschau ist separat gespeichert.

Eine Kategorie kann vor Veröffentlichung zwischen den beiden Bildtypen oder zwischen den beiden Konfigurationstypen geändert werden. Gemischte Bild- und Konfigurationsdateien bitte getrennt importieren. Bei einer veröffentlichten Vorlage speichert „Entwurf speichern“ eine separate Kopie. Ersetzte Bildmotive werden als Entwürfe bereitgestellt und können nach Übernahme separat entfernt werden. „Veröffentlichen“ macht das Design öffentlich abrufbar. Zum erneuten Freigeben eines ausgeblendeten oder deaktivierten Designs die Vorschau öffnen und erneut veröffentlichen.

Der Katalog aktualisiert sich beim Start und beim Öffnen der Designübersicht. „Neu“ bezeichnet eine noch nicht lokal übernommene Revision. Aktualisierungen ersetzen nicht die gewählte Kopie. Der bisherige Speichern-Dialog bestimmt den Geltungsbereich. Bereits heruntergeladene Kopien bleiben auch nach einer Rücknahme auf den Geräten erhalten.
