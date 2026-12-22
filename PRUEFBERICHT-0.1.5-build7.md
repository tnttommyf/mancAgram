# mancAgram 0.1.5 · Build 7

[Quellstand 3a67a62](https://github.com/tnttommyf/mancAgram/tree/3a67a6262edf59e761ef3ef50e95b8797ffe3eac) ergänzt [Build 6](PRUEFBERICHT-0.1.5.md). Die Anmeldelogik, Kontenablage und Schlüsselverwaltung blieben unverändert. Dieses Update enthält keine Lösch- oder Migrationsroutine für Sitzungen oder Einstellungen.

## Medien und Datenschutz

- Die App fragt keinen Standort ab. Die Weiterleitung von Telegram-Standort- und Ortsnachrichten aus der Chatansicht wird blockiert. Im Anhangsmenü gibt es keine Ortsfreigabe. Die systemeigene Medienauswahl kann weiterhin Optionen des Betriebssystems zeigen.
- Fotos werden aus dekodierten Pixeln neu erzeugt. Bei Originalqualität und als Datei verwendet die App PNG in Originalabmessungen, soweit der Decoder und das Speicherlimit dies erlauben. Das kann die Dateien vergrößern. Farbprofile, HDR und Zusatzdaten bleiben nicht zwingend erhalten.
- Lokale Videos aus Galerie, Dateiauswahl und Story-Erstellung durchlaufen einen nativen Export der Bild- und Tonspuren in einen neuen MP4-Container. Android verwendet MediaExtractor und MediaMuxer für AVC/HEVC und gegebenenfalls AAC. iOS verwendet AVFoundation im Passthrough-Modus. Eine zusätzliche Prüfung verwirft unerwartete Containerstrukturen und überschreibt unter anderem Benutzer- und Ortsmetadaten. Bei Fehlern gibt es keinen Rückgriff auf das Original.
- Nicht erkannte Dateien, mehrteilige Bildanimationen und nicht unterstützte Medien können abgewiesen werden. Auch einzelne Audiodateien in MP4-Containern können betroffen sein. Bestehende Telegram-Sticker und GIFs werden über ihre Telegram-Dateikennung versendet.
- Die Prüfung bezieht sich auf Medienmetadaten bei lokalen Uploads. Sie entfernt weder sichtbare Bildinhalte noch im Ton gesprochene Ortsangaben. Sie durchsucht keine eingebetteten Dateien in Dokumenten oder Archiven und garantiert keine Erkennung von proprietären Daten im komprimierten Bitstrom. Rein serverseitige Telegram-Weiterleitungen laden keine lokalen Dateien hoch und bearbeiten die vorhandenen Telegram-Dateien nicht. Netzwerkverbindungen bleiben für Telegram und Netzbetreiber erkennbar.

## Nachrichten

Die Chatliste zeigt die lokale Uhrzeit, bei den letzten sechs zurückliegenden Kalendertagen den Wochentag und bei weiter zurückliegenden Nachrichten das Datum. Fehlende Zeitstempel bleiben leer. Ausgehende Nachrichten verwenden den TDLib-Versandstatus und die gemeldete Lesegrenze des Chats. Blaue Haken kennzeichnen keine vollständige Leserliste einer Gruppe. Bei Kanälen wird aus der Lesegrenze keine Lesebestätigung abgeleitet.

**Gelesen von** erscheint bei eigenen Gruppennachrichten. Nur wenn TDLib über messageProperties.can_get_viewers den Zugriff erlaubt, wird getMessageViewers aufgerufen. Die App hat kein eigenes Größenlimit. Telegram beschränkt die Auskunft insbesondere nach Alter der Nachricht und Gruppe. Bei Sprach- und Videonachrichten im Rundformat zählt Telegram nur Personen, die den Inhalt geöffnet haben. Die Liste enthält nur gemeldete Nutzer und verfügbare Zeitangaben. Fehlende Berechtigungen und Ladefehler haben getrennte Hinweise.

## Gestaltung

Das Paket mit 16 Motiven ersetzt die elf vorherigen Vorlagen. Elf Designs verwenden ausschließlich die dekorativen oberen und unteren Ausschnitte mit farblich abgestimmter Mitte. Dadurch entfallen die eingebrannten Beispielchats, allerdings auch Teile der Szenerie. Mystic Wolves, Cherry Luxury 18+, White Rose, Fire & Ice und Liquid Silver verwenden jeweils eine durchgehende WebP-Datei. Je nach Bildschirmformat verändert sich deren Seitenverhältnis. Insgesamt stehen 35 öffentliche Designs für die App und für berechtigte Gruppen zur Verfügung. Die Rollenkontrolle bei der Gruppenzuweisung bleibt erhalten. Das private Lisa-Motiv ist weiterhin gesperrt. Es enthält keine gebündelten Familienbilder.

## Tests und Grenzen

- Flutter-Analyse ohne Beanstandungen. 89 Projekttests bestanden, darunter die Chatansicht mit kontrollierten Telegram-Antworten, beide Oberflächenstile bei Gruppenzuweisungen, Hell- und Dunkeldarstellung, Datum, Versandstatus, Zugriff auf Leserlisten, GPS-Fotos und beschädigte Container.
- Zusätzlich lokale Tests mit einem GPS-JPEG als Datei, auch mit PDF- und TXT-Endung. Das Ergebnis enthielt keine getesteten EXIF-Daten. Die Quelldatei blieb unverändert. Ein simulierter Export mit ungültiger Ausgabe oder mit dem Originalpfad blockierte die Übergabe.
- Bei einem mit FFmpeg erzeugten AVC/AAC-Testvideo verschwanden beide location-Tags nach der zweiten MP4-Prüfung. Die Paketprüfsummen vor und nach diesem Schritt waren identisch, die Dekodierung war erfolgreich. Das war kein Test der nativen Exporter.
- Die Chatübersicht mit Ocean Dreams und den fünf neuen Motiven wurde in beiden Stilen bei 375 × 780 logischen Pixeln mit lokalen Testdaten gerendert und visuell geprüft. Die Testbilder und Testdaten sind keine App-Inhalte.
- Offen bleiben Gerätetests für die nativen Medienexporte, die Übergabe an AltLoad, Updates mit bestehenden Sitzungen, reale Zustellung und Leserdaten, Leistung und Optik auf den jeweiligen Smartphones. Die weiteren Einschränkungen aus [Build 6](PRUEFBERICHT-0.1.5.md) bestehen fort, unter anderem beim Boxing-Datenangebot und der Gruppen-Audioanbindung.


## Installationspakete

[Apple-Build](https://github.com/tnttommyf/mancAgram/actions/runs/51010593711) und [Android-Build](https://github.com/tnttommyf/mancAgram/actions/runs/51010599442) waren erfolgreich. Beide enthalten Version 0.1.5, Build 7, mit com.mancagram.app. Die Telegram-Konfiguration wurde mit einem kurzlebigen Token ohne persönliches Konto geprüft. Die Archive, nativen Bibliotheken, das Logo, die sechs Originalbanner, die 45 öffentlichen Motivdateien und die fehlenden Standortberechtigungen wurden geprüft. Das Android-Signaturzertifikat entspricht dem bisherigen Fingerabdruck. Die IPA ab iOS 15 muss beim Sideloading signiert werden.

Beide veröffentlichten AES-256-ZIPs wurden erneut heruntergeladen, byteweise verglichen und entschlüsselt. Die enthaltenen Pakete stimmten mit den geprüften Dateien überein.

| ZIP | SHA-256 der verschlüsselten Datei |
| --- | --- |
| mancAgram-0.1.5-build7.ipa.zip | dd2546b310063f0a02013ce629a6578787d6e16a965d2971e685523281202eb0 |
| mancAgram-0.1.5-build7.apk.zip | 264e7457d4c28a219315c64886bf3e4a8710691a361d31284b74967bbe3bae50 |
