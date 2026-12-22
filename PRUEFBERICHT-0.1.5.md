# mancAgram 0.1.5 · Build 6

**Your Chats. Your Style.**

Der [Quellstand aa35dd2](https://github.com/tnttommyf/mancAgram/tree/aa35dd2c962f084e40b342dde154c7966223f0af) basiert auf 0.1.4. Bestehende Konten, Sitzungsspeicher, Datenbankschlüssel, Zugangsdatenübergabe und App-Kennung wurden beibehalten. Die Anmeldung setzt jetzt zusätzlich ein flüchtiges Merkmal für die Begrüßung. Diese wird erst nach Autorisierung und erfolgreicher Ermittlung des eigenen Kontos angezeigt.

## Designs und Profile

Unter **Einstellungen → Designs** befinden sich Oberflächenstil, 3D-Seifenblasen und Gruppendesigns. Luxury 3D und der Glaskugeleffekt sind bei fehlender Einstellung aktiv. Soft Glass verwendet schwächere Reflexe und weichere Konturen. Die Darstellung für Glaselemente und Avatare kommt aus einer gemeinsamen Einstellung oberhalb der Navigation. Beide Modi teilen sich das Layout. Das Motiv wechselt beim Umschalten nicht. Gespeicherte Designkombinationen schließen die beiden Schalter bewusst aus. Gruppen übernehmen den globalen Stil und behalten ihre eigene lokale Farb- und Bildauswahl. Vor einer neuen Zuweisung wird die aktuelle Rolle mit Telegram geprüft.

Die 30 öffentlichen Motive umfassen zehn Standarddesigns und 20 Spezialdesigns einschließlich TNT Fury. Neu sind Ocean Dreams, Black Rose, Cherry Blossom, Cinema Luxury, Sweet Candy Dreams, Jungle Adventure, Teddy Wonderland, Ghost Friends, Magic Mushroom Forest I und II sowie Crystal Glass. Die 22 neuen WebP-Ausschnitte enthalten ausschließlich die oberen und unteren Dekorationen. Die mittlere Fläche verwendet die jeweilige Farbpalette. Die Ausschnitte bilden jeweils einen Teil des Referenzmotivs ab. Die vollständigen Referenzbilder, deren Beispieldaten, Statussymbole und Navigation sind nicht eingebunden. Für die Abstände auf kleinen Bildschirmen wird das obere Motiv je nach Platz beschnitten.

**Lisa bleibt gesperrt.** Ohne einen Dienst, der eine Telegram-Identität unabhängig prüft und die persönlichen Dateien ausschließlich an diese Identität ausliefert, ist kein sicherer automatischer Abruf eingerichtet. Die bisherige lokale Importlogik ist für Lisa gesperrt. Lokale Altdateien werden weder gelöscht noch für andere Konten freigeschaltet. Eine Entfernung bereits importierter Bilder ist weiterhin möglich. Keine private Telegram-ID, Familienfotos oder öffentliche Download-URL für private Bilder wurden ergänzt.

Der Bildbetrachter öffnet die verfügbare große Bildversion. Er unterstützt Doppeltipp, Zwei-Finger-Zoom und Seitenwechsel. Bei Gruppen und Kanälen werden bis zu 100 zugängliche Einträge zu Bildwechseln abgefragt. Für das eigene Hauptbild und das öffentliche Ersatzbild gibt es separate Zugänge. Telegram entscheidet über die Sichtbarkeit. Nutzer ohne verfügbares Bild erhalten kein erfundenes Foto.

## Bedienung

- Die stille Begrüßung dauert sechs Sekunden. Bei reduzierter Bewegung wird sie verkürzt. Wiederhergestellte Sitzungen starten die Sequenz nicht. Die Chatliste kann währenddessen laden.
- Zwischen Alle und dem feststehenden Ende der Leiste lassen sich Privat, Gespeichert, Boxing und eigene Ordner per langem Drücken ziehen. Die neue Reihenfolge verwendet stabile Schlüssel. Pins und Mitgliedschaften bleiben erhalten.
- Der Home-Knopf in den Einstellungen und den angebundenen Unterseiten führt zu Alle. Die Profilbearbeitung fragt bei geänderten Eingaben nach. Modale Auswahlfenster und systemeigene Dialoge behalten ihre eigenen Schließen- und Bestätigungsaktionen.
- Die Verlaufsliste lädt am oberen Rand und bei unzureichender Füllung automatisch nach. Sie stoppt, wenn eine Seite keine älteren Einträge mehr liefert. Mehrfach gelieferte IDs bleiben eindeutig. Bei ungelesenen Nachrichten sucht die App vom aktuellen Verlauf aus die erste eingehende Nachricht hinter der bekannten Lesegrenze. Große ungelesene Bestände können mehrere Abfragen benötigen. Manuelles Scrollen beendet diese Suche.
- Reine Emoji-Nachrichten ohne Formatierungen werden nach Graphemzahl mit 64, 48 oder 40 logischen Pixeln dargestellt. Die tatsächliche Glyphengröße hängt von der Plattform und der Schriftgrößeneinstellung ab. Für Vorschläge werden lokale deutsche und englische Stichwörter der Emoji-Bibliothek mit priorisierten Zuordnungen kombiniert. Ein einzelnes Suchwort kann direkt als Emoji gesendet werden. Mehrteilige Entwürfe werden beim Antippen ergänzt.
- Die iOS-Umwandlung liest Ogg-Paketgrenzen einschließlich Seitenübergängen, die Opus-Frameanzahl und die Paketdauer. Sie erstellt eine temporäre CAF-Datei. Unterstützt sind ein oder zwei Kanäle mit einheitlicher Paketdauer. Beschädigte oder wechselnd gerahmte Streams können weiterhin fehlschlagen. Bei erkennbaren MP3- und M4A-Dateien mit unpassender Dateiendung wird eine passende temporäre Kopie verwendet. Während des Ladens wird eine Fortschrittsanzeige gezeigt. Die aktive Audiozeile bleibt beim Scrollen erhalten. Beim Verlassen des Chats endet die Wiedergabe.
- Aufnahmegesten, Telegram-Transkription, manuell gestartete Videos, Sticker, GIFs und die Funktionen des [Updates 0.1.4](PRUEFBERICHT-0.1.4.md) wurden beibehalten. Die dort dokumentierten Grenzen des Boxing-Angebots, der Gruppen-Audioanbindung und einzelner Telegram-Sonderfälle bestehen fort. Eine neue lizenzierte Quelle für vollständige Kampfkarten und Ergebnisdaten lag nicht vor.

## Tatsächlich geprüft

1. Flutter-Analyse ohne Beanstandungen und 85 bestandene Projekttests. Dazu gehören die beiden Stile für alle 30 öffentlichen Gruppendesigns, unabhängige Avatar-Einstellung, Ordnerreihenfolge nach dem erneuten Einlesen, Welcome-Auslösung, Emoji-Größen und Vorschläge, Wiederholungen in der Historie sowie die Medientests der Vorversion. Die UI-Tests verwenden kontrollierte Telegram-Antworten.
2. Vier ergänzende lokale Flutter-Tests prüften das Rendern von Ocean Dreams in beiden Modi und der Begrüßung, das Springen zur ersten ungelesenen Nachricht bei 47 ungelesenen Einträgen, den Vollbildbetrachter mit Doppeltipp und Wischen sowie den Home-Knopf aus der Stilauswahl.
3. Vier erzeugte Ogg/Opus-Proben mit 10, 20, 40 und 60 ms Paketdauer wurden umgepackt und mit FFmpeg dekodiert. Die Prüfsummen sämtlicher 387 Audiopakete stimmten vor und nach dem Containerwechsel überein. Das ist keine Prüfung des Apple-Audiodecoders.
4. Fünf Python-Tests des separaten Boxing-Sammlers bestanden. Die Telegram-Konfiguration wurde in GitHub Actions mit einem kurzlebigen Anmeldetoken ohne persönliches Konto geprüft.

## Offene Geräteprüfung

Es gab keinen Zugriff auf die privaten Telegram-Konten oder die beiden Smartphones. Noch offen sind die tatsächliche Installation über AltLoad und Android, die Übernahme der bestehenden Sitzungen, reale Zustellung, Mikrofon und Sperrbildschirm, Audio-Unterbrechungen, native Sticker- und Videodecoder, Emoji-Schriftbilder und Laufzeitverhalten bei großen echten Chatbeständen. Die elf neuen Bildreferenzen waren verfügbar. Separate Profil-, Soft-Glass- und Welcome-Referenzen lagen in dieser Arbeitsumgebung nicht vor. Die Gestaltung dieser Bereiche folgt den schriftlichen Angaben. Eine exakte visuelle Übereinstimmung und eine vollständige Prüfung aller einzelnen Untermenüs sind nicht belegt.

## Installationsdateien

[Build für iOS](https://github.com/tnttommyf/mancAgram/actions/runs/50949188807) und [Build für Android](https://github.com/tnttommyf/mancAgram/actions/runs/50949192900) sind erfolgreich durchgelaufen. Beide enthalten Version 0.1.5, Build 6 und die Kennung `com.mancagram.app`. Archivstruktur, native Bibliotheken, Logo, sechs unveränderte Originalbanner und alle 40 öffentlichen Dekorationen wurden überprüft. Die Android-Signatur wurde gegen den bisherigen Zertifikatfingerabdruck verifiziert. Die IPA ab iOS 15 wird beim Sideloading signiert.

Beide AES-256-Archive wurden über die öffentlichen URLs abgerufen, verglichen und entschlüsselt. Die enthaltenen Pakete stimmten bytegenau mit den geprüften Builds überein. Die Kennwörter stehen ausschließlich in der privaten Übergabe.

| Paket | Bytes der ZIP | SHA-256 der ZIP |
|---|---:|---|
| [iOS](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-ios/mancAgram-0.1.5.ipa.zip) | 46 047 081 | `fba59803bc465db901c886a7f5e7c359e80f6050b74d0893d456a1e1a3d8faae` |
| [Android](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-android/mancAgram-0.1.5.apk.zip) | 82 340 803 | `223759a09e47b6f20678800551fa740273e2e779c83c8d315da6282deee5db50` |
