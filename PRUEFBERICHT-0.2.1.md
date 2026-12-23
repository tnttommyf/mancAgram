# mancAgram 0.2.1 · Build 18

**Testversion auf Basis von 0.2.0+17.** Die App enthält lokale Funktionen und ausdrücklich getrennte Vorbereitungen für Blitz. Es wurde kein Blitz-Dienst eingerichtet. Die Tests ersetzen keine Abnahme mit echten Telegram-Konten und physischen Geräten.

| Luxury 3D | Soft Glass Clean |
|---|---|
| ![Gerenderter Gruppenentwurf mit Cinema-Rahmen](docs/0.2.1/cinema-luxury.png) | ![Gerenderter Gruppenentwurf im matten Stil](docs/0.2.1/cinema-soft.png) |

Die Aufnahmen zeigen Flutter-Widgets mit synthetischen Testdaten. Die Referenzgrafik ist kein App-Asset. Der Cinema-Rahmen selbst gehört zur Gruppenidentität und bleibt in beiden Oberflächen gleich.

## Stand der 30 Punkte

| Nr. | Bereich | Stand und Grenzen |
|---|---|---|
| 1 | Ordner | Langes Drücken und Loslassen öffnet das Menü. Bewegliche Ordner lassen sich ziehen. Alle und Archiv bleiben außen. Telegram-Chats verwenden viewMessages und die Ungelesen-Markierung. Die drei Nachrichtenmagazine führen lokale Leselisten für geladene Artikel. |
| 2 | Emojis | Nach TDLib-Versandbestätigung zählt die App einzelne Emoji-Sequenzen in Nachrichtentexten und Bildunterschriften pro Konto. Bis zu 30 Einträge nach Häufigkeit und letztem Einsatz. |
| 3 | GIF-Suche | Eingebettete Suche im Medienbereich mit drei Spalten, Telegram-Inlineabfrage, Versand und Schließen. Simulierter Telegram-Test mit „Notiert“. |
| 4 | Sticker | Größe im Chat auf 140 logische Pixel angehoben. Bestehende Medienwiedergabe bleibt erhalten. |
| 5 | Öffentliche Profile | Designs → Gruppen zeigt bekannte Inhabergruppen. Vor Bearbeitung und Speichern wird getChatMember geprüft. Live-Vorschau und lokaler Entwurf. Es erfolgt keine öffentliche Veröffentlichung. |
| 6 | Beschreibung | Acht Rahmenvarianten. Cinema mit gezeichnetem Filmstreifen, Popcorn, Rolle, dunklem Glas, Kopieren und Übersetzen. Variabler Text mit Links. Keine Freischaltung über einen frei wählbaren Gruppennamen. |
| 7 | Namenshistorie | Lokale Beobachtungen ab sichtbarer Mitgliedschaft oder Gruppenaktivität und Telegram-Nutzerupdate. Getrennt nach Konto, Gruppe und Nutzer-ID. Öffnen nur nach erneuter Rollenprüfung. Duplikatfilter und 90-Tage-Fenster, Bereinigung bei Kontoinitialisierung. Das Datum bezeichnet die Beobachtung. Offline-Änderungen und unbekannte Mitglieder können fehlen. Kein Muvy-Import. |
| 8 | Boxing | 5 logische Pixel zwischen Handschuh und Schriftzug. |
| 9 | Football | Artikel von BBC Sport, Sky Sports, kicker und Sportschau. Tabellen, Begegnungen und Resultate aus OpenLigaDB für die drei deutschen Profiligen, lokale Erinnerungen. Andere Wettbewerbe nur nach verfügbarer Berichterstattung. Kein vollständiger internationaler Datendienst. |
| 10 | True Crime | Polizeipresse, britisches Serious Fraud Office und National Crime Agency. Quellenlinks, Kategorien, Filter, Deutsch als Übersetzungsziel. Automatische Länder- und Inhaltsfilter sind fehlbar. Keine redaktionell garantierte Vollständigkeit oder sichere geografische Einordnung. |
| 11 | Sprache | 20 auswählbare Varianten, Systemvorgabe, lokales Speichern und arabische Schreibrichtung. Die zusätzlichen Sprachen decken Kernbegriffe und verfügbare Systemtexte ab. Viele Untermenüs, Dialoge und Statuszeilen verwenden weiterhin Englisch oder vorhandene feste Texte. Getrennte Sprachauswahl für die beiden neuen Magazine. |
| 12 | Schnellreaktionen | Grafische Auswahl, Suche, Kategorien, bis zu zwölf Reaktionen, Sortierung, gesonderter Doppeltipp und Telegram-Beschränkungen. |
| 13 | Reihenfolge | Gemeinsame Sortierung nach letzter Nachricht, bei gleichem Zeitstempel nach Eingang. Angeheftete Chats bleiben vorne. Getestet mit stummgeschalteten Einträgen und Duplikaten. |
| 14 | Kopfzeile | Gruppierter und zentrierter Titelblock mit Profilbild. Vorhandene Adminaktionen bleiben erhalten. |
| 15 | Profil | „Nachricht schreiben“ öffnet createPrivateChat ohne Kontaktpflicht. |
| 16 | Titel | Individueller Titel hat Vorrang vor Admin- oder Inhaberbezeichnung. Darstellung getrennt vom Namen. |
| 17 | Erstellen | Gruppe, Kanal, geheimer Chat, Kontakt. Nur createNewSecretChat mit Rückgabetyp chatTypeSecret wird als geheimer Chat akzeptiert. Kein Ersatz durch normalen Chat. |
| 18 | Telefonnummern | Fremdes Telefonnummernfeld im Profil entfernt. Keine lokale Suche in fremden Telefonnummernfeldern. Bei addContact bleibt share_phone_number deaktiviert. Eine selbst eingegebene Nummer kann weiter über Telegram gesucht werden. Freitext, Nachrichten oder selbst gewählte Namen werden nicht umgeschrieben. |
| 19 | Owner Dashboard | Lokale Anzeigeprüfung an getMe gebunden. Statistikbereiche ohne Zahlen. Keine Erfassung, keine echte Statistik oder Diagrammserie und keine Autorisierung von Serverzugriffen durch die App allein. |
| 20 | Umrandungen | Gemeinsame Glas- und Theme-Komponenten übernehmen die Kontoeinstellungen. Sprechblasen behalten ihre eigenen Rahmen. Keine vollständige Sichtprüfung jeder einzelnen Unterseite. |
| 21 | Chatmenü | Schwebende Glasliste mit Pin-Zähler, Archiv, Lesestatus, Stummschaltung und gesonderter Ordnerwahl. Die separate Menü-Referenz lag nicht vor. |
| 22 | Farben | Abgestimmte Paletten, Kontrast und persönliche Einstellungen. Keine pauschale Neufärbung der alten Full-Cover-Motive. |
| 23 | Zähler | Einheitliche Akzente für ungelesene Chats einschließlich stummgeschalteter Gruppen. |
| 24 | Seitliche Buttons | Kontrast für Mikrofon, Erwähnung und Reaktion angepasst. Bestehende rechte Positionierung der Sprungaktionen beibehalten. |
| 25 | Spotify | Statt manueller URL wird SpotifyNowBot zur Laufzeit auf Inlinefähigkeit geprüft. Die App kann vom Bot gelieferte Resultate auswählen und senden. Bot-Anmeldung, Suchumfang und Titelkarten sind live unbestätigt. Keine unabhängige Spotify-Websuche ohne autorisierten API-Zugang. Galerie, Dateien und Umfragen behalten ihren Ablauf. |
| 26 | iOS-Push | Profilumgebung bei der APNs-Registrierung auswerten, Empfangskennung von TDLib prüfen. Ein registriertes Token allein bestätigt keine Zustellung. Voraussetzungen unten. |
| 27 | Suche | Tippen außerhalb der globalen Suche entzieht den Fokus. Der Suchtext bleibt stehen. |
| 28 | Privatmenü | Nur Übersetzung, Hintergrund und Sprechblasen. Lokale Ton- und Vibrationsüberschreibungen für Direktnachrichten werden ignoriert. Telegram-Stummschaltung und Systemvorgaben bleiben wirksam. |
| 29 | Samsung | Vorsorgliche Speicherbegrenzung für das Einlesen von Bildern und Freigabe von Android-Miniaturbildern. Das Einlesen kann bei Dateien über einem Achtel des maximalen Java-Heaps, spätestens bei 48 MiB, abbrechen. Ohne Absturzprotokoll ist die tatsächliche Ursache unbekannt. Kein Nachweis einer Behebung. |
| 30 | Persönliches Design | Bestehende lokale Speicherung pro Kontoplatz und Telegram-ID mit Chat-Überschreibungen. Zwei getrennte Einstellungsobjekte mit derselben Chat-ID und erneutes Einlesen getestet. Kein Live-Test mit zwei realen Geräten. |

