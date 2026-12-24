# mancAgram 0.2.8 · Prüfbericht

Die Aufnahmen zeigen Flutter-Widgets der App mit synthetischen Konten, Platzhalterinitialen aus der regulären Avatar-Komponente und simulierten Telegram-Antworten. Die Suchansicht reserviert 292 logische Pixel für die Systemtastatur. Die freie Fläche im Bild ist dieser reservierte Bereich. Es sind keine Aufnahmen von physischen Geräten.

| Ansicht | Manchester Luxury | Pastel Ink |
|---|---|---|
| Eigenes Profil | [Dunkel](dark-own.png) | [Hell](light-own.png) |
| Fremdes Profil | [Dunkel](dark-other.png) | [Hell](light-other.png) |
| Owner-Kopf | [Dunkel](dark-owner-header.png) | [Hell](light-owner-header.png) |
| Owner-Verwaltung | [Dunkel](dark-owner.png) | [Hell](light-owner.png) |
| Suche | [Dunkel](dark-search.png) | [Hell](light-search.png) |
| Editor | [Dunkel](dark-editor.png) | [Hell](light-editor.png) |

## Visuelle Kontrolle

Die Profilvorlage wurde aus dem bereitgestellten Archiv erneut geöffnet. Der Vergleich mit den ersten Renderings zeigte insbesondere eine rechteckige Bannerkante, versetzte Lichtlinien und zu viel Höhe im Kopf. Die überarbeitete gemeinsame Profilkomponente richtet die Kurven an der 359 Pixel breiten Referenz aus. Das Profilbild sitzt bei Standardgröße in einem 114-Pixel-Kreis zuzüglich der persönlichen Metallkante. Status und längere Texte bleiben lesbar. Persönliche Banner erweitern den Kopf. Die Vorlage enthält individuelle Foto- und Filmdekorationen, zusätzliche Aktionen und Zeichen. Diese sind nicht fest eingebaut. Die gerenderten Ansichten sind daher keine pixelgleiche Kopie der Vorlage.

Bei 375 × 780 und gleicher Skalierung ergab der Pixelvergleich für beide Motive zwischen den Flutter-Zielplattformen keine Unterschiede bei Profilen und Editor. Die Suchansichten unterschieden sich jeweils in acht Pixeln. Das Suchfeld und die beiden X sind oben, die neun scrollbaren Kategorien über der Tastatur. Die Telegram-Vorlage verwendet eine andere Typografie, Gerätebreite und Systemtastatur.

## Prüfstand

- Flutter-Analyse ohne Befund. Alle 289 Flutter-Tests bestanden. Zwei zunächst fehlgeschlagene Breitenprüfungen für kurze Bot-Texte wurden durch die Korrektur der Textbreite behoben und im vollständigen Lauf erneut geprüft.
- Reaktionen, Erwähnungen, Suchfilter, Gruppenzugriff, Slash-Befehle und Login-Oberflächen wurden mit simulierten Telegram-Daten geprüft. Telegram bestimmt die sichtbaren Reaktionsidentitäten. Öffentliche Beiträge sind an Telegram-Limits gebunden. Es werden keine Stars ausgegeben. Mini Apps öffnen über die HTTPS-Adresse aus TDLib im In-App-Browser. Apps mit eigener nativer Telegram-JavaScript-Brücke sind damit nicht vollständig abgedeckt.
- Große Hochformate erhalten gegenüber dem vorherigen Darstellungsmaß einen zusätzlichen Faktor von 0,8. Breite Banner werden begrenzt. Caption und Zeitangaben nutzen einen deckenden Hintergrund. Getestet wurden unter anderem Größenregeln, lange formatierte Texte und deckende Flächen. Echte Bot-Filmkarten und sämtliche Gerätegrößen stehen noch aus.
- Connect wird nach bestätigter Telegram-Identität angeboten. Die Freigabe neu gespeicherter Profilgestaltung ist separat wählbar. Der Client verwendet den geschützten Gerätespeicher für gültige Sitzungen. Bei Ablauf fordert er eine neue signierte Bestätigung an. Bestehende Profil- und Gruppendaten werden bei erlaubtem Zugriff geladen.
- Acht lokale Backend-Tests. Der HTTPS-Integrationstest nutzte zwei synthetische Identitäten, echte lokale HTTP-Anfragen über TLS und temporären Speicher. Er prüfte unter anderem Profilfreigaben, Eigentümerzugriff, Gruppendesign, Story-Reaktion, Upload, Vorschau, Veröffentlichung, Download, Rücknahme und erneutes Laden einer gespeicherten Kopie. Kein privater Chatinhalt wurde übertragen.
- Live wurde ausschließlich die Erreichbarkeit geprüft. Der Dienst lieferte HTTP 200 für Health-Check und öffentlichen Katalog sowie 401 für die Owner-Liste ohne Sitzung. Keine echten Publikationen im Produktivsystem.
- Offen bleiben Anmeldung und sichere Sitzungswiederherstellung auf echten Geräten, reale Push- und Telegram-Ereignisse, reguläre und exklusive Stories mit echten Rollen, Profilabgleich über zwei echte Konten, Mini-App-Interaktion, Galerie und Dateiauswahl der Betriebssysteme, echter Blitz-Neustart, Sicherungswiederherstellung und Updates über bestehende Installationen. Die Apple-Signierung erfolgt bei der persönlichen Sideload-Installation.

## Katalog bedienen

Unter dem Owner Dashboard stehen „Designs hochladen“ und „Veröffentlichte Designs verwalten“. Nach der Kategorieauswahl erzeugen Galerie, Dateien oder ZIP zunächst Entwürfe. Für Standard Designs und Sprechblasen stehen der Editor und JSON-Import zur Verfügung. Reine Bilder werden dort abgewiesen. Bildformate sind JPEG, PNG und WebP. Es gelten 16 MiB je Upload, 48 ZIP-Einträge und 48 MiB entpackt. Die Bilder werden auf höchstens 2560 Pixel Kantenlänge optimiert. Die Vorschau ist separat gespeichert.

Eine Kategorie kann vor Veröffentlichung zwischen den beiden Bildtypen oder zwischen den beiden Konfigurationstypen geändert werden. Gemischte Bild- und Konfigurationsdateien bitte getrennt importieren. Bei einer veröffentlichten Vorlage speichert „Entwurf speichern“ eine separate Kopie. Ersetzte Bildmotive werden als Entwürfe bereitgestellt und können nach Übernahme separat entfernt werden. „Veröffentlichen“ macht das Design öffentlich abrufbar. Zum erneuten Freigeben eines ausgeblendeten oder deaktivierten Designs die Vorschau öffnen und erneut veröffentlichen.

Der Katalog aktualisiert sich beim Start und beim Öffnen der Designübersicht. „Neu“ bezeichnet eine noch nicht lokal übernommene Revision. Aktualisierungen ersetzen nicht die gewählte Kopie. Der bisherige Speichern-Dialog bestimmt den Geltungsbereich. Bereits heruntergeladene Kopien bleiben auch nach einer Rücknahme auf den Geräten erhalten.
