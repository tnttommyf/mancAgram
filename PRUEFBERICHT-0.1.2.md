# mancAgram 0.1.2 · Prüfbericht

Die Version ist ein Geräte-Test. Die ursprüngliche Funktionsliste gilt weiter. Änderungen an Mitgliedern und Gruppeneinstellungen wirken auf Telegram. Für die Abnahme bitte eine eigene Testgruppe mit einwilligenden Mitgliedern verwenden.

## Prüfgrenzen

Flutter-Tests verwenden, wo angegeben, konstruierte TDLib-Antworten. Die reale TDLib läuft im Starttest und im separaten Registrierungstest. Dabei gibt Telegram ein kurzlebiges Anmeldetoken aus. Kontodaten, Telefonnummern und Chats werden für diesen Test nicht benötigt. Kein Livezugriff auf private Konten oder Gruppen. Für visuelle Vergleiche lagen bei der Umsetzung keine neuen Referenz-Screenshots vor. Das App-Icon ist das unveränderte goldene A auf Schwarz aus 0.1.1. Das blau-silberne Original-Icon fehlt. Der Metallic-Blue-Banner bleibt Standard.

## Stand je Auftragspunkt

| Nr. | Implementierung und Prüfung | Grenzen und noch offene Geräteprüfung |
|---|---|---|
| 01 | Telegram-Fotos für Chats, Sender und Kontakte. Kleine Fotos lädt TDLib beim Aufbau einer sichtbaren Zeile. Gleichzeitige Downloads desselben Kontos werden zusammengefasst. Das Pin-Symbol liegt zusätzlich am Bild. Tests für aktualisierte und entfernte Fotos sowie parallele Anfragen. | Bei einem Ladefehler erneut antippen. Im Livekonto Cache, Fotoänderung, Kanal und Bot testen. |
| 02 | Lange auf eigenen Ordner drücken und horizontal ziehen. Flutter scrollt am Rand weiter. Erneutes Tippen auf den aktiven eigenen Ordner öffnet die Verwaltung. Tests für echte Ziehgeste, schmale Breite, Speicherung und Pins. | Systemordner sind fest. Kaltstart mit Gerätespeicher noch testen. |
| 03 | Menü wechselt nach Inbox-Zähler und manueller Markierung. viewMessages mit force_read und toggleChatIsMarkedAsUnread. Einstellungen verwenden readChatList für Hauptliste und Archiv. Tests für sofortige Anzeige, Fehler und konkurrierende Telegram-Updates. | Auf zweitem Client die Synchronisierung prüfen. Ordnersummen zählen Nachrichten. Manuelle Ungelesen-Markierung ohne Nachricht erscheint als Punkt am Chat. |
| 04 | Boxing nach Saved. Fünf Kategorien, RSS, Dublettenprüfung, Original-Links, Teilen und Übersetzungsversuch per Telegram. Öffentliche RSS-Dokumente im Parser geprüft. Aktualisierung beim Öffnen, Herunterziehen und alle 30 Minuten bei geöffnetem Feed. Lokale Benachrichtigungen bei Aktualisierung und manuell terminierte Erinnerungen mit fünf Vorlaufzeiten. | Nur Boxing News und Matchroom Boxing sind als direkte Feeds aktiv. Kein laufender Backend- oder Push-Dienst. Keine Instagram-Inhalte oder fremden Artikelbilder. Titelregeln können sich irren. Englischer Titel bleibt bei fehlender Übersetzung. Termine in Ortszeit selbst bestätigen, bearbeiten oder löschen. Keine automatische Absageerkennung. Android darf Erinnerungen verzögern. |
| 05 | Neutrale Grundfarben mit Bannerakzent, gerundete Flächen, Profilgalerie mit Namen und Fortschritt, separates öffentliches Foto, Notizen, Suche, ID-Kopie, Namensänderung, QR bei Username, Emoji-Status für Premium. | Kein exakter Referenzabgleich. Dialoge, ältere Unterseiten und Kontextmenüs sind nur teilweise umgestaltet. QR verwendet den öffentlichen Telegram-Link. |
| 06 | Namen aus Telegram-Nutzern und Chats, Avatar, Bot und verfügbare Admin- und Mitgliedstitel, Datum, Uhrzeit, Zustellmarkierungen, Vorschau von Antworten, Reaktionen, Medien und Textattribute. Tests für Namen, Breite, Spoiler, Hell und Dunkel. | Antwort öffnet den Nachrichtenkontext. Die Zeit belegt eine kleine eigene Zeile. Nicht alle Entity-Typen und Telegram-Sondernachrichten sind umgesetzt. Medien hängen von Systemcodecs ab, besonders WebM und Ogg auf iOS. Keine Wiedergabe geheimer Einmalmedien. |
| 07 | Letzte Aktionen als Verlauf mit Suche, Einzelaktionsfilter, Akteursfilter am Ereignis und Nachladen. Test für vorherigen und neuen Text aus dem Ereignis. | Nur von Telegram gelieferte Logdaten, üblicherweise bis 48 Stunden. Seltene Ereignisse sind zusammengefasst. Keine Rekonstruktion gelöschter Nachrichten. |
| 08 | Fünf Stile mit Standard als Vorgabe. Vorschau, Farbwähler, Unschärfe, Deckkraft, Kontur und Reset. Tests für alle Stile und Erhalt des Banners. | Aussehen auf beiden Geräten und bei eigenen Hintergrundbildern prüfen. |
| 09 | Lokale Wortliste mit deutschen und englischen Vorschlägen am Cursor. Beispielliste getestet. | Begrenzter Wortschatz. |
| 10 | Panel unter dem Textfeld, gespeicherte GIFs, GIF-Suche über Telegram-Inlinebot, Stickerpakete, Favoriten, zuletzt verwendete Sticker, Sticker-Suche, Paketverwaltung, Emoji-Tastatur mit Suche. | Nur bei passenden Chat-Rechten. Custom-Emojis als Nachricht fehlen. GIF-Suchbegriffe gehen bei aktiver Suche an den Telegram-Bot. Video-Sticker und Animationen müssen auf Geräten getestet werden. |
| 11 | Gerundeter Composer, Tastaturwechsel, lokale Vorschläge, Galerie, Dateien ausgewählter Typen, einfache anonyme Umfrage und Sprachaufnahme. Entwurfspfad bleibt erhalten. | Spotify nimmt einen eingefügten Songlink an. Keine Kontoanbindung, Musiksuche oder Now Playing. Dateiauswahl beschränkt, Bilder über Galerie. Mikrofon erst bei Aufnahme. |
| 12 | Schwebende Kopfleiste, Profil, Suche, Log und Benutzernachrichten. Angeheftete Nachricht mit Übersicht, Übersetzung geladener Texte sowie neuer Nachrichten, Sprachwahl und Original. | Übersetzung hängt von Telegram ab. Keine lokale Übersetzungsengine. Weitere Nachrichten nachladen. Stummschaltung zeigt die explizite Chat-Einstellung. |
| 13 | Profil über Namen und Bild, Rollenanzeige, Mitglieder und Suche, Notiz, Info, Übersetzung, Aktionen und horizontale Inhaltsfilter. Widget-Tests für Mitglied, Admin und Inhaber mit simulierten Telegram-Antworten. | Die Mitgliederliste zeigt bis zu 200 verfügbare Treffer, Inhalte bis zu 100 je Suche. Kein Gruppen-Voice-Chat. Dafür fehlt die native Audio-Engine. |
| 14 | Rechte vor Schreibzugriffen erneut über getChatMember prüfen. Telegram-Methoden für Name, Beschreibung, Foto, Gruppenart, Verlauf, eigene Einladungslinks, Reaktionen, Begrüßung hinzufügen, Topics, Rollen, Titel, Rechte, Anfragen und Slow Mode. Tests prüfen Rollen und Bearbeitungszugang. | Keine vollständige Gruppen-Appearance, keine komplette Verwaltung bestehender Begrüßungen, begrenzte Rechteauswahl. Telegram kann weitere Bedingungen setzen. Einzelne gespeicherte Änderungen sind getrennte Telegram-Aufrufe und können unabhängig fehlschlagen. Keine produktiven Schreibtests. |
| 15 | Link kopieren, Ordner, Suche, Übersetzung, Melden bei Freigabe und Verlassen nach Bestätigung. | Fordert Telegram konkrete Nachrichtenauswahl für eine Meldung, wird der Vorgang mit Hinweis abgebrochen. |
| 16 | Vierter Reiter mit Avatar der aktiven Sitzung. Über den Stift lassen sich Name, bearbeitbarer Username, Bio und Geburtstag mit oder ohne Jahr ändern. Telegram-QR mit und ohne öffentlichen Username. Test öffnet das aktive Profil und prüft die TDLib-Aufrufe für geänderte Felder. | Telegram entscheidet über Verfügbarkeit des Namens, Änderungsfristen und Sichtbarkeit. Änderungen werden einzeln übertragen. Live-Kontowechsel, QR und Foto-Privatsphäre auf Geräten prüfen. |

