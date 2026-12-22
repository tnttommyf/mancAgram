# mancAgram 0.1.5 · Build 11

## Telegram-Anmeldung

Die App übernimmt den Zustellweg aus TDLib. Wenn Telegram den Code in einer App ankündigt, im bereits angemeldeten Telegram-Konto den Dienstchat „Telegram“ prüfen, auch im Archiv. Sicherstellen, dass das aktive Konto zur angegebenen Telefonnummer gehört. Keine Codes an andere Personen weitergeben.

- Android bereinigt internationale Rufnummern, prüft die Ländervorwahl und lässt Telegram auch eine Verifizierung per verpasstem Anruf anbieten. Dazu werden keine Anruflisten oder SMS ausgelesen. Wenn eine Antwort verspätet eintrifft, fragt die App den aktuellen Anmeldestatus bei TDLib ab.
- Die Codeansicht zeigt die Zielnummer, sofern geliefert. Ein neuer Code kann nur nach der von Telegram vorgegebenen Frist und mit zulässigem Folgeverfahren angefordert werden. Die App fordert keine Codes in einer Schleife an. Eine Korrektur der Telefonnummer ist direkt möglich.
- Über „Mit zweitem Gerät anmelden“ stellt TDLib einen temporären QR-Code bereit. Auf einem anderen Gerät mit demselben bereits angemeldeten Telegram-Konto unter Einstellungen → Geräte den Scanner zum Verknüpfen öffnen. Den QR-Code weder weitergeben noch hochladen. Telegram kann weiterhin die Zwei-Schritt-Bestätigung verlangen. Zurück zur Telefonnummer schließt den unbestätigten Client und öffnet dieselbe Datenbank wieder.
- Der Betreiber entscheidet über die Zustellung. Ein erfolgreicher Registrierungscheck bestätigt weder den Versand an eine bestimmte Telefonnummer noch den Eingang im Telegram-Dienstchat. Es gab keinen Zugriff auf Lisas Telefon oder ihre Sitzung. Die Ursache des ausbleibenden Codes bei ihr bleibt offen.

## Einheitliche Oberfläche

AGENTS.md schreibt die iPhone-Darstellung als Referenz für künftige Änderungen fest. Die gemeinsamen Flutter-Themes verwenden die visuellen iOS-Vorgaben einschließlich des Boxing-Bereichs. Technische Betriebssystemfunktionen bleiben getrennt. Es wurden keine Systemschriftdateien von Apple für Android kopiert. Reale Geräte können Schriften, Emojis, Tastatur, Sicherheitsabstände und Berechtigungsdialoge unterschiedlich darstellen.

## Prüfungen

- 113 Tests im zusammengeführten Projekt bestanden. Die Anmeldung wurde mit kontrollierten TDLib-Antworten getestet. Der separate GitHub-Check erhielt einen temporären Anmeldetoken über echte TDLib ohne Benutzeranmeldung.
- Zusätzlicher Rendervergleich auf demselben Flutter-Testsystem bei 375 × 780 logischen Pixeln und Skalierung 1. Die Pixel der Chatübersicht stimmten bei einem Standardmotiv und 16 Full-Cover-Motiven in beiden Stilen überein. Dazu kamen die Telefonnummernansicht, Darstellungseinstellungen, Stilwahl, ein Benutzerprofil und ein privater Chat in beiden Stilen und beiden Helligkeitsmodi. Insgesamt 54 übereinstimmende Bildpaare. Nur Testdaten, keine privaten Screenshots.
- Diese Stichproben decken keine vollständige Geräteprüfung aller Untermenüs, Animationen und Betriebssystemfunktionen ab. Installation, Sitzungsübernahme, QR-Bestätigung und echte Zustellung auf Lisas Gerät stehen aus.

## Auslieferung

Flutter-Analyse ohne Beanstandungen. Quellstand 3b57053. Der Android-Job im Lauf 51042191791 und der iOS-Job im Lauf 51043323786 waren erfolgreich. Der zusätzlich wartende macOS-Job im ersten Lauf wurde abgebrochen. Beide Pakete verwenden com.mancagram.app und Buildnummer 11. Die Android-Signatur wurde gegen das bisherige Zertifikat verifiziert, die IPA ist zur lokalen Signierung ab iOS 15 vorgesehen. Jeweils sechs Originalbanner, Logo, sieben Hintergrundbilder, 45 öffentliche Dekorationsdateien und zwei Töne wurden geprüft. Beide AES-256-ZIPs wurden erneut heruntergeladen, entschlüsselt und byteweise mit den Installationsdateien verglichen.

| SHA-256 der verschlüsselten ZIP | Plattform |
| --- | --- |
| ba12bf5a383ac157d6e247f62d2d8baa9f29ab4816de3b49b7ac11091b2402ce | Android |
| 9fcb716c5c5d8f41e0ebf0c4c61a7fba46943382c322c146b9b22011301c66cd | iOS |
