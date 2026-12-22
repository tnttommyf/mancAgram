# mancAgram 0.1.5 · Build 9

Der [Zwischenstand 92e1f51](https://github.com/tnttommyf/mancAgram/tree/92e1f515ed9324af579e498ed553297aac2ba75e) baut auf [Build 7](PRUEFBERICHT-0.1.5-build7.md) auf. Der neue Auftrag enthielt keine neue Versionsnummer. Der [gemeinsame Quellstand aa3c380](https://github.com/tnttommyf/mancAgram/tree/aa3c3800a4e32182469e230942e3097d97a31b1a) erhöht die interne Buildnummer von 7 auf 9. Build 8 wurde nicht ausgeliefert. Anmeldung, Kontenspeicher, Datenbankschlüssel, Paketkennung, Logo, Banner und lokale Medienbereinigung wurden beibehalten.

## Schreiben

Pro Konto und Chat kann nur eine Textübergabe gleichzeitig laufen. Nimmt TDLib die Nachricht an, verwirft der Editor den gesendeten Text und sendet eine explizite Entwurfsaktualisierung. Auch bei einer ausstehenden Übertragung kann sofort weitergeschrieben werden. Ein neuer Text bleibt stehen und wird als aktueller Entwurf gespeichert. Die Tastatur behält den Fokus. Das Mikrofon erscheint nur, wenn der Chat Sprachnachrichten erlaubt.

Sofortige Fehler lassen den Entwurf erhalten. Bei einem späteren TDLib-Fehler stellt die laufende App den gemerkten Text wieder her, sofern das Feld frei ist. Ein neuer Entwurf wird nicht überschrieben. Nach einem Prozessende gibt es keinen zusätzlichen dauerhaften Speicher für ausstehende Nachrichten. Die App erstellt dafür keine externe Kopie. Ob andere Geräte den gelöschten Telegram-Entwurf schon synchronisiert haben, kann die lokale Anzeige nicht bestätigen.

Die Vorschläge verwenden einzelne vollständige deutsche oder englische Wörter. Ein Tipp versendet das Emoji. Satzenden und Präfixe ohne eigenen Wörterbucheintrag erzeugen keine Leiste.

## Oberfläche

- **Einstellungen → Designs** enthält die horizontale Auswahl für Stil, Gruppendesigns, private Chatdesigns, beide Hintergrundarten und die Kopfzeile. Die Designreiter darunter steuern das allgemeine Design.
- Luxury 3D verwendet mehrstufige Lichtkanten, Wölbungsschattierung, Glanz und Schatten. Soft Glass verwendet flachere, satinierte Flächen. Das sind gezeichnete Lichteffekte. Der unabhängige Avatar-Schalter aktiviert eine Kugelschattierung mit Reflexen. Das Originalbild bleibt unverändert.
- Die Glastransparenz ist von 0 bis 100 einstellbar. Die Flächen behalten einen Sockel an Deckkraft für Kontrast. Systemdialoge, einzelne Standardbedienelemente und native Auswahlfenster werden nicht vollständig umgestaltet.
- Die elf älteren Entwürfe mit eingebrannten Beispielchats haben einen weichgezeichneten Motivverlauf zwischen den verfügbaren dekorativen Ausschnitten. Die verdeckten Originaldetails der Mitte liegen nicht separat vor. Die fünf vollständigen Motive behalten das Seitenverhältnis. Bei unterschiedlichen Seitenverhältnissen füllen weichgezeichnete Bildanteile den Rand.
- Die sieben neuen Hintergründe, automatische Auswahl, eigener Import, Intensität und farbige Abdunklung sind für Liste und Nachrichten getrennt. Ein ausgewähltes Chatbild hat Vorrang vor der lokalen Chatzuordnung und diese vor dem App-Motiv. Individuelle Gruppenzuweisungen prüfen weiterhin die Telegram-Rolle. Das persönliche Lisa-Design bleibt gesperrt.
- Clean, Kompakt und Luxury 3D sind unabhängig wählbar. Im kompakten Modus öffnet langes Drücken auf den Pin die Übersicht. Zeiten und verfügbare Zustellstatus haben in der Chatliste eine eigene kontrastierende Fläche.

## Nachrichtenempfang

**Einstellungen → Benachrichtigungen & Töne** enthält die lokalen Schalter und den Status der Registrierung. Nachrichteninhalte sind in der Vorschau zunächst ausgeblendet. Telegram-Stummschaltungen gelten bei normalen Meldungen weiterhin. Die Vorschau berücksichtigt die Telegram-Einstellungen, die App-Sperre und geschützte Chattypen. Die lokalen Chat-Schalter ändern keine serverseitigen Benachrichtigungseinstellungen.

Bei einem alleinstehenden @Admin in Text oder Bildunterschrift fragt die App über getChatMember die Rolle des aktiven Empfängerkontos in dieser Gruppe ab. Für Inhaber und Administratoren hat der Alarm Vorrang vor normalen Gruppenfiltern und der lokalen Stummschaltung. Er kann separat abgeschaltet werden. Beim Antippen wird der Nachrichtenkontext geladen, sofern die Nachricht noch verfügbar ist. Der Alarm kann nur für tatsächlich empfangene Inhalte ausgelöst werden. Fokus, Lautlosmodus und Berechtigungen des Systems behalten Vorrang.

- **iOS** fordert die Systemfreigabe an, versucht die APNs-Registrierung und reicht einen verfügbaren Token über registerDevice an TDLib weiter. Die Verarbeitung eingehender Push-Daten benötigt eine zugeordnete Sitzung. Die IPA wird beim Sideloading signiert. Ein passendes Push-Profil mit aps-environment und serverseitige Zustellung für die App-ID wurden nicht nachgewiesen. Eine erfolgreiche Tokenregistrierung allein beweist keine Zustellung. Vibration und Anzeige werden durch iOS mitbestimmt.
- **Android** verwendet lokale Meldungen aus TDLib. Der optionale Schalter „Empfang im Hintergrund“ startet für die laufende App einen sichtbaren Dienst. Er kann den Akkuverbrauch erhöhen und endet beim Entfernen der App aus der Aufgabenliste. Es ist keine funktionierende FCM-Zustellung für eine beendete App eingerichtet. Eine passende Senderkonfiguration lag nicht vor. Auch herstellerspezifische Energiesparregeln und Android-Benachrichtigungskanäle können die Zustellung beeinflussen.
- Keine Weiterleitung von Chattexten an einen separaten Alarmserver. Es wurde kein kostenpflichtiger Dienst aktiviert.

## Zurückwischen und Antworten

Die Chatansicht öffnet auf iOS und Android über dieselbe interaktive Route. Am linken Rand sind mindestens 20 logische Pixel für die Navigation reserviert. Die vorherige Ansicht bleibt eingebunden. Die Chatliste hat pro Ordner einen eigenen Positionsschlüssel. Neue Telegram-Nachrichten können die Reihenfolge der nicht angehefteten Chats entsprechend der bisherigen Sortierung verändern.

Eine Rechtsbewegung weiter innen verschiebt die jeweilige Nachrichtenzeile. Ein Symbol und eine kurze Haptikanforderung markieren die Schwelle. Nach dem Loslassen gleitet die Zeile zurück. Die App fragt die Antwortberechtigung über getMessageProperties ab. Bei Erlaubnis erscheinen Absender und Text oder Medientyp. Soweit erlaubt und verfügbar wird eine Miniatur geladen. Die Tastatur wird angefordert. Das X beendet die Antwortauswahl. Der Versand setzt inputMessageReplyToMessage mit der Original-ID und übernimmt gegebenenfalls das Thema.

Die gemeinsame Nachrichtenzeile umfasst eigene und fremde Texte sowie Medien. Dafür muss im geöffneten Chat das Schreiben erlaubt sein. Eine Nachricht in einem schreibgeschützten Kanal öffnet nicht automatisch eine andere Diskussionsgruppe. Bei einer aktiven Mediensteuerung kann deren eigene Wischgeste, etwa zum Spulen, Vorrang haben.

## Lesestatus

Der vorherige Stand markierte beim ersten Laden anhand des Zählers die letzte Chatnachricht. Er meldete neu eintreffende Nachrichten im geöffneten Chat nicht laufend. Build 9 ermittelt sichtbare eingehende Nachrichten nach dem Aufbau, beim Scrollen und nach Aktualisierungen. Die Anfrage viewMessages enthält die angezeigten IDs, die Quelle messageSourceChatHistory und force_read. Maßgeblich ist die sichtbare Höhe der Nachrichtenzeile, mindestens die Hälfte oder 32 logische Pixel, je nachdem, was kleiner ist. Telegram kann frühere Nachrichten bis zur gemeldeten ID mitlesen lassen. Die ausdrückliche Aktion „Als gelesen markieren“ für einen ganzen Chat bleibt getrennt.

Die App meldet keine Ansichten für inaktive oder gesperrte Chats und verwirft vorgeladene Zeilen außerhalb des sichtbaren Bereichs. Bei Anfragefehlern wiederholt sie die Prüfung im geöffneten Chat mit wachsendem Abstand. updateChatReadInbox liefert Zähler und Lesestand. updateChatReadOutbox liefert die Grenze für die zwei blauen Haken. Ein Haken bedeutet gesendet, ohne gemeldete Lesebestätigung. Ein Gruppensignal bestätigt nicht, dass alle Mitglieder eine Nachricht gelesen haben.

**Kein Live-Nachweis zwischen zwei Telegram-Clients.** Der Test der App-Registrierung stellt kein privates Konto bereit. Für die gegenseitige Prüfung standen keine zwei autorisierten, angemeldeten Clients zur Verfügung. Die Tests überprüfen die an TDLib übergebenen Werte und die Reaktion auf kontrollierte Updates. Die Bestätigung beim anderen Teilnehmer hängt von Telegram ab.

## Nachrichtendichte

Unter Einstellungen → Chat-Darstellung stehen Kompakt als Standard, Normal und Großzügig bereit. Die Abstände ändern sich, die eingestellte Schriftgröße bleibt erhalten. Bei kurzen Texten stehen Zeit und Status neben dem Text, andernfalls wird umgebrochen. Die automatische Verlaufserweiterung bleibt erhalten.

| Flutter-Test mit kurzen Texten | Kompakt | Normal | Großzügig |
| --- | ---: | ---: | ---: |
| Höhe einer Zeile in logischen Pixeln | 31 | 39 | 49 |
| Sichtbare Zeilen bei 375 × 780 | 19 | 15 | 12 |
| Mit 270 Pixeln Tastaturbereich | 10 | 8 | 6 |

Die Tabellenwerte sind Messungen der getesteten Anordnung, keine feste Anzahl für andere Schriften oder Medien. Zwei Zusatztests mit der App-Sperrkomponente prüften die Dichtestufen sowie das Zurückhalten neuer Lesemeldungen im inaktiven Zustand und deren Nachholung beim Fortsetzen. Ohne die in der App vorhandene Sperrkomponente fehlte beim künstlichen Fortsetzen des Tests ein neuer Bildaufbau. Mit der tatsächlichen Komponentenstruktur liefen beide Tests erfolgreich.

## Prüfungen

Flutter-Analyse ohne Beanstandungen. 106 lokale Projekttests bestanden. Darin enthalten sind Tests der Design- und Benachrichtigungsauswahl und der Android- und iOS-Pluginaufrufe. Die Benachrichtigungstests verwenden kontrollierte Telegram-Antworten und abgefangene Plattformaufrufe. Sie prüfen Meldungstyp, Privatsphäre, Duplikatunterdrückung, Alarmtonauswahl und Zielnachricht ohne echten Geräteversand.

Zusätzlich liefen 21 lokale Chat- und Navigationsfälle mit drei Kopfzeilen bei 320 × 680 logischen Pixeln sowie ein Rendertest der 16 Motive in beiden Stilen bei 375 × 780. Die Motive wurden in Übersichten visuell verglichen. Die Testdaten sind nicht als App-Inhalt eingebaut. Die Eingabetests umfassten private Chats, Gruppen, Bots, Weiterschreiben während der Übertragung, Doppeltippen, Fehler und erneutes Öffnen.

Die acht Gestentests im Projekt prüfen je vier Ordner mit iOS- und Android-Darstellung. Sie prüfen den zwischenzeitlich sichtbaren vorherigen Bildschirm, die Position auf einen logischen Pixel genau, den aktiven Ordner, die Antwort auf eine frühere Nachricht, die Themen-ID und die Lesemeldung einer im offenen Chat eintreffenden Nachricht. Acht weitere lokale Varianten mit eigenen Nachrichten und Abbruch der Antwortauswahl bestanden ebenfalls.

Offen bleiben insbesondere die Installation auf den beiden Smartphones, Sitzungsübernahme, reale Telegram-Zustellung und Entwurfssynchronisierung, APNs, gesperrter Bildschirm, Töne, Vibration, Akkulaufzeit und physische Tastaturtests. Die Einschränkungen aus den vorherigen Berichten zu Medien, Boxing und Gruppen-Audio bleiben bestehen.


## Installationsdateien

[Build für iOS](https://github.com/tnttommyf/mancAgram/actions/runs/51019969067) und [Build für Android](https://github.com/tnttommyf/mancAgram/actions/runs/51019975797) liefen erfolgreich. Beide Pakete verwenden com.mancagram.app, Version 0.1.5 und Build 9. Native Bibliotheken, Archivstruktur, fehlende Standortberechtigungen, unveränderte Originalbilder, die 45 Motivdateien, sieben Hintergrundbilder und zwei Töne wurden geprüft. Das APK-Zertifikat stimmt mit dem bisherigen Signaturfingerabdruck überein. Die IPA ab iOS 15 wird erst bei der Installation signiert.

Beide veröffentlichten Downloadadressen lieferten HTTP 200 und ZIP-Dateien. Die erneut geladenen AES-256-Archive wurden byteweise verglichen und entschlüsselt. Die Inhalte stimmten mit den geprüften Installationspaketen überein. Die öffentlichen Downloadzweige enthalten ausschließlich verschlüsselte Installationsarchive. Die ZIP-Passwörter werden privat übergeben.

| Datei | SHA-256 der verschlüsselten ZIP |
| --- | --- |
| mancAgram-0.1.5-build9.ipa.zip | ae86b95af692d71259f75d51907ff2ae87f9969f671fc7e4bbb40170a4b8e046 |
| mancAgram-0.1.5-build9.apk.zip | 0fc85984d94255c001e342d0803a52f0b1d6cca39af09c2bc8d098a69c4b2a92 |
