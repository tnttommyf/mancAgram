# mancAgram 0.2.2 · Build 19

Gemeinsamer Flutter-Stand für Android und iOS. Ausgangspunkt war 0.2.1+18. Die Arbeiten betreffen den Client. Es wurden weder Blitz-Dienste bereitgestellt noch Serverzugänge angelegt.

## Einzelergebnisse

Die Spalte Prüfung unterscheidet automatisierte Tests mit lokalen Testdaten, Codeprüfung und offene Live-Prüfungen. Kein Testkonto hat Nachrichten, Beitrittsanfragen oder Moderationsaktionen an echte Gruppen gesendet.

| Nr. | Umsetzung | Prüfung und Grenzen |
|---|---|---|
| 1 | Getrennte App-Palette, Gruppenmotiv und persönliche Hintergrundwerte. Individuelle Hintergründe gelten nur im Nachrichtenbereich. | Lokale Tests mit getrennten Einstellungen. Kein Test mit zwei angemeldeten Geräten. |
| 2 | Der tatsächliche Chattyp bestimmt den Schlüssel mit Telegram-Chat-ID. Veraltete Kanal- oder Privatwerte verdrängen keine Gruppenzuweisung. | Simulierte Inhaberrechte, gespeicherte Daten erneut eingelesen, zweites Konto und andere Gruppe geprüft. Kein realer Neustart. |
| 3 | Langes Drücken in der Motivauswahl öffnet die Gruppenzuweisung mit Auswahl und Bestätigung. Die Kurzzuweisung wird mit der Bestätigung lokal gespeichert. | Codeprüfung und Rollentests. Die Liste verwendet die im Client geladenen Gruppen und Telegram-Rechte. |
| 4 | Globale oder individuelle Hintergrundübernahme mit Mehrfachauswahl. Langdruck auf Katalogbilder öffnet die Auswahl direkt. | Test der Auswahl über mehrere IDs. Nur ausgewählte Einträge ändern sich. Eigene Bilddateien nicht auf Geräten getestet. |
| 5 | Sechs Hauptbereiche, lokale Entwürfe mit Vorschau, Speichern und Rückfrage. Beim Wechsel des App-Motivs getrennte Entscheidungen für Sprechblasen und Hintergrund. Der öffentliche Blitz-Entwurf bleibt getrennt. | Widget-Test für Menü, Suche und Speichern, Tests der Übernahmelogik. Nicht jede Kombination manuell durchlaufen. Zurücksetzen und Schnellzuweisung arbeiten mit eigener Bestätigung. |
| 6 | Leserlisten nur bei bekannter Größe von 1 bis 99 Mitgliedern, geeigneter Nachricht und bestätigtem TDLib-Recht. | Codeprüfung und bestehende Leserlisten-Tests. Alter und Nachrichtentyp werden serverseitig berücksichtigt. Bei unbekannter Größe bleibt der Eintrag verborgen. |
| 7 | Links fett, unterstrichen und mit Akzentfarbe. Sichtbare HTTP- und t.me-Adressen erhalten ein Kettensymbol. | Codeprüfung. Kopierfunktion bleibt erhalten. Kontrast bei frei gewählten Farben auf Geräten offen. |
| 8 | Fotos im gemeinsamen Nachrichtenrenderer ohne normale Sprechblasenfläche. Bis 88 % der Breite und 83 % der Bildschirmhöhe, proportional. Auswahl der Fotogröße nach Pixeldichte. | Bestehende Viewer- und Layouttests. Keine private Muvy-Filmkarte abgerufen. Die tatsächliche Darstellung solcher Karten ist noch am Gerät zu prüfen. |
| 9 | TDLib-Gruppenvorschauen mit Titel, Beschreibung, verfügbarem Bild und interner Navigation. Normale Nachrichtenlinks bleiben Links. | Codeprüfung. Ohne eingebettete Telegram-Vorschau bleibt die URL sichtbar. Keine automatische Mitgliedschaft. Private Einladungen nicht live getestet. |
| 10 | Magazinansicht mit Aufmacher, Kategorien, Quelle, Zeit, Übersetzung, Merkliste und Teilen. Vorhandene Sport- und Ermittlungsfeeds bleiben eingebunden. Boxing blieb unverändert. | Teilweise. Parser-Tests mit Testdaten. Bilder nur bei expliziter CC0-Kennzeichnung auf demselben HTTPS-Host. Kein Nachweis, dass aktuelle Feeds solche Bilder liefern. Kein neuer Instagram-Zugriff. Übersetzung umfasst nur gelieferten Text, keine vollständigen externen Webseiten. Länder- und Themenfilter sind heuristisch und ersetzen keine redaktionelle Prüfung. |
| 11 | Glasflächen in Popup-Routen haben eine eigene Deckkraft von 97,5 %. Statische Konturen und Farben folgen dem Design. | Codeprüfung und Rendervergleiche. Nicht jedes Menü in jeder Farb- und Transparenzkombination geprüft. |
| 12 | Football und True Crime unter Boxing mit Haupt- und Kategorieschaltern. Lokale Artikelhinweise bei Aktualisierung und separate Fußball-Erinnerungen. | Schalterlogik getestet. Abruf bei geöffnetem Magazin, Spiel- und Ergebnisabgleich in der jeweiligen Ansicht. Keine neue Hintergrundzustellung. Für laufende Aktualisierung außerhalb der App wird ein autorisierter Backend-Dienst benötigt. |
| 13 | Stories unter User History im Profil statt über der Statusleiste. Eigene Story-Erstellung bleibt erreichbar. | Profil- und Story-Tests mit Testdaten. Keine physische Dynamic-Island-Prüfung. |
| 14 | Profilbilder mit Pfeilen, Zähler, Punkten und Wischgeste bei mehreren Bildern. Kein Fortschrittsstrich über dem Bild. | Codeprüfung und bestehende Profiltests. Sichtbarkeit hängt vom Telegram-Konto ab. |
| 15 | Automatische Chatfarbe aus dem aktuellen Skin. Alte Grundfarben wirken nicht als automatische Hintergrundfarbe. Eigenständige Paletten auch für helle Motive. | Prüfungen für helle und dunkle Designs, beide Glasstile. Persönliche Farben können die Automatik weiter übersteuern. |
| 16 | Privates Chatmenü mit Übersetzung, Design und Sprechblasen. Hintergrund und Sprechblasen können über denselben Chatentwurf geändert werden. | Menütest und lokale Trennung. Gruppen behalten ihre zusätzlichen Funktionen. |
| 17 | Aktueller Lesestatus beim Öffnen, bei Updates und bei Auswahl. Ordneraktion verwendet weiter die vorhandene Telegram-Leselogik. | Tests für Chatzeilen und Lesebestätigungen. Kein Abgleich mit einem zweiten Live-Client. |
| 18 | Zugänge zu lokalen Notizen entfernt. Gespeicherte Notizdaten bleiben bestehen. | Quelltextprüfung. |
| 19 | Story-Medien mit vollständigem TDLib-Download, Dateiprüfung, Zeitlimit, Wiederholen und eigenem Videoplayer mit Ton. Reaktionen und Antworten bleiben erhalten. | Fehler- und Wiederholungstest mit simuliertem Download. Echte Story-Medien, Ton, Codecs und die Ursache des gemeldeten schwarzen Bildes sind auf Geräten noch nicht bestätigt. |
| 20 | Ring startet direkt die erste ungesehene aktive Story. Navigation per Wischen und Pfeilen. Gelesen-Status aus Telegram. | Widget-Tests beider Plattformmodi mit simulierten Telegram-Antworten für Auswahl, Wiederholen und Schließen. |
| 21 | Mehrzeilige Bildbeschreibung und Emoji-Auswahl im bestehenden Anhangsraster. Die Beschreibung wird dem ersten Medium mitgegeben, auch bei Alben. | Codeprüfung. Kein Versand an reale Empfänger. Originalqualität, Timer und Spoiler nutzen die bestehenden unterstützten Kombinationen. |
| 22 | Gelöschte Benutzer anhand des Telegram-Typs, eigener eingefrorener Account anhand des Freeze-Updates. Bei fehlendem Namen neutrale Anzeige. | Test für gelöschte und namenlose Benutzer. Fremde Kontosperren werden nicht aus fehlenden Fotos oder Inhaltseinschränkungen abgeleitet. |
| 23 | Zähler, Alle lösen mit Bestätigung und einzelnes Lösen im Kontextmenü. Prüfung über Nachrichtenrechte, keine Löschmethode. | Einzelnes Lösen mit simulierten Rechten auf beiden Plattformmodi getestet. Sammelaktion und echte Adminrechte noch nicht live geprüft. |
| 24 | Profilbildmitte öffnet das Profil, Ring die Story, restliche Zeile den Chat. | Bestehende Zeilen- und Navigationstests. Trefferflächen auf echten Geräten offen. |
| 25 | Medienraster mit drei Spalten, Zähler, Videolaufzeit, Vollbild und Folgeseiten beim Scrollen. Geschützte Inhalte werden nicht vorab enthüllt. | Zwei Widget-Tests für Raster, Dauer und unterbliebenen Videodownload. Keine Lastmessung mit großen realen Archiven. |
| 26 | 13 zusätzliche Motive mit IDs f62–f74, eigenen Paletten und Vorschauen. | SHA-256 aller 13 JPEGs mit der ZIP abgeglichen. Gemeinsame Flutter-Oberfläche mit beiden Plattformmodi, Stilen und zwei Formaten verglichen. |

