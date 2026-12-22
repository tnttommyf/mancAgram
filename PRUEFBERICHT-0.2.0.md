# mancAgram 0.2.0 · Build 17

## Änderungen

- Lokale Sprechblasenfarben und getrennte Transparenz für beide Richtungen. Die Kontodaten bleiben unter dem bisherigen lokalen Schlüssel aus Kontoplatz und Telegram-ID. Explizite Chatwerte bleiben auch dann unabhängig, wenn sie bei der Auswahl der globalen Farbe entsprechen. Es wird kein Telegram-Chatdesign an andere Teilnehmer übertragen.
- Statische Umrandungen, Reflexionen und Live-Vorschauen. Die acht ersten und fünf weiteren Chat-Hintergründe erscheinen ausschließlich im Nachrichtenbereich. Amethyst Dreams, Pink Elegance und Ocean Luxury fehlen bis zur Lieferung der Originale.
- Die Büroklammer öffnet ein verschiebbares Galerie-Fenster. Android fragt dafür bei Bedarf auch nach Videozugriff. Bilder werden neu aus den Bildpunkten erstellt. Die bestehende Videobereinigung bleibt vorgeschaltet. Nicht sicher verarbeitbare Medien sollen nicht gesendet werden.
- Neuer Chat über den Schreibstift. Lokaler Kontaktfilter und ausdrückliche Suche auf Telegram nach Benutzername oder Telefonnummer, soweit Telegram die Person finden lässt.
- Einzeln kopierbare Benutzernamen und IDs aus Telegram-Verlinkungen. Nachrichtenlinks über Telegram. Herz und @ springen zu ungelesenen Ereignissen, langes Drücken setzt nur die jeweilige Ereignisart über TDLib zurück. Der Herzzähler zählt Nachrichten mit ungelesenen Reaktionen.
- Tatsächliche Anheftungsereignisse öffnen über die Systemzeile das Original. Wenn Telegram keine Person nennt, erscheint der verfügbare Absender oder ein neutraler Hinweis.
- Eigene archivierte Stories und fremde Profil-Stories werden getrennt über Telegram geladen. Keine Rekonstruktion abgelaufener fremder Stories.
- App-Symbolzähler in den appseitigen Meldungen deaktiviert. iOS setzt den Zähler beim Start, Aktivieren und bei verarbeiteten Hintergrundmeldungen zurück. Android verwendet Kanäle ohne App-Symbolzähler und versucht, alte aktive Meldungen geräuschlos umzustellen. Die Nachrichtenanzahl in der App bleibt erhalten.

- Beim Öffnen einer Benachrichtigung bleibt das Ziel bis zur Navigation im passenden Konto vorgemerkt. Der Chat lädt über TDLib auch über die lokale Seite hinaus nach, prüft leere oder doppelte Seitengrenzen erneut und füllt den Bildschirm nach dem Sprung weiter auf.
- Bei geerbten Telegram-Tönen entscheidet jetzt das Feld `use_default_sound` über die Verwendung des Kategorietons. Eine ungenutzte lokale Ton-ID 0 unterdrückt ihn dann nicht mehr. Explizit lautlose Nachrichten und deaktivierte Töne werden weiterhin berücksichtigt. Die bestehende Sonderregel für Admin-Alarme bleibt erhalten. Individuelle Chat-Töne haben Vorrang vor den Kategorietönen.
- iOS erhält die acht kurzen WAV-Töne direkt im App-Paket. Android verwendet die Raw-Ressourcen und Kanäle mit hoher Wichtigkeit für Nachrichten. Der getrennte Diensthinweis bleibt lautlos. Die Tonvorschau hat keine Schleife.

## Design-Erweiterung

- Die sieben neuen Full-Cover-Motive sind Egyptian Empire, Candy Palace, White Tiger, Galaxy Edition, Halloween Night, Mystic Wolf und Golden Butterfly. Mystic Wolves bleibt separat erhalten. Die Hauptmotive bestimmen die Mindesthöhe über der Suche. Je nach Bildschirm und Motiv weicht diese Höhe vom Richtwert 20 % ab, damit das Motiv vollständig bleibt. Auf breiten Bildschirmen können seitlich die Designfarben sichtbar sein.
- Unter Chat-Hintergrund → Luxury stehen zusätzlich Ruby Roses, Royal Peacock, Frozen Diamonds, Golden Lion und Lavender Luxury zur Verfügung. Alle zwölf WebP-Dateien sind bytegleich mit den gelieferten Originalen.
- 54 weitere Bildpaare aus Flutter mit Testdaten stimmen pixelgenau zwischen den beiden Plattformkonfigurationen überein. Je Stil wurden alle sieben Chatübersichten bei 360 × 640, 375 × 812 und 430 × 932 logischen Pixeln geprüft, dazu die fünf Chat-Hintergründe und eine Übersicht der Vorschaukarten. Bei der Wiederholung nach drei Sekunden gab es keine Bildänderung. Die Übersicht zeigt die Vorschaukarten für den Vergleich in einem eigenen Testraster.

