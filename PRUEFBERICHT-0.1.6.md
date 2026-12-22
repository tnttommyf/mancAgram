# mancAgram 0.1.6 · Build 12

Der funktionierende Anmeldestand von Build 11 ist als `v0.1.5-build11-stable` gesichert. Die Dateien für Anmeldung, Android-Codezustellung und Kontoverwaltung sind gegenüber dieser Marke unverändert. TDLib erhält die neue Versionsnummer. Ein neu eingerichtetes Konto ohne gespeicherte Einstellungen startet mit Crystal Glass.

## Bedienung

- Vom linken Rand nach rechts gelangt man interaktiv zurück. Auch ein ausreichend weiter Rechtswisch über eine Nachricht öffnet wieder die vorherige Übersicht. Zum Antworten über die Nachricht nach links wischen. TDLib prüft, ob die Nachricht eine Antwort zulässt.
- Der kleine Pfeil links oberhalb der Tastatur entfernt den Eingabefokus. Der rechte Pfeil im Verlauf führt zum neuesten Beitrag. Bei nach oben gescrolltem Verlauf hält die App neue Eingänge bis zur Rückkehr nach unten zurück und zählt sie. Die aktuelle Fassung öffnet reguläre Chats beim neuesten Beitrag. Ein Benachrichtigungstipp führt stattdessen zum betreffenden Beitrag.
- Per Tipp auf ein Zitat lädt die App im selben Chat den Verlauf bis zur Originalnachricht nach und markiert sie kurz. Bei sehr alten Nachrichten kann das mehrere Abrufe erfordern. Zitate aus anderen Chats verwenden die separate Kontextansicht. Die Übersetzung und die Rückkehr zum Original befinden sich am Übersetzungssymbol neben dem Profilbild.
- Die kompakte Dateikarte lädt nach Berechtigungsprüfung bei Telegram. Android bietet die systemeigene Speicherortwahl und anschließend eine passende App an. iOS verwendet den Teilen-Dialog einschließlich „In Dateien sichern“. Es wird keine App automatisch installiert. Ohne passende Anwendung bleibt die gespeicherte Datei nutzbar. Die Dateiauswahl erkennt auch APK- und IPA-Container anhand ihrer ZIP-Kennung. Das ist keine Prüfung fremder Signaturen. Bestehende Schutzmaßnahmen für Fotos und Videos bleiben erhalten.
- Sticker werden ohne Blase gezeigt. Bild- und Videovorschauen orientieren sich an der tatsächlich verfügbaren Verlaufshöhe. Der Medienbetrachter wechselt zwischen geladenen Fotos und Videos. Videos starten erst auf Play. Verdeckte oder geheime Inhalte werden nicht ungefragt in den Bildlauf aufgenommen.
- Im Bereich Designs stellt der bestätigte Reset die Crystal-Glass-Oberfläche mit Luxury 3D und Glaskugeln wieder her. Lokale Chatzuordnungen dieses Kontos werden entfernt. Gespeicherte Designkombinationen, Ordner, Pins, Benachrichtigungs- und Privatsphäreeinstellungen bleiben erhalten.
- Alle 32 JPEG-Dateien des letzten Archivs wurden bytegleich eingebunden. Die Auflösung der gelieferten Motive beträgt 360 × 640 Pixel. Auf hochauflösenden Geräten kann die Darstellung weicher wirken. Die Motive werden proportional bildschirmfüllend skaliert. Je nach Bildschirmformat können Ränder entfallen. Kein Name, keine Nachricht und keine Bedienelemente wurden in die Bilder eingefügt.
- „Niemand“ ersetzt nach Bestätigung auch bestehende Ausnahmen durch Telegram RestrictAll. „Nur ausgewählte Personen“ erlaubt die gewählten IDs vor der abschließenden Sperrregel. Die App prüft vor dem Speichern auf zwischenzeitliche Änderungen und liest die Regeln erneut aus. Telegram kann weiterhin ungefähre Präsenzinformationen zeigen.
- Vorschauen unter Einstellungen → Benachrichtigungen & Töne → Vorschau bewusst einschalten. Die App berücksichtigt Telegram-Regeln, App-Sperre, geheime Chats und selbstlöschende Inhalte. Gruppen zeigen verfügbare Absendernamen vor dem Nachrichtentext. Betriebssysteme entscheiden über den Sperrbildschirm. Die Voraussetzungen für Push und Hintergrundbetrieb bleiben wie in Build 11.