## Testgrenzen

Flutter-Plattformmodi sind keine physischen Geräte. Ein echter Update-Vorgang über die installierte Version, erhaltene Sitzungen nach diesem Vorgang, Live-Daten aus Telegram, Hintergrundzustellung, Video-Ton und der Speicherverbrauch im Langzeitbetrieb wurden nicht auf einem iPhone oder Android-Gerät geprüft. Keine Freigabe als vollständig auf Geräten validierte Version.

## Gerenderte Testansichten

Die Bilder stammen aus Flutter-Widget-Tests mit Testkonten und lokalen Motiven. Sie enthalten keine persönlichen Chats. Links ist Pampas Luxury in Luxury 3D, rechts Dark Raven in Soft Glass Clean. Die Auswahl der Plattform beeinflusst die appinterne Optik in den verglichenen Szenen nicht.

| Luxury 3D | Soft Glass Clean |
|---|---|
| ![Vorschau mit Pampas Luxury](docs/0.2.2/paper-luxury.png) | ![Vorschau mit Dark Raven](docs/0.2.2/paper-soft.png) |
| ![Privates Menü mit Pampas Luxury](docs/0.2.2/dropdown-luxury.png) | ![Privates Menü mit Dark Raven](docs/0.2.2/dropdown-soft.png) |
| ![Galerie mit Eingabefeld](docs/0.2.2/photo-luxury.png) | ![Galerie mit Eingabefeld im matten Stil](docs/0.2.2/photo-soft.png) |

