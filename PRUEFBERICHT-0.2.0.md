# mancAgram 0.2.0 · Build 17

## Änderungen

- Lokale Sprechblasenfarben und getrennte Transparenz für beide Richtungen. Die Kontodaten bleiben unter dem bisherigen lokalen Schlüssel aus Kontoplatz und Telegram-ID. Explizite Chatwerte bleiben auch dann unabhängig, wenn sie bei der Auswahl der globalen Farbe entsprechen. Es wird kein Telegram-Chatdesign an andere Teilnehmer übertragen.
- Statische Umrandungen, Reflexionen und Live-Vorschauen. Die acht gelieferten Originale sind ausschließlich Chat-Hintergründe. Amethyst Dreams, Pink Elegance und Ocean Luxury fehlen bis zur Lieferung der Originale.
- Die Büroklammer öffnet ein verschiebbares Galerie-Fenster. Android fragt dafür bei Bedarf auch nach Videozugriff. Bilder werden neu aus den Bildpunkten erstellt. Die bestehende Videobereinigung bleibt vorgeschaltet. Nicht sicher verarbeitbare Medien sollen nicht gesendet werden.
- Neuer Chat über den Schreibstift. Lokaler Kontaktfilter und ausdrückliche Suche auf Telegram nach Benutzername oder Telefonnummer, soweit Telegram die Person finden lässt.
- Einzeln kopierbare Benutzernamen und IDs aus Telegram-Verlinkungen. Nachrichtenlinks über Telegram. Herz und @ springen zu ungelesenen Ereignissen, langes Drücken setzt nur die jeweilige Ereignisart über TDLib zurück. Der Herzzähler zählt Nachrichten mit ungelesenen Reaktionen.
- Tatsächliche Anheftungsereignisse öffnen über die Systemzeile das Original. Wenn Telegram keine Person nennt, erscheint der verfügbare Absender oder ein neutraler Hinweis.
- Eigene archivierte Stories und fremde Profil-Stories werden getrennt über Telegram geladen. Keine Rekonstruktion abgelaufener fremder Stories.
- App-Symbolzähler in den appseitigen Meldungen deaktiviert. iOS setzt den Zähler beim Start, Aktivieren und bei verarbeiteten Hintergrundmeldungen zurück. Android verwendet Kanäle ohne App-Symbolzähler und versucht, alte aktive Meldungen geräuschlos umzustellen. Die Nachrichtenanzahl in der App bleibt erhalten.

## Prüfung und Grenzen

Flutter-Analyse ohne Befund. Lokal bestanden 177 Tests im Gesamtlauf. Danach bestanden fünf Tests für Benutzerlinks und vier Tests für Anheftungen. Die Tests verwenden simulierte Antworten für Telegram, Gerätespeicher und Galerie. Der Kontotest lädt zwei Identitäten nacheinander im selben Kontoplatz und prüft die gespeicherten Werte nach erneuter Initialisierung. Die gemeldete geräteübergreifende Übertragung ließ sich damit nicht reproduzieren.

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
