# mancAgram

Entwicklungsstand für iOS und Android. Keine Freigabe zur Installation oder für private Produktivkonten.

## Vorhanden

Flutter 3.50.3, Dart-Paket tdlib 1.8.71+1 mit nativer TDLib. Der Build-Hook bezieht Binärdateien des Paketmaintainers. Vor Freigabe Herkunft, Prüfsummen und Lizenzhinweise prüfen oder eigene TDLib-Builds verwenden.

* lib/session.dart initialisiert einen Client, erzeugt einen zufälligen Datenbankschlüssel pro Slot und verwendet Flutter Secure Storage. Kein Kontaktimport. Die UI öffnet aktuell nur Slot 0. Medien im Dateiverzeichnis sind durch den Datenbankschlüssel allein nicht verschlüsselt. iOS-Backup-Ausschluss vor Produktivbetrieb prüfen.
* lib/main.dart enthält Anmeldeschritte für bestehende Konten, eine Chatliste mit lokaler Titelsuche, Archivansicht, Textverlauf und Textversand. DE und EN folgen der Gerätesprache. Fehlermeldungen und nicht unterstützte Inhalte sind teilweise technische Rohwerte. Register, OTP-Sonderfälle und Wiederherstellung sind nicht vollständig. Die Plattformvorlagen enthalten noch die Flutter-Standardicons. Kein Release damit.
* lib/telegram.dart prüft vor der Weiterleitung die Quelle und jede Nachricht. Weiterleiten ist bisher nur als API-Methode vorhanden. Die Gruppensuche prüft die Rolle vor jeder Seite und filtert die Ergebnisse nach Gruppen-ID und Absender. Die UI unterstützt Username und ID. Die Mitgliederauswahl fehlt. Das Suchsymbol ist auch für Mitglieder sichtbar, deren Suche abgewiesen wird.
* Die Tests prüfen die native Linux-Bibliotheksversion und fünf Fälle mit simulierten Antworten. Echte Accounts, Zustellung, Geräte, Hintergrundbetrieb und die Schutzabfrage mit zwei Konten sind ungeprüft.

## Technische Grenzen und offene Arbeit

Grundlage ist das [TDLib-Schema](https://github.com/tdlib/td/blob/1b9efe84d6e9a2e2f6eadeeea32b0726d2b8c25d/td/generate/scheme/td_api.tl).

* Das Schloss steuert Telegram-Inhaltsschutz. toggleChatHasProtectedContent benötigt in privaten Chats zum Aktivieren Premium. Saved Messages, Bot- und Support-Chats sind ausgeschlossen. TDLib liefert Systemereignisse und processChatHasProtectedContentDisableRequest zum Bestätigen oder Ablehnen eingehender Anfragen. Die API hat keine Zielliste für Bots. Bei aktivem Schutz ist auch Muvy gesperrt. Keine Kopie oder erneuter Upload als Ausweichweg. Für Bot-Weiterleitung muss der Inhalt laut Telegram frei weiterleitbar sein. Eine freiwillige lokale Regel bräuchte zusätzlich ein abgestimmtes Protokoll für beide Geräte. Sie könnte andere Clients nicht binden und wurde nicht implementiert.
* setProfilePhoto mit is_public setzt ein öffentliches Ersatzbild. Die Hauptbilder unterliegen userPrivacySettingShowProfilePhoto und den tatsächlichen Regeln des Kontos. Keine unabhängigen privaten Alben pro Betrachter zusagen.
* updateUser liefert sichtbare Daten. Frühere Usernames sind nicht rückwirkend abrufbar. Nur nach transparenter Aktivierung lokal pro Konto und User-ID beobachten, Beobachtungszeit als solche kennzeichnen und Löschung anbieten.
* Gruppen-Audio benötigt neben joinGroupCall ein kompatibles natives Medienmodul wie tgcalls für Audio, Payload und Transport, Audio-Sessions und Hintergrundbetrieb. Startrechte vor der Aktion und serverseitig kontrollieren.
* registerDevice und processPushNotification benötigen APNs bzw. FCM, passende App-Identitäten und Signaturrechte. Sideloading kann Push-Rechte verlieren. Mit geschlossener App auf beiden Geräten testen.
* Für sechs Konten je einen eigenen TDLib-Client, Datenpfad und Schlüssel verwenden. Kontowechsel, Abmeldung, Benachrichtigungszuordnung und getrennte Einstellungen fehlen.
* Spotify braucht eine registrierte App und [Authorization Code mit PKCE](https://developer.spotify.com/documentation/web-api/tutorials/code-pkce-flow). Kein Client-Secret in der App. Kontozugriff und Wiedergaberechte mit beiden Konten prüfen.
* translateText und recognizeSpeech sind Telegram-Dienste. Sie garantieren keine lokale Verarbeitung. Geräteinterne Übersetzung und Spracherkennung pro Betriebssystem, Sprache und Modellverfügbarkeit prüfen. Keine automatische Cloud-Ausweichlösung.
* Boxing benötigt autorisierte Feeds, Quellenrechte, Zeitstempel und stabile Event-IDs für Terminänderungen. Nur öffentliche Inhalte ins Backend. Dienst und Erinnerungen fehlen.

Alle weiteren Anforderungen bleiben offen, insbesondere Originalgrafiken und Design, Ordner und Pins, Profile, App-Sperre, Secret-Chat-Oberfläche, Medien inklusive GPS-Bereinigung, Reaktionen, Stories, Bots, Moderation, Benachrichtigungen, Speicherverwaltung, Backup und Updates. Keine Medienübertragung implementiert.

## Prüfung und Builds

Mit Flutter im Projektordner flutter pub get, flutter analyze und flutter test ausführen. Für lokale Tests TELEGRAM_API_ID und TELEGRAM_API_HASH per --dart-define-from-file aus einer geschützten JSON-Datei außerhalb des Repositories beziehen. Eingebettete App-Kennungen lassen sich aus einem Client extrahieren. Keine persönlichen Anmeldecodes oder Backend-Schlüssel in Builds aufnehmen.

Die dauerhafte App-ID ist com.mancagram.app. Android benötigt SDK, Plattform, Build Tools und NDK. Gradle liest ANDROID_KEYSTORE_PATH, ANDROID_STORE_PASSWORD, ANDROID_KEY_ALIAS und ANDROID_KEY_PASSWORD aus der Umgebung. Kein Debug-Schlüssel für Releases. Schlüssel dauerhaft gesichert und separat wiederherstellbar aufbewahren. Zertifikatsfingerabdruck mit apksigner verify --verbose --print-certs prüfen und Update auf dem Zielgerät testen.

iOS benötigt macOS und Xcode, z. B. in einem privaten GitHub-Repository. Erst nach Klärung der Signiermethode und Entitlements IPA verpacken, Signatur, Bundle-ID und Installation prüfen. Keine CI ausgeführt.
