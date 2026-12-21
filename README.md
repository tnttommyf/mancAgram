# mancAgram

Privater Telegram-Client für Android und iOS in Entwicklung. Das Repository ist öffentlich. Beide Apps verwenden dauerhaft `com.mancagram.app`. Version 0.1.0 liegt als privater Geräte-Test vor. Keine öffentliche Freigabe.

## Geprüfter Paketstand 0.1.0

- Android ab API 24, Versionscode 1. Release-APK mit Signatur v2 und v3. Der geprüfte Fingerabdruck stimmt mit dem im Projekt hinterlegten öffentlichen Zertifikat-Fingerabdruck überein.
- iOS ab 15.0, unsignierte IPA im ZIP. Vor Installation muss das Sideloading-Werkzeug die App und ihre Frameworks signieren.
- Beide Archive wurden auf Lesbarkeit, native ARM64-Bibliotheken, Originalgrafiken, App-Identität und fehlende Standortberechtigungen geprüft. 28 Flutter-Tests und fünf Tests des separaten Boxing-Dienstes bestanden. Sechs echte TDLib-Instanzen starteten im Test bis zur Parameterabfrage.
- Ausstehend sind unter anderem die Signierung über AltLoad, die Installation und der Betrieb auf physischen Geräten. Die Prüfergebnisse belegen keine vollständige Funktion auf dem Gerät. Die App-Pakete gehören wegen der enthaltenen API-Konfiguration ausschließlich in eine geschützte Übergabe.

## Entwicklungsstand

Die folgenden Funktionen sind im Code verbunden. Der Build prüft das Format der Telegram-Zugangsdaten. Die Anmeldung und der Livebetrieb auf Geräten sind noch ungeprüft.

- TDLib mit eigenem Datenbankpfad und zufälligem Schlüssel pro Sitzung. Anmeldung per Telefonnummer, Login-Code, Passwort und E-Mail-Schritten. Bis zu sechs lokale Kontoplätze, Wechsel, Abmeldung und ungelesene Nachrichten aus der Hauptliste. Keine Übernahme des Telefonbuchs. Kontakte stammen aus Telegram.
- Horizontale Ordner mit Mehrfachzuordnung und eigener Pin-Reihenfolge. Einen Chat lange drücken für Zuordnung, Anheften, Verschieben, Archiv und Ungelesen-Markierung. Eigene Ordner lassen sich per langem Druck umbenennen, verschieben und löschen. Saved öffnet den eigenen Telegram-Chat direkt.
- Light, Dark und System, DE/EN, Banner aus der Galerie, automatische Akzentfarbe, Farbwahl, Schriftgröße, separates Chat-Hintergrundbild. Die sechs Originalbanner sind eingebunden. Bei der ersten Anmeldung ist Metallic Blue voreingestellt. Die App-Icons stammen aus dem separat hochgeladenen goldenen A. Die beiden weiteren Winterbilder liegen separat unter assets/additional und sind im App-Paket nicht enthalten.
- Globale Suche über die Eingabetaste oder das Suchsymbol. Öffentliche und eigene Chats sowie Nachrichten, Medien, Dateien und Links. Im Chat zusätzlich Absender-ID, Datum, Erwähnungen, angeheftete Nachrichten und umgebende Nachrichten zum Treffer. Die vollständige Navigation und öffentliche Gruppen-Vorschau sind noch offen.
- Textverlauf und Versand, Entwürfe, Wischantwort, Reaktionen, Bearbeiten, Löschen, Mehrfachauswahl, Weiterleiten und Kopie mit Rechteprüfung, Empfängersuche und Speichern. Der aktuelle Entwurf unterstützt Text. Für Bilder läuft die Auswahl über die Galerie. JPEG und PNG entstehen aus neu dekodierten Pixeln. PNG erhält die Auflösung, die ursprüngliche Datei wird nicht versendet. Album, Spoiler und Timer sind von Telegram abhängig. Der Viewer unterstützt reguläre Bilder. Einmalmedien werden noch nicht angezeigt.
- Einzelübersetzung und Spracherkennung über Telegram auf ausdrückliche Aktion. Keine externe KI und kein privates Chat-Backend. Die Verfügbarkeit hängt vom Konto und der Nachricht ab. Keine lokale Sprachverarbeitung bisher.
- Profil per Chat-Titel, auswählbare ID und Username, sichtbare Profilfotos, Bio, Geburtstag, gemeinsame Gruppen, Notizen. User History ist pro Benutzer ausgeschaltet, bis die Beobachtung ausdrücklich gestartet wird. Gespeichert werden sichtbare primäre Usernames mit Beobachtungszeit. Keine rückwirkenden Namen. Fehlende Angaben zählen nicht als Änderung. Der Verlauf lässt sich löschen.
- Profilbilder und öffentliches Ersatzbild über TDLib, Sichtbarkeitsregeln, blockierte Nutzer, aktive Sitzungen. Änderungen der Privatsphäre ersetzen bestehende Ausnahmen erst nach Bestätigung und Prüfung des letzten geladenen Regelstands. Telegram kennt keine getrennten privaten Fotoalben pro Betrachter.
- PIN und optionale Gerätebiometrie über alle Konten. Start gesperrt bei eingerichteter PIN. Inaktivitätszeiten beziehen sich auf das Verlassen der App. Speichert einen gesalzenen PIN-Prüfwert im sicheren Speicher. Eine UI-Sperre schützt keine bereits aus dem Betriebssystem kopierten Medien.
- Admin-Log mit Telegram-Ereignissen und Gruppensuche nach User-ID oder Username. Vor jeder Suchseite wird die Rolle geprüft. Filter auf Chat-ID und Absender verhindern fremde Gruppentreffer. Das Log zeigt bisher Ereignistyp, Zeitpunkt und Akteur, keine vollständigen Detailansichten.