## Erweiterung des eigenen Profils

Über das eigene Bild ganz rechts öffnen. Das große runde Bild folgt den Telegram-Sichtbarkeitsregeln. Es ist nicht automatisch privat. Der kleinere Kreis zeigt das öffentliche Ersatzbild oder ein Weltkugel-Symbol zum Hinzufügen. Telegram kennt nur ein öffentliches Ersatzbild. Die Hauptbilder lassen sich durch Wischen ansehen und über die Bildverwaltung wechseln oder löschen. Das Profil lädt die Galerieseiten über TDLib nach.

Die zehn Profilfarben betreffen nur die eigene Ansicht dieses Kontos auf dem Gerät. Die Vorschau wird erst mit Speichern übernommen. Zurücksetzen stellt Metallic Blue wieder her. Telegram-Profilfarben und Header-Banner bleiben unverändert. Die Telefonnummer wird nur angezeigt. Der Stift öffnet den Editor für Name, Username, Bio und Geburtstag. Der Emoji-Status nutzt die Standardauswahl von Telegram bei Premium.

Die beiden Gruppenlisten verwenden die von TDLib für dieses Konto geladenen Chats einschließlich Archiv und die Rollen aus updateSupergroup und updateBasicGroup. Kanäle sind ausgeschlossen. Während der Synchronisation können Einträge und Mitgliederzahlen fehlen. Rollenwechsel wurden mit konstruierten Updates geprüft.

