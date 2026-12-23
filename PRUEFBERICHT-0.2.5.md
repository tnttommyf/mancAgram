# mancAgram 0.2.5 · Build 23

Grundlage ist 0.2.4, Build 21. Die Anwendung verwendet denselben Flutter-Code auf beiden Plattformen. Die Telegram-Anmeldung, die Datenbank, die Schlüssel für gespeicherte Einstellungen, die drei Nachrichtenbereiche und Blitz wurden nicht umgebaut.

**Offen bleibt die tatsächliche iPhone-Zustellung über APNs.** Die Diagnose und die Verarbeitung im Client wurden erweitert. Ohne die endgültige iPhone-Signatur, den Telegram-Anwendungszugang und einen echten Empfangstest ist nicht feststellbar, an welcher Stelle die Zustellung auf dem betroffenen iPhone ausbleibt.

## Prüfstand nach Auftrag

| Punkt | Umsetzung und Nachweis |
| --- | --- |
| 1 · Navigation | Zurück, Titel mit Foto und Status und die rechten Aktionen teilen sich die natürliche Zeilenhöhe. Der Titel nutzt eine Zeile und reduziert sich bei Platzmangel von 15 auf mindestens 12 logische Schriftpunkte vor der Systemskalierung. Die Adminaktionen bleiben in der Reihe. Messungen bei 320 × 680 mit Privat- und Admin-Gruppenchat und Vergleich der Profilbuttons auf beiden Plattformprofilen. |
| 2 · Eigenes Profil | „Mein Profil“, „Privatsphäre“, „Story hinzufügen“ und „Verwaltung“ trennen die Funktionen. „Profilbilder“ öffnet die vorhandene gemeinsame Verwaltung für Ersatzbild, Hauptbilder und Zugriff. Die Bearbeitung fragt die TDLib-Option `bio_length_max` ab und begrenzt auf höchstens 200 Zeichen. Falls die Option fehlt, entscheidet Telegram beim Speichern. Tests mit simulierten Limits 70 und 200, vier Privatsphäre-Einstiegen und ohne Regeländerung beim Öffnen. Keine echten Profiländerungen. |
| 3 · Andere Profile | Gemeinsame Bildgröße und Position, volle Breite für Bio und ausgeschriebene Linkziele. Der Nachrichtenbutton, die Rechteprüfung der Historie, die Story-Ansicht und die fünf eingebetteten Kategorien bleiben erhalten. Keine fremden Telefonnummern oder Verwaltungsmenüs. Profiltests mit simulierten Telegram-Daten. |
| 4 · Tastatur | Nur der innere Chat passt sich der Tastatur an. Das äußere Layout hält das Hintergrundmotiv stabil. Geprüft wurden die Positionen der Bildflächen und des Eingabefelds bei 0, 130 und 300 logischen Pixeln Tastaturhöhe sowie nach dem Schließen. Tests mit Full-Cover-Motiv, allen sechs neuen Hintergründen und lokaler Bilddatei. |
| 5 · Symbolgröße | Nur Beschriftung und Suchbegriff angepasst. Der Wert `displayScale`, die bisherigen Grenzen und die Wirkung des Reglers bleiben unverändert. |
| 6 · Einstellungen | Designs fett an erster Stelle, danach Benachrichtigungen, blockierte Nutzer, Profil und Sprache. Sitzungen und Schnellreaktion weiter unten. Boxing, Football und True Crime bilden den Abschluss. Neuer Ordner bleibt über die Chatübersicht erreichbar. Die persönlichen Sichtbarkeitsregeln sind ins Profil verschoben. |
| 7 · Push | Technische Prüfung und erforderliche Schritte siehe unten. Die echte Hintergrundzustellung bleibt unbestätigt. |
| 8 · Full-Cover | Zehn zusätzliche JPEGs mit den IDs f75 bis f84 und eigenen Farbpaletten. Broken Glass verwendet bei automatischer Farbe eine achromatische Palette. Pastel Ink erhält standardmäßig dunkle Schrift auf hellem Grund. Beide Glasstile bleiben verfügbar. |
| 9 · Chat-Hintergründe | Graphite Diamonds, Purple Stars, Emerald Diamonds, Pink Hearts, Green Fir Trees und Ice Crystals stehen unter Chat-Hintergründe im Bereich Standard. Sie verwenden die bestehende Vorschau, die vorhandenen Regler und die bestehende Zuordnungslogik. Sie sind aus dem Katalog der Chatliste ausgeschlossen. |
| 10 · Rückfälle | Automatisierte Tests für globale, bereichsweise und individuelle Zuweisungen, getrennte lokale Kontodaten, Sprechblasenauswahl, Fotoformatierung, Galerieversand mit Tastatur, Gruppenübersichten und Artikelbilder. Der Neustart wurde durch erneutes Einlesen gespeicherter Testdaten simuliert. Keine Live-Konten oder Geräteupdates. |
| 11 · Builds | Paketprüfung und Grenzen stehen am Ende. |