## Weiterleitungsschutz

[TDLib 1.8.71](https://github.com/tdlib/td/blob/1b9efe84d6e9a2e2f6eadeeea32b0726d2b8c25d/td/generate/scheme/td_api.tl) stellt `toggleChatHasProtectedContent` und `processChatHasProtectedContentDisableRequest` bereit. Im privaten Chat erfordert die Aktivierung Telegram Premium. Telegram bestimmt, wann eine Zustimmung angefordert wird. Saved Messages, Bot- und Support-Chats sind als Quelle ausgenommen. Bei geschützter Quelle gibt es keine Bot-Ausnahme, auch nicht für Muvy. Kopieren oder erneutes Hochladen als Umgehung ist ausgeschlossen. Ungeschützte Nachrichten können bei vorhandenen Rechten an Bots weitergeleitet werden. Eine freiwillige lokale Regel bräuchte ein separates, authentifiziertes Einverständnis beider Clients und könnte andere Clients nicht binden. Sie ist nicht aktiviert.

## Offene Entwicklung

Der ursprüngliche Projektauftrag bleibt der Maßstab. Wesentliche offene Teile sind unter anderem

- Vollständige Suche, Discover, vollständige Kontakt- und Profilaktionen, Suchnavigation, Gruppenverwaltung, Mitgliederauswahl, erweiterte Admin-Logdetails und Gruppen-Audio. Letzteres braucht zusätzlich zu TDLib eine native Telegram-kompatible Medien-Engine, Audioberechtigungen und Hintergrundbetrieb.
- Stories, Bots und Mini-Apps, weitere Nachrichtentypen, Editor, Downloads, geschützte Medien, Übersetzung des ganzen Chats, lokale Sprachmodelle, Benachrichtigungen, 2FA-Verwaltung und Secret-Chat-Oberfläche.
- APNs und FCM mit zugehörigen App-Identitäten, Sideloading-Entitlements und Tests bei beendeter App. Telegram-Push allein garantiert keine Zustellung durch das Betriebssystem.
- Spotify mit registrierter Redirect-URI und [PKCE](https://developer.spotify.com/documentation/web-api/tutorials/code-pkce-flow). Boxing benötigt freigegebene Feeds, Nutzungsrechte, stabile Event-IDs für Erinnerungen und einen eigenen Betrieb ausschließlich für öffentliche Nachrichten.
- Kosten- und Energieeinstellungen, App-Backup, Updates, vollständige Übersetzung der UI und Systemereignisse, Cache-Bereinigung, Ausschluss sensibler Dateien aus Geräte-Backups, Sicherheitsreview und Lasttests. Die TDLib-Datenbankverschlüsselung umfasst nicht alle Mediendateien.

## Entwicklung und Freigabe

Flutter 3.50.3 und die in pubspec.lock fixierten Abhängigkeiten verwenden. Das Dart-Paket tdlib bezieht native Binärdateien über einen Build-Hook. Vor einer Freigabe Herkunft, Prüfsummen und Lizenzanforderungen separat prüfen.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
```

Der manuell gestartete Workflow „Mobile compatibility“ prüft den öffentlichen Code ohne Zugangsdaten. Ein isolierter Job prüft, ob das Repository-Secret TELEGRAM_API_HASH gesetzt ist und das erwartete Format besitzt. Er hat keinen Checkout und gibt den Wert nicht aus. Die Kompilierungsjobs erhalten dieses Secret nicht. Debug-APK und unsignierte iOS-Prüfpakete werden nicht veröffentlicht. Das Build-Secret kann nicht aus GitHub zurückgelesen werden.
Der zweite manuelle Workflow „Encrypted device builds“ läuft auf main. Er übergibt das Secret aus GitHub Actions über eine temporäre Datei an Flutter und unterdrückt die Ausgabe der eigentlichen Kompilierung. Die IPA und die noch unsignierte APK werden auf dem Runner mit age für den öffentlichen Empfängerschlüssel in tool/build-recipient.txt verschlüsselt. Nur die verschlüsselten Artefakte gehen für einen Tag an GitHub Actions. Den privaten Entschlüsselungsschlüssel außerhalb von Git sichern. Keine unverschlüsselten Artefakte, APKs oder IPAs in öffentliche Releases hochladen. Der API-Hash lässt sich aus einem installierbaren Paket extrahieren.

Vor jedem privaten Build die Workflow-Datei, die Projektänderungen, Abhängigkeiten und den Empfängerschlüssel prüfen. Das Repository-Secret nur für vertrauenswürdige Änderungen auf main verwenden. Deployment-Zugriff und Schreibrechte auf vertrauenswürdige Personen beschränken.


Für Android wird der private PKCS#12-Schlüssel außerhalb von Git verwahrt. Im verschlüsselten Workflow ist MANCAGRAM_OFFLINE_SIGNING=1 gesetzt. Nach dem Entschlüsseln signiert der Entwickler die APK mit apksigner außerhalb von GitHub und prüft das Zertifikat. Für einen direkt signierten lokalen Build erwartet Gradle ANDROID_KEYSTORE_PATH, ANDROID_STORE_PASSWORD, ANDROID_KEY_ALIAS und ANDROID_KEY_PASSWORD im geschützten Build-Prozess. Vor jeder Freigabe den Zertifikat-Fingerabdruck mit dem ersten Schlüssel vergleichen. Die Paket-ID und das Signaturzertifikat müssen gleich bleiben und der Versionscode steigen. Die iOS-Archivstruktur allein belegt keine AltLoad-Kompatibilität. Eine reale Installation, Signierung, Entitlements und ein Update auf beiden Geräten sind vor Freigabe erforderlich.

## Grafik- und Signaturprüfung

Das Verzeichnis `assets/originals/` erwartet die Dateinamen `metallic-blue`, `cherry-gold`, `black-gold`, `galaxy`, `christmas`, `new-year` und `logo` mit der jeweiligen Dateiendung .jpg, .jpeg, .png oder .webp. Die App lädt verfügbare Banner direkt. `dart run tool/brand.dart` prüft die Vollständigkeit und leitet ausschließlich die von den Betriebssystemen benötigten Icongrößen aus dem Logo ab. Das Seitenverhältnis bleibt erhalten, bei nicht quadratischen Icons wird die freie Fläche in der Eckfarbe gefüllt. Das Skript überschreibt keine Originaldateien.

`tool/verify_android.sh pfad/zur.apk` prüft mit den Android Build Tools die vorgesehene Signatur, Paket-ID, App-Bezeichnung und unerwünschte Berechtigungen. Im Prüfskript steht ausschließlich der öffentliche Zertifikat-Fingerabdruck.

Die private Paketkontrolle läuft mit Python 3.11 oder neuer über `python3 tool/inspect_mobile.py <Datei.ipa oder Datei.apk>`. Das Skript liest das Archiv lokal, prüft die nativen App- und TDLib-Bibliotheken und vergleicht alle sieben Originalgrafiken byteweise. Für die IPA prüft es zusätzlich den Anzeigenamen, die Bundle-ID und fehlende Standortabfragen. Für Android ist die separate Signaturprüfung erforderlich. Die Prüfsumme ist zur Kontrolle beim Übertragen gedacht. Die zugestellten Dateien enthalten vertrauliche Build-Konfiguration und dürfen nur auf den beiden vorgesehenen Geräten verwendet werden.