## Testgrenzen

Flutter-Tests verwenden kontrollierte Telegram-Antworten und nachgebildete Systemkanäle. Der Bildvergleich läuft im gleichen Flutter-Testsystem auf zwei simulierten Plattformen. Das prüft keine herstellerspezifischen Schriften, Tastaturen oder Systemdialoge. Der separate Telegram-Registrierungstest fordert ohne Benutzerkonto einen kurzlebigen Token an.

Keine Anmeldung in persönlichen Konten, keine Änderung echter Telegram-Privatsphäreregeln und kein Versand an echte Empfänger. Nicht auf physischen Geräten geprüft wurden das Update über die vorhandene App, Sitzungserhalt, a-Shell mini und AltLoad, plattformübergreifende Lesebestätigungen, reale Push-Zustellung, Haptik und die Übergabe an installierte Dateibetrachter. Die iPhone-IPA muss mit derselben Identität wie bisher lokal signiert werden. Bestehende Apps nicht deinstallieren.

## Designs und Hintergründe

Unter Einstellungen gibt es einen gemeinsamen Einstieg „Designs“. Die Suche führt weiterhin direkt zu den Unterpunkten. „Chat-Hintergründe“ gilt ausschließlich hinter Nachrichten. „Hintergrund der Chatliste“ hat einen separaten Speicherbereich für Motiv, Intensität, Farbe und Abdunklung. Bei der Auswahl eines gespeicherten App-Designs bleiben der aktuelle Nachrichtenhintergrund und seine Grundfarbe bestehen. Alte gespeicherte Kombinationen werden bei diesem Update nicht umgeschrieben. Nur der bestätigte globale Reset setzt beide Bereiche gemeinsam zurück.

## Lokale Prüfung

Flutter-Analyse ohne Befunde. Alle 126 Tests bestanden. Zusätzlich wurde der Bildvergleich um das neue Designmenü erweitert und zusammen mit den zwei Menü- und Hintergrundtests erneut erfolgreich ausgeführt. Der Vergleich umfasst 122 Bildpaare bei identischer Bildschirmgröße, darunter 48 Full-Cover-Motive und ein Standardmotiv in beiden Oberflächenstilen sowie sechs Ansichten in Hell und Dunkel mit beiden Stilen. Die Tests prüfen unter anderem die Erreichbarkeit der Unterpunkte über die Suche, das getrennte Speichern und Laden der Hintergrundmotive und den Rückfall auf private, Gruppen- und App-Motive.

## Chatübersicht

Alle Ordner verwenden dieselbe Zeile. Schriftgrößen vor Systemskalierung in logischen Pixeln sind 17 für den fett gedruckten Titel, 14 für den aufgelösten Gruppenabsender, 13 für die abgeschwächte Vorschau und 11 für die Zeit. Bei Privat- und Kanalnachrichten entfällt die Absenderzeile. Stummschaltung, Erwähnungen, Emoji-Status und Lesestatus stammen aus verfügbaren TDLib-Daten. Der Test bei 320 logischen Pixeln Breite prüft die Hierarchie, Statusänderungen, lange Titel, Zähler und Tippgesten. Der Bildvergleich enthält eine Gruppenzeile mit Erwähnung und Stummschaltung. Ein Abgleich mit einem separaten Referenzbild der Chatübersicht und echten Telegram-Statusstickern auf Geräten steht aus.