### Weitere Anforderungen

* Alle 20 Original-JPGs sind bytegleich mit den gelieferten Bildern. Eigene Kennungen f42 bis f61. Die Mitte passt sich bei langen Displays an, die äußeren Ränder bei breiteren Displays. Ältere Dateien wurden nicht ersetzt.
* Telegram-Stories nutzen die aktive Liste und Statusringe. Persönliche Veröffentlichungen, Archiv, Profil-Stories, Antworten und Reaktionen verwenden TDLib. Der Gruppenbereich öffnet reguläre Telegram-Stories und prüft vor der Veröffentlichung canPostStory. Telegram-Berechtigungen, Medienvorgaben und Boost-Beschränkungen gelten weiter.
* Exklusive mancAgram-Gruppen-Stories bleiben getrennt. Dienstvertrag für öffentliche Abrufe, Veröffentlichung, 24 Stunden Laufzeit, Reaktionen, Zuschauer, Löschung und Abonnements. Lokale Benachrichtigungspräferenz, deaktivierte Veröffentlichung. Kein eigener Premiumdienst und keine Werbung.
* Die neuen Magazine aktualisieren während der geöffneten Ansicht im 15-Minuten-Takt. Die App nutzt verfügbare Feedtexte und übersetzt diese über Telegram, sofern möglich. Fehlende Volltexte, Fotos, redaktionelle Zusammenfassungen und Übersetzungen werden nicht erfunden. Keine Instagram-Automatisierung. Verifizierte Zugänge und Nutzungsrechte fehlen. Kein serverseitiger Hintergrundversand für diese Magazine.

