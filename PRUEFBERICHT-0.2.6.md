# mancAgram 0.2.6 · Build 24

Grundlage ist Version 0.2.5, Build 23. Die folgenden Punkte gelten für den gemeinsamen Flutter-Client auf iOS und Android. Die Plattformen lesen die installierte Versionsnummer jeweils über ihre eigene Systemschnittstelle.

## Umsetzung und Kontrollen

| Bereich | Ergebnis | Grenzen |
| --- | --- | --- |
| Online-Status | Das bisherige Profil übernahm den Zeitstempel im Nutzerobjekt auch beim eigenen Konto direkt. Jetzt fragt es die Telegram-Regeln für die Sichtbarkeit ab und reagiert auf Änderungen sowie auf die Rückkehr aus dem Hintergrund. Im eigenen Profil ist die genaue Angabe nur bei uneingeschränkter Freigabe sichtbar. Bei Kontakten, Ausnahmen, „Niemand“ oder fehlender eindeutiger Antwort erscheint „Zuletzt online verborgen“. Die App ändert dabei keine Telegram-Regel. | Mit simulierten TDLib-Antworten einschließlich geänderter Freigaben getestet. Das fremde Profil liest den von TDLib gelieferten Status ohne Rückgriff auf den lokalen Nutzer-Cache der App. TDLib kann selbst Daten zwischenspeichern. Kein Nachweis mit Live-Konten. |
| Profilbanner | Langes Drücken auf den eigenen Banner öffnet die Auswahl für Änderung, Entfernung und Abbruch. Ohne Bild ist Hinzufügen im oberen Verlauf möglich. Ändern führt zum Galerieaufruf und Ausschnitt. Über Designs und über „Mein Profil“ bleibt der Editor erreichbar. | Menüs mit und ohne Bild, Abbruch und fremdes Profil ohne Bearbeitung geprüft. In zwei zusätzlichen Flutter-Tests führte langes Drücken über eine simulierte Galerie zum Zoomregler. Der Ausschnitt wurde als JPEG im temporären Verzeichnis gespeichert, nach erneutem Aufbau des Profils geladen und über das Menü gelöscht. Kein realer Systemdialog oder Schreib- und Löschtest auf einem Telefon. |
| Profilaufbau | Gemeinsamer Kopf mit statisch gezeichneten Metallic-Linien, Lichtpunkten, überlappendem Foto, Name, Benutzername und rahmenlosem Status. Telefon nur im eigenen Profil, ID und Kopieren, QR-Code und vollständige Bio mit ausgeschriebenen, verlinkten Zielen. Die Profilfarben bleiben unter Designs erhalten. | Vorlage visuell mit der Flutter-Ausgabe verglichen. Dynamische Daten und persönliche Farben ändern die Darstellung. Die Vorlage selbst und ihre privaten Inhalte sind nicht eingebunden. Lange Bios mit Absätzen, Emojis und langem Link bei 320 logischen Pixeln geprüft. Die Bearbeitung behält die TDLib-Abfrage des Limits und die bisherige Obergrenze von 200 bei. |
| Owner Dashboard | Nur für das bisher verifizierte Owner-Konto. Blitz-Status, Downloads, iOS und Android, App-Version und App-Entwicklung. Die entfernten Statistikzeilen ändern keine gespeicherten Daten. | Lokale Prüfung mit simuliertem Owner-Konto, fehlender Sitzungsbereitschaft und Kontowechsel. Ohne Blitz bleiben die Kennzahlen offen. |
| Öffentliche App-Informationen | Unter True Crime stehen Versionsnummer und Projektgeschichte als zentrierter Text mit dem vorgegebenen Wortlaut. iOS liest CFBundleShortVersionString und Android versionName. | Die Flutter-Tests geben eine abweichende Testversion über den Systemkanal vor und prüfen alle Absätze. Das öffentliche Layout folgt der Textvorgabe. Die nachgereichte ZIP enthielt nur die Profilvorlage. |
| Full-Cover | Chocolate Bakery, Pink Neon Love, Black Pink Butterfly, Rustic Wood und Muhammad Ali – The Greatest verwenden die IDs f85 bis f89. Alle fünf JPEGs wurden bytegenau mit der ZIP verglichen. Eigene Farbpaletten und Bildbereiche halten die Hauptmotive bei der geprüften Größe oberhalb der Suche. | Tests für alle fünf Paletten, die lokale Wiederherstellung aus gespeicherten Einstellungen und die Erhaltung individueller Chatfarben. Kein vollständiger Neustart auf Hardware. |
| Änderungsschutz | Keine neuen Dienste, kein Bot und keine Änderung an Blitz, Push, Anmeldung oder den drei Nachrichtenbereichen. Profilbanner und Profilfarben bleiben lokal. | Die früher dokumentierten externen Voraussetzungen für APNs und die gemeinsame Profilfreigabe bleiben bestehen. |