## Prüfung und Grenzen

Die Benachrichtigungstests prüfen die an die Plattform-Plugins übergebenen Werte, das Öffnen des Chats und das Laden bei veraltetem oder sehr kurzem Zwischenspeicher. Sie können keinen Lautsprecher testen. Alle acht PCM-Dateien enthalten ein Signal und dauern höchstens eine Sekunde.

Für iOS setzt echte APNs-Zustellung eine passende lokale Signierung mit Push-Berechtigung voraus. Direkt von iOS angezeigte Nachrichten hängen vom APNs-Feld `aps.sound` des Absenders ab. Die App kann dieses Feld bei beendetem Prozess nicht nachträglich setzen. Android nutzt den bestehenden TDLib-Dienst, der nach einem vollständigen Stopp nicht selbst neu startet. Auf beiden Systemen haben Benachrichtigungsrechte, Systemlautstärke, Fokus und stummgeschaltete Systemkanäle Vorrang. Ein Test im Vordergrund, im Hintergrund, bei gesperrtem Bildschirm und nach Beenden der App steht auf beiden Geräten aus.

Flutter-Analyse ohne Befund. Lokal bestanden alle 200 Tests im Gesamtlauf, einschließlich der Tests für Benutzerlinks, Anheftungen, Benachrichtigungstöne und Chatverlauf. Die Tests verwenden simulierte Antworten für Telegram, Gerätespeicher und Galerie. Der Kontotest lädt zwei Identitäten nacheinander im selben Kontoplatz und prüft die gespeicherten Werte nach erneuter Initialisierung. Die gemeldete geräteübergreifende Übertragung ließ sich damit nicht reproduzieren.

14 Bildpaare aus echten Flutter-Komponenten mit Testdaten bei dreifacher Pixeldichte stimmten zwischen iOS- und Android-Konfiguration überein. Nach drei Sekunden waren die statischen Ansichten unverändert. Die Galerie verwendet für den Test öffentliche Motive.

Keine Installation auf echten Geräten, keine Live-Konten, keine Zustellungs- oder Gerätespeichertests auf echter Hardware. Nicht überprüft sind die native Auswahl aus lokalen und Cloud-Alben, der Versand realer Dateien sowie die Metadaten konkreter Gerätedateien, echte Benachrichtigungen, Ton und Vibration. Die App hat keine vollständige Kontrolle über herstellerspezifische Android-Launcher oder direkt vom Betriebssystem dargestellte APNs-Nachrichten. Bei bereits erteilter iOS-Badge-Berechtigung kann das System weiterhin externe Badge-Werte anzeigen. Das iPhone-Paket benötigt lokale Signierung mit derselben Identität wie bisher.

| Testansicht | Soft Glass | Luxury 3D |
| --- | --- | --- |
| Übersicht | ![soft](docs/0.2.0/home-soft.png) |![luxury](docs/0.2.0/home-luxury.png) |
| Chat | ![soft](docs/0.2.0/room-soft.png) |![luxury](docs/0.2.0/room-luxury.png) |
| Galerie | ![soft](docs/0.2.0/photo-soft.png) |![luxury](docs/0.2.0/photo-luxury.png) |
| Hintergründe | ![soft](docs/0.2.0/paper-soft.png) |![luxury](docs/0.2.0/paper-luxury.png) |
| Umrandungen | ![soft](docs/0.2.0/border-soft.png) |![luxury](docs/0.2.0/border-luxury.png) |
| Sprechblasen | ![soft](docs/0.2.0/bubble-soft.png) |![luxury](docs/0.2.0/bubble-luxury.png) |
| Transparenz | ![soft](docs/0.2.0/transparency-soft.png) |![luxury](docs/0.2.0/transparency-luxury.png) |
| Neue Vorschaukarten | ![soft](docs/0.2.0/collection-soft.png) |![luxury](docs/0.2.0/collection-luxury.png) |
| Royal Peacock | ![soft](docs/0.2.0/peacock-soft.png) |![luxury](docs/0.2.0/peacock-luxury.png) |
