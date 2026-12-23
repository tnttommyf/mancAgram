# mancAgram 0.2.4 · Build 21

[Änderungen gegenüber 0.2.3](https://github.com/tnttommyf/mancAgram/compare/7f4ee55...9a92b83)

## Benutzerprofile

Fremde Profile zeigen ein kleineres Bild mit Navigation bei mehreren Bildern, Namen, verfügbaren Status, die Schaltfläche „Nachricht schreiben“, ID, verfügbaren Benutzernamen und Bio. Öffentliche Benutzernamen behalten QR-Code und Kopierfunktion. Bio-Links sind fett, unterstrichen und anklickbar. Melden und Blockieren liegen im Drei-Punkte-Menü. Die User History fasst Gruppen mit vorhandenen Einträgen und entsprechenden Rechten zusammen. Beim Öffnen wird die Berechtigung erneut geprüft. Stories bleiben bei anderen Nutzern separat verfügbar.

Die angeheftete Kategorienleiste enthält Medien, Dateien, Links, Musik und gemeinsame Gruppen. Die Inhalte kommen aus dem jeweiligen privaten Chat und der Telegram-Gruppenabfrage. Medien erscheinen zuerst in drei Spalten. Vollbild und die Navigation zur Originalnachricht bleiben verfügbar.

**Eigenes Profil.** Die Einträge „Gemeinsame Medien“, „Emoji-Status ändern“, „User History“ und „Stories“ sowie die Kategorienleiste entfallen. „Story hinzufügen“ bleibt. Ein aktiver Story-Ring öffnet direkt die eigenen Stories. Ohne aktive Story öffnet ein vorhandenes Profilfoto die Bildansicht. Die separate Bearbeitung des öffentlichen Ersatzbilds, der Owner-Zugriff und beide Gruppenlisten bleiben erhalten.

**Prüfung.** Flutter-Tests für iOS und Android mit simulierten Telegram-Antworten prüften die fünf Kategorien, Medienraster, Gruppeneinträge, Aktionsmenü, die entfernten Eigenprofil-Einträge und den Wechsel zwischen Bild und Story. Beim Story-Test wurde der Aufruf von `openStory` für die aktive Teststory überprüft. Kein Live-Test mit einem angemeldeten Konto. Die vier Szenen wurden bei 375 × 812 logischen Pixeln je Plattformprofil gerendert, pixelweise verglichen und nach drei Sekunden nochmals geprüft. Die Abbildungen zeigen ausschließlich Testdaten. Die Bildkacheln verwenden lokale Testmotive.

| Flutter-Ansicht | Pampas Luxury · Luxury 3D | Dark Raven · Soft Glass Clean |
| --- | --- | --- |
| Eigenes Profil mit Story | ![Hell](docs/0.2.4/own-false.png) | ![Dunkel](docs/0.2.4/own-true.png) |
| Anderes Profil | ![Hell](docs/0.2.4/profile-false.png) | ![Dunkel](docs/0.2.4/profile-true.png) |

## iOS-Push · externe Voraussetzungen offen

Der 0.2.3-Quellstand hatte den Hintergrundmodus `remote-notification`, aber keine APNs-Entitlement-Datei im Runner-Ziel. Das ausgelieferte unsignierte Paket hatte kein eingebettetes Apple-Provisioning-Profil. Der tatsächliche Signaturzustand nach der lokalen Installation war nicht einsehbar. Bei einem Kaltstart konnte eine Zustellung vor dem Aufbau der Flutter-Verbindung verloren gehen. Damit sind konkrete Probleme im Client gefunden. Welche Ursache am betroffenen iPhone vorliegt, ist noch offen.

- Das Xcode-Ziel fordert nun `aps-environment` an. Debug verwendet die Entwicklungsumgebung, Release und Profile die Produktionsumgebung. Bei lokaler Signierung sind die endgültigen Entitlements und das eingebettete Profil maßgeblich.
- Vor der Bereitschaft von Flutter eingehende Meldungen werden begrenzt im Arbeitsspeicher gehalten. Die Hintergrundverarbeitung hat eine Zeitgrenze. Die Empfängerkennung wird vor der Verarbeitung mit dem angemeldeten Konto abgeglichen. Der Start wartet für normale Apple-Tokens nicht zwingend auf eine erneute Registrierung.
- Die Benachrichtigungseinstellungen unterscheiden unter anderem fehlende Signaturberechtigung, APNs-Registrierungsfehler, fehlende Bestätigung und eine fehlgeschlagene Registrierung bei Telegram. Bei der Aktualisierung wird auf iOS eine erneute Geräteanmeldung angestoßen. Eine registrierte Empfänger-ID ist kein Zustellnachweis.
- Antippen einer erkannten APNs-Meldung mit Telegram-Nachrichtenkennung führt über den vorhandenen Chatöffner zur Nachricht. Unbekannte Nutzdaten werden keinem beliebigen Konto zugeordnet.

**Voraussetzungen für den Gerätetest**

1. Eine für Push freigeschaltete explizite App-ID im Apple Developer Program, ein passendes Provisioning-Profil und ein Signierer, der die APNs-Berechtigung erhält. Die effektive Bundle-ID und das Team müssen zur installierten App passen. Eine kostenlose Personal-Team-Signatur oder eine Signierung ohne diese Berechtigung reicht für APNs nicht aus.
2. Laut [Telegram-Dokumentation](https://core.telegram.org/api/push-updates) muss ein passendes APNs-Zertifikat in den [Anwendungseinstellungen](https://core.telegram.org/myapp) der verwendeten Telegram-Anwendung hinterlegt sein. App-ID, Umgebung und Zertifikat müssen zusammenpassen. Die konkreten Einträge konnten nicht geprüft werden. Keine Schlüssel in den Chat oder das Repository kopieren. Keine Blitz-Änderungen vorgenommen.
3. Am iPhone unter „Mitteilungen“ die Berechtigung für Banner, Sperrbildschirm und Töne kontrollieren. Danach in mancAgram die Registrierung aktualisieren. Mit einem zweiten Konto private und Gruppenmeldungen im Vordergrund, Hintergrund und auf dem gesperrten Gerät prüfen. Dabei Vorschau, Stummschaltung, Ton, einmalige Zustellung und das Öffnen des richtigen Chats testen.

**Geprüft.** Projektkonfiguration, TDLib-Schnittstellen, simulierte Registrierung mit Sandbox- und Produktionswert, fehlende Empfängerbestätigung, simulierte Stummschaltung, Tonparameter, Duplikaterkennung und Umrechnung von privaten, Gruppen- und Kanalzielen. Keine Prüfung eines realen Gerätetokens oder einer realen APNs-Zustellung. Die tatsächlich hörbare Tonausgabe, Vorschau und Chatöffnung nach einer echten Push-Zustellung sind offen. Bei direkt vom System angezeigten Meldungen bestimmt auch der Provider die Nutzdaten und den Ton. iOS kann Hintergrundaktivierungen einschränken, insbesondere nach manuellem Beenden. Fokus und systemweite Stummschaltung bleiben wirksam.

## Bildnachrichten mit Text

Die rahmenlose Fotoansicht hatte die reguläre Textgestaltung der Sprechblase umgangen. Bildbeschreibungen erhalten deshalb im gemeinsamen Renderer eine eigene Schriftstärke, Zeilenhöhe und Kontrastberechnung aus Design, Hintergrundfarbe, Abdunklung und Transparenz. Die Bilddatei bleibt unverändert. Die Formatierungsbereiche verarbeiten Telegram-Offsets in UTF-16. Kein zusätzlicher Textkasten, keine weitere Nachricht. Bots wurden nicht verändert.

**Geprüft.** Heller und dunkler Modus mit Emoji, Absatz, gleichzeitig fettem, kursivem und unterstrichenem Text und einem anklickbaren Link. Kein Live-Test mit Ruuxy. Der Kontrast wird anhand der Farbwerte berechnet. Bei individuellen Bildern mit sehr starken Helligkeitswechseln kann er lokal abweichen.

## Persönliche Designzuweisungen

0.2.3 änderte beim globalen Speichern das Motiv, die Sprechblasen und den Hintergrund, ließ jedoch ältere Zuordnungen mit höherer Priorität bestehen. Jetzt gibt es eine separate Entscheidung über die Zuordnungen. „Für alle Chats“ entfernt die persönlichen Privat- und Gruppenzuweisungen und frühere Bereichsstandards. Für einzelne Bereiche werden eigene Standardwerte hinterlegt, die in den Listen individueller Zuweisungen nicht als Einzelzuordnungen erscheinen. Eine individuelle Auswahl ändert nur die ausgewählten Chats. „Beibehalten“ lässt die Zuordnungen bestehen. Hintergrund und Sprechblasen werden separat bestätigt. Öffentliche Gruppenprofile und gespeicherte Designs bleiben unberührt.

**Prüfung über zwei Prozesse.** Der erste Flutter-Testprozess legte Privat- und Gruppenzuordnungen an, wählte Pampas Luxury, betätigte „Speichern“ sowie die jeweilige Übernahmeoption und schrieb die Einstellungen in lokale Testdateien. Der zweite Testprozess lud diese Dateien neu.

| Auswahl | Privatchat | Gruppe | Ergebnis nach erneutem Laden |
| --- | --- | --- | --- |
| Alle Chats | Neu, Einzelzuweisung entfernt | Neu, Einzelzuweisung entfernt | Bestanden |
| Alle Gruppen | Bisherige Zuordnung erhalten | Neu, Einzelzuweisung entfernt | Bestanden |
| Alle Privatchats | Neu, Einzelzuweisung entfernt | Bisherige Zuordnung erhalten | Bestanden |

Weitere Tests prüften individuelle Übernahme, Beibehalten, getrennte Sprechblasen- und Hintergrundentscheidungen, bisher nicht geladene Zuordnungen und getrennte lokale Kontodaten. Der Test verwendete simulierte Telegram-Rechte. Kein kompletter Neustart der installierten App auf einem realen Gerät.

## Galerie mit geöffneter Tastatur

Bisher stand „Senden“ im scrollbaren Bereich unter Vorschaubildern und Fotooptionen. Die Tastatur verkleinerte diesen Bereich innerhalb der halbhohen Galerie. Jetzt reserviert das Fenster die Tastaturhöhe einmal und nutzt beim Schreiben den Raum darüber. Das Beschriftungsfeld und der Senden-Button rechts daneben sitzen gemeinsam am unteren Rand außerhalb der scrollbaren Optionen. Beim Schließen der Tastatur erscheint die untere Auswahlleiste wieder. Die bestehende Bildverarbeitung und der Versandcode bleiben unverändert.

Vier Flutter-Tests prüften das Antippen bei aktiver Testtastatur mit vierzeiligem Text und Emoji, jeweils im iOS- und Android-Plattformprofil. Für ein Bild bei 390 × 844 mit 340 Pixeln Tastaturhöhe entstand ein einzelner `sendMessage`-Aufruf mit Bild und Text. Für zwei Bilder bei 320 × 568 mit 300 Pixeln Tastaturhöhe entstand ein einzelner `sendMessageAlbum`-Aufruf mit der Beschreibung am ersten Foto. Der Test verwendete lokale Bilddaten, eine simulierte Galerie und eine simulierte Telegram-Schnittstelle. Der bestehende Test für das Vergrößern und Herunterziehen der Galerie bestand ebenfalls.

Die folgenden Flutter-Aufnahmen zeigen zwei ausgewählte Testbilder bei 375 × 812 logischen Pixeln. Der untere freie Bereich entspricht 312 Pixeln reservierter Tastaturhöhe. Das Testsystem zeichnet keine native Tastatur. Der Pixelvergleich zwischen beiden Plattformprofilen ergab in beiden Motiven nur am Texteingabecursor eine Abweichung. Echte Gerätetastaturen und der Empfang über Telegram wurden nicht geprüft.

| Pampas Luxury | Dark Raven |
| --- | --- |
| ![Galerie mit heller Oberfläche](docs/0.2.4/gallery-false.png) | ![Galerie mit dunkler Oberfläche](docs/0.2.4/gallery-true.png) |

## Meine Gruppen und Meine Admin-Gruppen

Beide Übersichten im eigenen Profil verwenden die persönlichen Designfarben und die statischen Glasflächen mit der für schwebende Menüs geltenden Mindestdeckkraft. Die bisherige Gruppenauswahl nach Rolle bleibt bestehen. Die Zeilen zeigen das Gruppenbild, den Namen, die Rolle und die von Telegram bereitgestellte Mitgliederzahl, sofern vorhanden. Die gesamte Zeile einschließlich Bild schließt die Übersicht und öffnet direkt den gewählten Chat. Zurück führt zum Profil.

Vier Flutter-Tests prüften beide Rollen je Plattform mit simulierten Telegram-Gruppen, hoher allgemeiner Transparenz und ein- beziehungsweise ausgeschalteten Umrandungen. Geprüft wurden Gruppentrennung, Ausschluss von Kanälen und normalen Mitgliedschaften, Rolle, Zahl, Farbauswahl, direktes Öffnen der richtigen Chat-ID und Rückkehr ohne Zwischenansicht. Die Aufnahmen beider Testmotive waren für iOS und Android jeweils pixelgleich und nach drei Sekunden unverändert. Kein Live-Test mit echten Gruppen.

| Meine Gruppen · Luxury 3D | Meine Admin-Gruppen · Soft Glass |
| --- | --- |
| ![Eigene Gruppen](docs/0.2.4/managed-false.png) | ![Administrierte Gruppen](docs/0.2.4/managed-true.png) |

## Abschließende Prüfung

Stand [9a92b83](https://github.com/tnttommyf/mancAgram/commit/9a92b83bbf46ea3c1c671c033ce260bc02e59269) enthält alle Ergänzungen. `flutter analyze --no-pub` ohne Befund. Alle 251 Tests mit `flutter test --no-pub` bestanden, einschließlich der Tests zur einheitlichen Anmeldeoberfläche. Keine echte Anmeldung oder Codezustellung geprüft. Die Abbildungen stammen aus Flutter-Tests. Weder iPhone noch Android-Gerät waren für einen Installations- oder Langzeittest verfügbar.

### Installationspakete

- [Android-Build](https://github.com/tnttommyf/mancAgram/actions/runs/51408027857) erfolgreich. Paket `com.mancagram.app`, Versionscode 21. APK-Signaturen v2 und v3 gültig. SHA-256 des Signaturzertifikats identisch zu 0.2.3 (`3a3a412f65310ff1746aab8bcc5aa7d4d5af79560a9630730d6040563c441604`).
- [iOS-Build](https://github.com/tnttommyf/mancAgram/actions/runs/51408020669) erfolgreich. Bundle-ID `com.mancagram.app`, Build 21. Die IPA ist für lokale Signierung vorbereitet und enthält kein Apple-Provisioning-Profil. Ohne passende Signierung ist sie nicht direkt installierbar. Die Signaturkompatibilität mit der vorhandenen Installation und APNs hängen von der tatsächlichen Signierung ab.
- Die vorhandenen Designmotive, Hintergrundbilder, Originaldateien und Töne einschließlich des Logos wurden in beiden Paketen byteweise mit 0.2.3 verglichen. Keine Abweichungen. Beide verschlüsselten ZIP-Downloads wurden erneut geladen, entschlüsselt und mit den jeweiligen Build-Dateien verglichen.

| SHA-256 der ZIP-Dateien | Prüfsumme |
| --- | --- |
| Android | `a1575936d2b4f0c68a2b2b1380b602c249fa9ce386205b848ed744f63147481c` |
| iOS | `e995b209137254e45579e596332968c876afc4c270c2d6e2f110c0c407b7381d` |
