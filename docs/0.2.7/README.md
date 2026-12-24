# mancAgram 0.2.7 · Prüfbericht zur Blitz-Anbindung

Der Quellstand basiert auf 0.2.6. Das Ziel für Connect ist konfiguriert. Der Live-Dienst bestätigte die öffentliche Bot-ID über /healthz und verweigerte den Dashboard-Zugriff ohne Sitzung mit HTTP 401.

Flutter-Analyse ohne Befund. Vor der Freischaltung bestanden alle 282 Tests im vollständigen Flutter-Testlauf, einschließlich der Tests zur Übereinstimmung der Anmeldeoberflächen. Ein echter Anmeldecode wurde dabei nicht angefordert.

## App

| Bereich | Umsetzung und lokale Prüfung | Noch am Gerät zu prüfen |
|---|---|---|
| Banner und Designs | Alte Bannerwahl aus dem Menü entfernt. Acht direkte Kategorien, vier Einträge unter App-Designs. Farben & Effekte bündelt die Darstellungsoptionen. Menütests mit Flutter. | Upgrade mit vorhandenen persönlichen Einstellungen, Zuordnungen und Motiven |
| Große Hochformatbilder | Anzeige um rund ein Fünftel verkleinert. Seitenverhältnis bleibt erhalten. Größenberechnung getestet. | Verschiedene Originaldateien und Wechsel zum Vollbild |
| Bildbeschreibungen | Zusammenhängende Nachricht mit ungerahmtem Bild und kontrastreicher Fläche für formatierten Text und Zeit. Widget-Tests mit Telegram-Textformatierung. | Lange echte Bot-Karten auf wechselnden Hintergründen |
| Slash-Befehle | Vorschläge aus privaten Bot- und Gruppeninformationen der TDLib, Zuordnung über Botnamen, Filter und Übernahme ohne Versand. Simulierte Antworten geprüft. | BotFather, Gruppen mit mehreren Bots und Rollenwechsel auf Telegram |
| Beitrittsanfragen | Feste Leistenhöhe bei 1, 2, 40, 50 und 55 Anfragen. Ausblenden, Nachladen, Profilzugriff über Bild, Name und Benutzername, Rückkehr zur Scrollposition, Entscheidungen, Zähler und Rechte mit Testdaten geprüft. | Gleichzeitige Bearbeitung durch mehrere echte Administratoren und Synchronisierung mit Telegram |
| Profile | Gemeinsame Gestaltung für eigene, fremde und Owner-Profile. Vollständige Bio, kontextabhängige Funktionen, fünf Medienkategorien für fremde Profile. Blockieren, Abbrechen, Entsperren, Telegram-Meldeoptionen und Nachrichtenauswahl mit simulierter TDLib geprüft. | Reale Sichtbarkeiten, Medien, Emoji-Status, Meldemöglichkeiten und Owner-Zugriff mit echten Konten |

## Visuelle Kontrolle

Die Bilder stammen aus gerenderten Flutter-Widgets mit synthetischen Konten, Initialen und Testinhalten. Sie zeigen keine echten Telegram-Nutzer. Die privaten Referenzbilder sind hier nicht enthalten.

| Eigenes Profil | Fremdes Profil | Beitrittsanfragen |
|---|---|---|
| ![Pastel Ink](eigenes-profil.png) | ![Black Pink Butterfly](profil.png) | ![Anfragen](anfragen.png) |

Zehn paarweise Bildvergleiche bei 375 × 780 logischen Pixeln mit iOS und Android als Flutter-Zielplattform waren pixelgleich. Verglichen wurden eigenes und fremdes Profil, Anfragenliste sowie Hinweisleisten mit einer und mit mehreren Anfragen für zwei Motive. Damit sind weder die Darstellung auf realen Geräten noch die Übereinstimmung mit jeder Einzelheit der Vorlagen nachgewiesen.

## Connect

Die App bleibt ohne konfigurierte Dienstadresse lokal nutzbar. Die Verbindung ist freiwillig. Der separate Dienst prüft signierte Telegram-Nachweise und Gruppenrechte. Profilfarben und Banner bleiben auf die Profilansicht beschränkt. Gruppenprofile und auf 24 Stunden begrenzte Gruppen-Stories sind von persönlichen Chateinstellungen und regulären Telegram-Stories getrennt. Das Dashboard zeigt nur verfügbare Werte. Downloadzahlen benötigen eine separate, belegbare Datenquelle.

Sieben Backend-Tests mit simulierten Telegram-Antworten liefen erfolgreich. Ein lokaler HTTPS-Test zwischen Flutter und dem Dienst prüfte zwei simulierte Identitäten, Profilfarben, Banner, Aktualisierung und Löschung, Inhaberzugriff, Gruppendesign und den Ablauf mit einer Foto-Story einschließlich Reaktion und Löschung. Der lokale Docker-Bautest verwendete vorab heruntergeladene Abhängigkeiten. Der bereitgestellte Dienst antwortet über HTTPS. Speicher und Backups auf dem Server wurden nicht unabhängig geprüft.

## Freigabe

Im Profil „Profilgestaltung verbinden“ wählen und zustimmen. Bereits lokale Bilder und Farben werden nicht automatisch veröffentlicht. Die gewünschte Gestaltung nach dem Verbinden erneut speichern und den Freigabeschalter unter Profilbanner prüfen. Reguläre Telegram-Stories verwenden direkt TDLib und benötigen kein Connect-Konto. Noch offen bleiben Zwei-Konten-Tests mit echten Gruppenrollen, Synchronisierung und Widerruf von Profilfreigaben, Fotos und Videos, Ablauf nach 24 Stunden sowie Tests auf iPhone und Android einschließlich Update über die vorhandene Installation. Es wurde kein Blitz-Dienst geändert. Apple Push gehört zu einem separaten Arbeitsschritt.