## Voraussetzungen für Blitz

Die öffentliche Gruppenansicht, der Gruppenrahmen, die exklusiven Stories, die Statistik und die Nachrichtenversorgung sind getrennte Dienste. Die Schnittstellen im Quellcode liegen in `lib/public21.dart`, `lib/group_stories.dart` und `lib/news21.dart`. Für die weitere Arbeit werden folgende Angaben benötigt.

1. Blitz-Projekt und Umgebung, HTTPS-Basisadresse und API-Version, gewünschte Region, getrennte Testumgebung und ein eingeschränkter Deployment-Zugang. Noch kein Deployment erfolgt.
2. Verifizierbarer Telegram-Identitätsnachweis für den Server mit kurzer Gültigkeit und Schutz gegen wiederverwendete Anfragen. Passende Bot- oder Login-Konfiguration und eine zugelassene Möglichkeit zur aktuellen Rollenprüfung in der jeweiligen Gruppe. Der Server muss die Identität selbst prüfen, fremde ID-Angaben verwerfen und bei nicht überprüfbaren Rechten ablehnen. Für Profil und Banner ausschließlich Creator, für Stories Creator oder nachweislich berechtigte Administratoren. Bei Rechteentzug erneute Prüfung vor jeder Änderung.
3. Datenbank, private Objektspeicherung mit kurz gültigen Abruflinks, Uploadgrenzen und Ablaufjob für Stories und zugehörige Medien nach 24 Stunden. Zugriff auf Zuschauerlisten einschränken. Freigabestatus getrennt von der Mitgliedschaft prüfen. Entwürfe dürfen nicht ungefragt veröffentlicht werden.
4. Owner-ID in serverseitiger Konfiguration, geschützte Statistik-Endpunkte mit eigener Berechtigungsprüfung, freigegebene Vertriebsschnittstellen für Downloadzahlen, freiwillige Registrierung mit Einwilligung und Löschweg. Definition von Aktivierung und Aktivitätszeitraum abstimmen. Keine personenbezogenen Daten aus Telegram-Chats in Statistiken übernehmen.
5. Lizenzierte Sportdaten und Nachrichtenquellen, API-Schlüssel und Limits, Bildrechte, gegebenenfalls freigegebener Meta-Zugang, Übersetzungsdienst für öffentliche Texte, Dublettenprüfung, Zeitplan, Redaktion und Zustellungsdienst. Für zusätzliche Spotify-Suche eine Spotify-App mit zulässigem OAuth-Ablauf und registriertem Rücksprungziel. Keine Spotify-Passwörter.
6. Schlüssel ausschließlich in den jeweiligen geschützten Konfigurationen hinterlegen. Keine privaten Schlüssel, Login-Codes, Telegram-Sitzungen oder fremden Telefonnummern im Repository, in Chatnachrichten oder in der App-Konfiguration veröffentlichen.

## iOS und Android

Das iOS-Archiv wird ohne Apple-Signatur erstellt. Für ein Update wie bisher mit derselben Identität, demselben Team und derselben effektiven Bundle-ID signieren. Die App nicht vorher löschen. Für APNs muss die endgültige Signatur das passende aps-environment enthalten. Dazu gehören die Push-Fähigkeit für die App-ID, ein passendes Provisioning-Profil und ein für das Bundle zugelassener Push-Versandweg bei Telegram. Der Hintergrundmodus remote-notification ist konfiguriert. Eine Sideload-Signatur ohne Push-Berechtigung kann durch Dart-Code nicht repariert werden. Lokaler Empfang oder eine erfolgreiche Registrierung ist kein Nachweis eines zugestellten Remote-Pushs. Fokus, Stummschaltung, Hintergrundbudget, erzwungenes Beenden und vom System dargestellte Badge-Werte bleiben externe Faktoren.