## Optischer Vergleich

Flutter-Aufnahmen mit Testprofilen bei 375 × 812 logischen Pixeln. Die 13 geprüften Paare umfassen eigene und fremde Profile, Bannerkomponenten, App-Informationen sowie fünf Chatübersichten. Der Vergleich unter beiden Plattformprofilen und die erneute Ausgabe nach drei Sekunden ergaben jeweils identische Pixel. Die Versionsschnittstelle wurde für die Aufnahme simuliert. Die Bilder sind keine Aufnahmen von physischen Geräten.

| Ansicht | Luxury 3D | Soft Glass |
| --- | --- | --- |
| Eigenes Profil | ![Dunkel](docs/0.2.6/own-false.png) | ![Hell](docs/0.2.6/own-true.png) |
| Anderes Profil | ![Dunkel](docs/0.2.6/profile-false.png) | ![Hell](docs/0.2.6/profile-true.png) |
| App-Informationen | ![Dunkel](docs/0.2.6/info-false.png) | ![Hell](docs/0.2.6/info-true.png) |

| Chocolate Bakery | Pink Neon Love | Black Pink Butterfly | Rustic Wood | Muhammad Ali – The Greatest |
| --- | --- | --- | --- | --- |
| ![Chocolate Bakery](docs/0.2.6/art-f85.png) | ![Pink Neon Love](docs/0.2.6/art-f86.png) | ![Black Pink Butterfly](docs/0.2.6/art-f87.png) | ![Rustic Wood](docs/0.2.6/art-f88.png) | ![Muhammad Ali](docs/0.2.6/art-f89.png) |

## Paketprüfung und Installation

Die Flutter-Analyse meldete keine Befunde. Nachdem die Katalogprüfung auf die fünf zusätzlichen Motive angepasst wurde, bestanden alle 270 Tests einschließlich der Anmelde- und Plattformvergleiche. Der Linux-Build wiederholte die Tests erfolgreich. Die getrennten visuellen Vergleiche, der lokale Owner-Test und die beiden Tests zur Bannerbearbeitung ergänzen diesen Lauf.

[Android](https://github.com/tnttommyf/mancAgram/actions/runs/51476404236) und [iOS](https://github.com/tnttommyf/mancAgram/actions/runs/51476399218) wurden aus [demselben Quellstand](https://github.com/tnttommyf/mancAgram/commit/64662c6e23e805f3ede91b92aeba978c435b6035) erstellt. Beide tragen die Kennung `com.mancagram.app` und die Version 0.2.6, Build 24. Der native Versionskanal ist in beiden Binärpaketen enthalten. Alle bisherigen Motive, 26 Hintergründe, acht Töne und das Logo stimmen bytegenau mit 0.2.5 überein. Alle 112 Bilddateien des Motivordners wurden gegen den Quellstand geprüft.

- **Android** hat dasselbe Signaturzertifikat wie 0.2.5. Die Signaturen v2 und v3 wurden geprüft. Der Versionscode ist von 23 auf 24 gestiegen.
- **iOS** benötigt ab iOS 15 die bisherige lokale Signierung. Dasselbe Apple-Team und die gleiche effektive Bundle-ID wie bei der installierten App verwenden. Falls das Werkzeug eine Löschung verlangt, abbrechen und die Signierung prüfen.
- **Beide Downloads** wurden erneut vollständig abgerufen und mit den lokalen Archiven verglichen. 7-Zip und ein zweiter Entpacker lieferten die geprüften Originalpakete. Für die APK wird ein Entpacker mit AES und ZIP-LZMA benötigt.
- **Nicht geprüft** wurden die Installation auf echten Geräten, der Datenerhalt bei einem realen Update und Neustart, der Abruf gegen Live-Telegram-Konten, die Anmeldung mit echtem Code und die nachträgliche iOS-Signierung. Die Tests ersetzen keinen Gerätenachweis.

| Download | SHA-256 des verschlüsselten Archivs |
| --- | --- |
| [iOS](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-ios/mancAgram-0.2.6.ipa.zip) | `b7b795656aa9796fd0c36d7dee3d25526b9697c2c408080308fd991d87f5efc1` |
| [Android](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-android/mancAgram-0.2.6.apk.zip) | `862c00c94b8339e28ec47d57ca96b303c2617d2a418814045d4d4a6624681d08` |