## Hinweise zur iOS-Zustellung

Der reguläre Weg führt von Telegram über APNs an das iPhone. Der Client ruft Apples Geräteanmeldung auf, erhält bei Erfolg einen APNs-Token und meldet ihn je Konto über TDLib mit `registerDevice`, `deviceTokenApplePush` und den weiteren angemeldeten Konten an. Das Xcode-Ziel fordert `aps-environment` an. Debug verwendet Development, Release und Profile Production. Die App liest die Umgebung aus dem eingebetteten Profil, soweit verfügbar. Bei einer erneuten Signierung zählt die tatsächlich signierte App. Ein erfolgreich gebautes IPA-Archiv beweist weder das Entitlement nach der Installation noch die Zustellung.

Neue Schutzmaßnahmen im Client:

- Früh eintreffende Registrierungsantworten werden bis zur Bereitschaft des Flutter-Kanals gehalten. Veraltete Rückmeldungen dürfen eine neuere Anmeldung nicht überschreiben.
- Tritt bei `processPushNotification` der TDLib-Fehler 406 auf, fragt der Client bei verfügbarer eindeutiger Nachrichtenkennung die Nachricht gezielt über TDLib ab. Er prüft Konto, Chat und Nachricht vor der weiteren Verarbeitung. Keine zyklische Abfrage.
- Bei einer erkannten, von iOS behandelten sichtbaren Benachrichtigung kann der Client die zugehörige lokale Doppelanzeige unterdrücken. Stille Nutzdaten werden gesondert behandelt. Die bestehenden Filter für Stummschaltung, Vorschau, Ton und das Öffnen des Chats bleiben aktiv.
- Die Diagnose unter **Einstellungen → Benachrichtigungen & Töne** zeigt die installierte Bundle-ID, die erkennbare APNs-Umgebung, den Tokenstatus, die Telegram-Registrierung und Hinweise zu deaktivierten Systemfreigaben. Der Tokenwert wird nicht angezeigt.

**Grenzen.** Ein Banner bei geöffneter App kann aus der aktiven TDLib-Verbindung stammen. Empfang bei geschlossener App, während der Nutzung anderer Apps, auf dem Sperrbildschirm, nach manuellem Beenden, hörbarer Ton, Vibration und das Öffnen eines echten Pushs wurden nicht auf einem Gerät getestet. iOS entscheidet über Hintergrundlaufzeit. Stille Pushs können verzögert oder unterdrückt werden, insbesondere nach manuellem Beenden. Direkt vom System gezeigte Mitteilungen hängen bei Ton, Vorschau und Badge vom APNs-Payload und den Systemrechten ab. Die App fordert keine Badge-Berechtigung an und setzt bestehende Zähler zurück.

Android verwendet den vorhandenen optionalen Vordergrunddienst für die laufende TDLib-Verbindung und lokale Benachrichtigungskanäle. Der Dienst startet nach einer Beendigung nicht selbst neu. Im geprüften Projekt gibt es keine zusätzliche FCM-Registrierung. Die Android-Implementierung blieb unverändert. Die Tests simulierten Nachrichten, Stummschaltung und Duplikate. Das Verhalten bei Energiesparmaßnahmen einzelner Hersteller ist offen.

### Was du für Apple und Telegram persönlich prüfen musst