Für den Samsung-Fehler fehlt ein anonymisierter Stacktrace mit Fehlertyp, Modell, Betriebssystemversion und Auslöser. Die neue Speicherbegrenzung schützt einen konkreten Pfad. Sie lässt keine Aussage über native TDLib-Fehler, Hintergrunddienste oder die Ursache der früheren Systemmeldung zu. Keine automatische Löschung von Nutzerdaten oder Cache-Verzeichnissen.

## Prüfumfang

* Der Quellstand für beide Builds ist `679eb915091e04d300ceae9ea2b833b3028e5a23`. Beide GitHub-Läufe prüfen die Telegram-App-Konfiguration ohne Benutzerkonto. Der Login mit einer echten Telefonnummer wurde nicht getestet.
* Ein zusätzlicher Testlauf prüfte die Flutter-Sprachdelegaten für 20 Varianten und die Schreibrichtung. Vier Kombinationen aus Plattform und Glasstil prüften Privatmenü, verweigertes Speichern nach Rollenverlust, Laden der Schnellreaktionen und eine simulierte Spotify-Inlineauswahl.
* Die 20 neuen Motive wurden in beiden Glasstilen mit jeweils 360 × 640 und 430 × 932 logischen Pixeln verglichen. 80 Paare der Chatübersicht mit Testdaten ergaben in den Flutter-Plattformmodi pixelgleiche Ergebnisse und nach drei Sekunden identische Bilder. Auch die beiden Cinema-Entwürfe wurden in beiden Modi gerendert. Das ist keine Prüfung von OEM-Schriftarten, System-Emojis oder physischen Displays. Einzelne Emoji-Zeichen der Ordnerleiste wurden vom Test-Renderer als fehlende Glyphen dargestellt.
* Feedparser mit realen öffentlichen Abrufen geprüft. Bei diesem Lauf wurden 80 BBC-, 22 Sportschau-, 20 kicker- und 20 Sky-Sports-Einträge gelesen. Die Polizeiquellen ergaben nach den Filtern 7, 1 und 1 Treffer. Die Zahlen sind Momentaufnahmen vor der Zusammenführung. Das Datenformat von OpenLigaDB wurde stichprobenartig geprüft.
* Keine physischen Geräte oder eingeloggten Testkonten. Offene Abnahme umfasst Update über 0.2.0 mit Sitzungserhalt, gleichzeitige reale Konten, Chat- und Story-Synchronisierung, Telegram-Rechte, GIF- und Spotify-Bot, Vibration, APNs bei gesperrtem Bildschirm und im Hintergrund, reale Tonwiedergabe und Samsung-Langzeitbetrieb. Es gab keinen Zugriff auf eine bestätigte historische Muvy-Datenquelle.
* Statische Flutter-Analyse ohne Beanstandung. 210 Tests des Build-Stands lokal bestanden. Der Linux-Workflow hat die Flutter-Tests ebenfalls bestanden. Auf macOS liefen Analyse und Kompilierung. Die fünf zusätzlichen Prüfungen in `test/integration21_test.dart` liefen separat lokal. Beide Release-Builds wurden erfolgreich erstellt.
* Die APK verwendet dasselbe Signaturzertifikat wie 0.2.0. Android-Signaturen v2 und v3 wurden geprüft. Bundle-ID und Android-Paketname sind weiterhin `com.mancagram.app`. Die IPA benötigt lokale iOS-Signierung. In beiden Paketen wurden der Versionsstand, der Erhalt der bisherigen Motive, 84 öffentliche Szenendateien, 20 Chat-Hintergründe, acht Töne und das Logo geprüft. Beide AES-256-Archive wurden über die veröffentlichten URLs erneut heruntergeladen, entschlüsselt und mit den jeweiligen Paketen byteweise verglichen.

## Installationsarchive

| Ziel | Download | SHA-256 des verschlüsselten Archivs |
|---|---|---|
| Android | [Signierte APK](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-android/mancAgram-0.2.1.apk.zip) | `30cbfb82a7db1a2da533afef493ec7d2c13c6419d245ab5388b21e467d868f84` |
| iOS | [IPA zur lokalen Signierung](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-ios/mancAgram-0.2.1.ipa.zip) | `39b4b3b4a74ed4e82b57f0d5c12ebe08f488e665064aed182543a7c50f48d74b` |

Die Kennwörter stehen ausschließlich im privaten Übergabekanal.