Die 13 Motive wurden in zwei Stilen bei 360 × 640 und 430 × 932 logischen Pixeln mit jeweils beiden Plattformvorgaben gerendert. Zusätzlich wurden zwei Katalogansichten sowie Designmenü, Hintergrundauswahl, Football- und True-Crime-Einstellungen, Chat, Drei-Punkte-Menü und Bildauswahl in beiden Stilen verglichen. Alle 68 Plattformpaare waren im RGBA-Vergleich identisch und nach drei Sekunden im Vergleichsbild unverändert. Das belegt die getesteten Zustände, keine umfassende Animations- oder Geräteprüfung.

## Nachrichtenquellen und Live-Grenzen

Alle sieben konfigurierten XML-Quellen waren bei einer HTTPS-Stichprobe aus der Build-Umgebung abrufbar. Ein zusätzlicher Flutter-Test hat die heruntergeladenen Antworten mit dem App-Parser verarbeitet. Vor der quellenübergreifenden Deduplizierung blieben 81 Artikel bei BBC Sport, 21 bei Sportschau, 20 bei kicker, 20 bei Sky Sports, zwei bei Polizeipresse und jeweils einer bei Serious Fraud Office und National Crime Agency. Kein Bild erfüllte in dieser Stichprobe die integrierte Freigabeprüfung. Die Karten zeigen dann den Text ohne Ersatzbilder. Das ist keine Prüfung des laufenden Abrufs auf einem Mobilgerät. Für zusätzliche Bildquellen werden belastbare Nutzungsrechte und ein dokumentierter Abrufweg benötigt.

## Build und Installation

Quellstand `86dc0cb` auf Basis von `abad03c`. Flutter-Analyse ohne Beanstandungen. Lokal bestanden 221 Tests im Gesamtlauf und vier ergänzende Tests für den direkten Story-Einstieg und das Lösen einer einzelnen Anheftung. Zusätzlich liefen die oben beschriebenen separaten Render- und Feedprüfungen. Nach der Korrektur des Farbnamens im Raster und der überflüssigen Aktualisierung beim Schließen einer Story wurden die betroffenen Prüfungen erneut durchgeführt.

Die Builds für [Android](https://github.com/tnttommyf/mancAgram/actions/runs/51364279309) und [iOS](https://github.com/tnttommyf/mancAgram/actions/runs/51364271416) waren erfolgreich. Beide Pakete verwenden weiterhin `com.mancagram.app` und enthalten Version 0.2.2 mit Buildnummer 19. Alle bisherigen Motive, 20 Chathintergründe, acht Töne und die Originaldateien einschließlich Logo sind gegenüber den Paketen von 0.2.1 bytegleich. Die 97 Dateien des Szenenordners wurden in beiden Paketen mit dem Quellstand verglichen.

Die APK wurde mit dem bisherigen Zertifikat signiert. Der Zertifikatsfingerabdruck wurde in beiden Versionen verglichen und stimmt überein. Android v2 und v3 sind verifiziert. Die IPA ist ohne Apple-Signatur gebaut. Für die Installation als Update dieselbe Apple-Identität, dasselbe Team und die bisher verwendete effektive Bundle-ID beibehalten. Die alte Installation nicht löschen. Bei einer Aufforderung zur Deinstallation den Vorgang abbrechen und die Signatur prüfen.

Beide veröffentlichten AES-256-ZIPs wurden erneut heruntergeladen, entschlüsselt und die enthaltenen Dateien mit den geprüften Paketen byteweise verglichen. Die Passwörter werden getrennt mitgeteilt.

| Download | SHA-256 des ZIP-Archivs |
|---|---|
| [APK für Android](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-android/mancAgram-0.2.2.apk.zip) | `49241798dd8d922f1eeb374ab0a37b3dfabbe9967cb72d91779997343562d6b9` |
| [IPA zur lokalen Signierung](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-ios/mancAgram-0.2.2.ipa.zip) | `4f5ffbab6e3881e6a031006dc2b154c3c8b8ec394af1b8dfa1f782f7b698b3f3` |