### Eigene Stories

- Fotos aus der Galerie werden lokal aus den Bildpunkten als JPEG mit 1080 × 1920 Pixeln aufbereitet. Videos müssen bereits als streambares MP4 mit HEVC, 720 × 1280 und Schlüsselbildern pro Sekunde vorliegen, höchstens 60 Sekunden. Abmessungen, Dateiendung und Dauer werden geprüft. Keine Videokonvertierung oder Prüfung der Schlüsselbilder. Telegram kann Videos ablehnen.
- Vor der Übertragung wird canPostStory geprüft. Die Auswahl startet mit ausgewählten Personen. Öffentlich bedeutet alle ohne Ausnahmen. Explizit bestätigen. Bei einer Änderung ersetzt die Wahl die bisherige Regel einschließlich eventueller Ausnahmen. Nur dem Client bekannte reguläre Telegram-Nutzer stehen in der Personenauswahl. Eine leere Auswahl ist nicht zulässig.
- Laufzeit 24 Stunden. Ein Upload-Start bestätigt noch keine Veröffentlichung. Aktive Stories über Meine Stories prüfen. Telegram entscheidet über Zuschauerlisten, Änderung der Bildunterschrift, Sichtbarkeit und Löschen. Keine Bearbeitung von Videoinhalten, Sticker-Overlays, Archivverwaltung oder Story-Reaktionen in dieser Ansicht. Keine echte Story veröffentlicht oder gelöscht.
- Zusätzliche Tests prüfen Farbwahl und Reset in beiden Helligkeitsmodi, abgelehnte Veröffentlichung, Kontotrennung für Story-Updates sowie Öffnen und Schließen ohne Bearbeitungsrechte.

## Testergebnisse

55 Flutter-Tests bestanden. Flutter-Analyse ohne Befunde. Im separaten Parserlauf mit öffentlichen Originaldaten enthielt der RSS-Feed von Boxing News 15 Einträge, der von Matchroom Boxing 0. Die Tests haben keine Nachrichten an echte Chats gesendet und keine produktiven Administratoraktionen ausgelöst.

## Sichere Installation und Abnahme

Beide Plattformen behalten com.mancagram.app, Buildnummer 3. Keine Änderungen an den Schlüsseln der Kontenspeicherung, den Datenbankpfaden, der Login-Oberfläche oder der API-Registrierung. Vorhandene Installationen nicht löschen. Auf dem iPhone mit derselben Apple-Identität, Team-ID, Bundle-ID und kompatiblen Schlüsselbundrechten signieren. Ein anderes Profil kann den Zugriff auf bestehende Daten verhindern. Ein Update mit erhaltenen Sitzungen ist erst nach Prüfung am jeweiligen Gerät bestätigt.

Die Archive enthalten eine vertrauliche Build-Konfiguration. Passwörter und entpackte Installationsdateien privat halten. Keine Telegram-Codes oder Chat-Inhalte für die Fehlerdiagnose hochladen.

## Geprüfte Installationspakete

Quellstand 5763ca5, Version 0.1.2+3. Beide GitHub-Läufe haben die Registrierung bei Telegram und die Konfiguration im kompilierten Paket überprüft. Fünf zusätzliche Python-Tests für den Boxing-Collector bestanden. Die Android-Signatur wurde lokal mit dem bisherigen Zertifikat geprüft. Die iOS-IPA ist für die eigene Signierung vorgesehen, ab iOS 15. Keine physische Installation, AltLoad-Prüfung oder Garantie für die Übernahme des Schlüsselbunds.

| Download | GitHub-Lauf | SHA-256 der AES-256-ZIP |
|---|---|---|
| [iOS](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-ios/mancAgram-0.1.2.ipa.zip) | [Build](https://github.com/tnttommyf/mancAgram/actions/runs/50925433743) | `3996f5339d44698ec4318c632a3c40720f0ef3b679aa40ac8295de9b4db31744` |
| [Android](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-android/mancAgram-0.1.2.apk.zip) | [Build](https://github.com/tnttommyf/mancAgram/actions/runs/50925444945) | `bc532ad7d0e1799c783be5d0d663fa8fe9044e0ac2ac9430ea2d689b5d5a2db9` |

Beide Archive wurden nach der Bereitstellung ohne Anmeldung erneut heruntergeladen und entschlüsselt. Jeweils genau eine Datei, bytegleich mit dem geprüften Paket. Die nativen Bibliotheken, die sechs Banner und das Logo wurden in beiden Paketen geprüft.