1. **Bisherige Signierung feststellen.** Im bisherigen Sideload-Werkzeug die tatsächlich verwendete Bundle-ID und das Team prüfen. Eine vom Signierer geänderte Kennung kann von der Projektkennung `com.mancagram.app` abweichen. Nicht deinstallieren und nicht unbedacht auf eine neue Kennung wechseln. Ein Teamwechsel kann die Update-Kompatibilität und den Zugriff auf den Schlüsselbund verhindern.
2. **Apple Developer.** Im [Apple-Entwicklerkonto](https://developer.apple.com/account/resources/identifiers/list) unter Certificates, Identifiers & Profiles die explizite App-ID des bisherigen Teams öffnen. Eine Mitgliedschaft mit Push-Berechtigung ist erforderlich. Ein kostenloses Personal Team reicht üblicherweise nicht aus. Push Notifications aktivieren, ein passendes Provisioning-Profil neu erzeugen und mit dem zugehörigen Signaturzertifikat und privaten Signaturschlüssel lokal signieren. Der Signierer muss die Push-Berechtigung erhalten. Bei einem Entwicklungsprofil muss das Gerät registriert sein.
3. **Telegram-Anwendung.** Als Inhaber der verwendeten Telegram-API-Anwendung bei [my.telegram.org](https://my.telegram.org/apps) die Anwendung und ihre Plattform prüfen. Laut [Telegram-Push-Dokumentation](https://core.telegram.org/api/push-updates) braucht Telegram für den Versand ein APNs-Anwendungszertifikat. Für die verwendete App-ID bei Apple ein passendes APNs-Provider-Zertifikat erstellen. Nur den von Telegram ausdrücklich verlangten Zertifikatsimport über dessen sichere Verwaltung nutzen. Falls kein APNs-Eintrag verfügbar ist, den Zugang dafür mit Telegram klären. Ein Apple-Signaturzertifikat ersetzt das Provider-Zertifikat nicht. Keine Schlüssel per Chat versenden oder in App und Repository hinterlegen.
4. **iPhone prüfen.** Unter Einstellungen → Mitteilungen → mancAgram Mitteilungen, Sperrbildschirm, Banner und Töne erlauben. Fokus und geplante Übersicht berücksichtigen. Kennzeichen ausschalten. In mancAgram die Diagnose aktualisieren. Falls die App eine fehlende Signaturberechtigung meldet, zuerst Profil und Signierer prüfen. Bei vorhandenem Token ohne Telegram-Bestätigung die Geräteanmeldung prüfen. Bei Bestätigung ohne Zustellung insbesondere das hinterlegte Zertifikat, die effektive Bundle-ID und Sandbox beziehungsweise Produktion abgleichen.
5. **Nachweis.** Mit einem zweiten Konto jeweils eine private Nachricht und eine Gruppennachricht bei geöffneter App, beim Wechsel zu einer anderen App und bei gesperrtem Gerät senden. Jeweils Uhrzeit, Banner, Ton, einmalige Zustellung, Vorschau und Sprung in den vollständigen Chat prüfen. Mit stummgeschaltetem Chat gegenprüfen. Die Diagnose allein ist kein Empfangsnachweis.

**Blitz.** Für den direkten Telegram-Weg ist kein zusätzlicher Blitz-Dienst vorgesehen. Es sind dafür keine Blitz-Umgebungsvariablen und keine neuen API-Zugangsdaten in der App nötig. Eine Notification Service Extension ist im Projekt nicht vorhanden und für gewöhnliche sichtbare APNs-Benachrichtigungen keine Voraussetzung. Sie käme zur Anpassung eines geeigneten, vom Anbieter als veränderbar markierten Payloads infrage. Sie kann weder fehlende Push-Berechtigungen noch eine fehlende Zustellung ersetzen. Es wurden keine Server verändert und keine Chatdaten an Blitz übertragen.

Apple-Dokumentation zu [Geräteregistrierung](https://developer.apple.com/documentation/usernotifications/registering-your-app-with-apns), [APNs-Entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/aps-environment) und [Hintergrundbenachrichtigungen](https://developer.apple.com/documentation/usernotifications/pushing-background-updates-to-your-app).

### Artikelbilder und visuelle Kontrolle

Öffentliche Feed-Stichprobe mit dem unveränderten App-Parser, URL-Filter und Bildcache. Die Netzwerkabrufe erfolgten über curl in der Testumgebung. Bei BBC Sport, Sky Sports, Polizeipresse und Serious Fraud Office wurde je ein Bild erfolgreich dekodiert. Beim Serious Fraud Office enthielt der Feed kein direktes Artikelbild, die Vorschau aus der Artikelseite funktionierte. Keine Aussage über die Verfügbarkeit bei jedem Artikel oder über Bildrechte. Keine Artikelinhalte in das Repository übernommen.

Flutter-Aufnahmen mit simulierten Konten, Gruppen und lokalem Testmaterial bei 375 × 812 logischen Pixeln. Jede Szene wurde unter den beiden Plattformprofilen und nochmals nach drei Sekunden verglichen. Die Bilder waren jeweils pixelgleich. Keine Geräteaufnahmen.

| Ansicht | Broken Glass · Luxury 3D | Pastel Ink · Soft Glass |
| --- | --- | --- |
| Gruppenchat | ![Dunkel](docs/0.2.5/room-false.png) | ![Hell](docs/0.2.5/room-true.png) |
| Eigenes Profil | ![Dunkel](docs/0.2.5/own-false.png) | ![Hell](docs/0.2.5/own-true.png) |
| Anderes Profil | ![Dunkel](docs/0.2.5/profile-false.png) | ![Hell](docs/0.2.5/profile-true.png) |
| Einstellungen | ![Dunkel](docs/0.2.5/settings-false.png) | ![Hell](docs/0.2.5/settings-true.png) |

## Paketprüfung des Grundauftrags

259 Flutter-Tests bestanden, einschließlich der Anmelde- und Plattformvergleiche. Flutter-Analyse ohne Befunde. Die Build-Pipeline hat den Testlauf unter Linux nochmals erfolgreich ausgeführt. [Android](https://github.com/tnttommyf/mancAgram/actions/runs/51435314800) und [iOS](https://github.com/tnttommyf/mancAgram/actions/runs/51435309516) haben Build 22 erfolgreich erstellt. Beide Paketkennungen sind `com.mancagram.app`. Die bisherigen Motive und Töne entsprechen bytegenau Build 21. Alle 16 neuen Originalbilder wurden mit den Lieferarchiven abgeglichen. Die APK ist mit demselben Zertifikat wie 0.2.4 signiert (v2 und v3). Die IPA ist für lokales Signieren vorbereitet. Keine Installation oder Updateprüfung auf Hardware.

## Ergänzungen für Profilfarben und Profilbanner · Build 23

Unter **Einstellungen → Designs → Profilbanner** ein Galeriebild auswählen. Den Ausschnitt über Zoom und beide Achsen einstellen und erst nach der Vorschau speichern. Die App rendert den gewünschten Ausschnitt mit 1200 × 400 Pixeln in eine neue JPEG-Datei. Sie behält das Original in der Galerie bei. Das Banner steht oberhalb des Profilbildes. „Banner entfernen“ löscht den gespeicherten Ausschnitt. Ohne Banner ist keine Fläche reserviert.

Die Profilfarbe wirkt nur im geöffneten Profil. Zurücksetzen stellt die Farbgebung des Betrachters wieder her. Die ursprüngliche lokale Auswahl wird beim Update weder gelöscht noch ungefragt veröffentlicht. Die App verändert für diese Funktion keine Telegram-Chat-Themes. Die kontobezogene lokale Speicherung der Profilfarben und Banner ist in diesem Build aktiv.

**Grenze der ausgelieferten Pakete.** Es gibt im Projekt keine konfigurierte Blitz-Profiladresse und keinen bestätigten Telegram-Bot für die Profilfreigabe. Die Pakete zeigen den lokalen Modus an. Andere Geräte können Farben und Banner in diesem Stand noch nicht abrufen. Der Servercode unter [profile_service](profile_service) wurde lokal getestet, aber nicht öffentlich betrieben. Ohne aktiven Dienst ist kein Nachweis mit echten Telegram-Konten möglich.

### Was für die gemeinsame Sichtbarkeit fehlt

1. Einen dafür vorgesehenen Telegram-Bot über BotFather mit einer Main Mini App auf der eigenen HTTPS-Domain einrichten. Eine eigene, vertrauenswürdige Domain verwenden. Keine Schreibrechte auf Chats oder Zugriff auf Nachrichten erforderlich. Die numerische Bot-ID und die öffentliche HTTPS-Adresse können mitgeteilt werden. Das Token bleibt ausschließlich im geheimen Speicher des Servers.
2. Auf Blitz eine Python-Laufzeit mit aktuellem Pillow und einem WSGI-Server wie Gunicorn vorsehen. Im Ordner `profile_service` den Einstiegspunkt `service:application` verwenden. `PROFILE_DB` auf eine persistente, private SQLite-Datei außerhalb öffentlich erreichbarer Verzeichnisse setzen. `PROFILE_BOT_TOKEN` als Secret für den Dienst setzen. Eine Instanz mit persistentem Datenträger verwenden. HTTPS vor dem Dienst terminieren. Nur POST auf `/v1/profile` zulassen, Größe auf 1.150.000 Bytes begrenzen, Anfrageraten begrenzen und keine Inhalte, Startdaten oder Identitätsnachweise protokollieren. Die Profilfreigabe hat keine Verbindung zum Push-Dienst.
3. Die öffentliche HTTPS-Adresse als `PROFILE_ORIGIN` ohne Pfad oder abschließenden Schrägstrich und die numerische Bot-ID als `PROFILE_BOT_ID` in die Flutter-Buildkonfiguration aufnehmen. Für beide Plattformen neu bauen. Diese Werte sind öffentlich. Das Token darf weder in den Build noch ins Repository.
4. Vor Freigabe mit einem Testbot die tatsächliche Telegram-Übergabe prüfen. Die App verwendet nach Zustimmung die signierten Startdaten der Main Mini App. Der Dienst prüft deren Signatur und Alter, leitet die Nutzer-ID daraus ab und erlaubt Änderungen nur für diese ID. Beim Lesen erhält der Dienst auch die angefragte Profil-ID. Freigegebene Banner und Farben sind für andere angemeldete Nutzer sichtbar. Beide Testkonten müssen der Verbindung zustimmen. Bei beiden jeweils eigene Farbe und eigenes Banner speichern, das Gegenprofil öffnen, ändern und entfernen. Die Chatgestaltung muss dabei unverändert bleiben.

Die Server-Tests mit zwei simulierten Identitäten prüfen Kontotrennung, Zurücksetzen, Ablehnung fremder Änderungen, abgelaufene und verfälschte Nachweise sowie die Entfernung eines eingebetteten JPEG-Kommentars. Flutter-Tests prüfen die 3:1-Geometrie, die JPEG-Abmessungen, die Anzeige einer fremden Profilfarbe mit Banner, das Ausbleiben lokaler Änderungen beim Betrachter und den Rückfall ohne Banner. Kein echter Galerie- oder Netzwerktest auf einem Telefon.

## Finale Downloads · 0.2.5+23

[Android-Build](https://github.com/tnttommyf/mancAgram/actions/runs/51440734790) und [iOS-Build](https://github.com/tnttommyf/mancAgram/actions/runs/51440727489) sind aus demselben Quellstand `95e8426` erfolgreich abgeschlossen. Flutter-Analyse ohne Befund, 261 Flutter-Tests und zwei lokale Python-Diensttests bestanden. Die WSGI-Schnittstelle wurde lokal mit synthetischen Telegram-Nachweisen auf Abruf, Speicherung und Ablehnung unberechtigter Änderungen geprüft. Der Dienst ist nicht eingerichtet.

Beide Pakete enthalten die 16 neuen Originalbilder. Die bisherigen Motive, das Logo und die Töne sind bytegenau erhalten. Die Paketkennung ist jeweils `com.mancagram.app`. Bei der APK stimmen das geprüfte v2/v3-Signaturzertifikat und das Zertifikat von 0.2.4 überein. Die IPA ab iOS 15 muss mit dem bisherigen Apple-Team und der gleichen effektiven Bundle-ID signiert werden. Die App für das Update nicht löschen. Geräteinstallationen, echte Konten und Zustellung im Hintergrund bleiben ungeprüft.

Beide verschlüsselten ZIP-Dateien wurden nach dem Hochladen vollständig abgerufen und mit den geprüften Archiven verglichen. Die entpackten Dateien waren mit den erstellten Paketen identisch. Für Android ist ein Entpacker mit AES und ZIP-LZMA nötig. 7-Zip funktionierte, bsdtar konnte diese Kombination hier nicht lesen.

| Download | SHA-256 des verschlüsselten Archivs |
| --- | --- |
| [Android](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-android/mancAgram-0.2.5.apk.zip) | `f7c94026cf4b7f608722a55174aa5cea77468cc902fd8b44351bda632db0f76a` |
| [iOS](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-ios/mancAgram-0.2.5.ipa.zip) | `5dfd8efb2cf3efbb2248039a41ace5742ecf9188749cf4242581a64baa74d050` |
