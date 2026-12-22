# mancAgram 0.1.7 · Build 13

Testversion für iOS und Android auf Basis von 0.1.6. Auf dem Gerät als Update installieren. Bei iOS dieselbe bisherige Signieridentität und Bundle-ID verwenden. Eine Neuinstallation kann lokale Daten verlieren.

## Sperren und Anmeldung

Die lokale PIN- und Biometriesperre samt automatischer Sperre und Einstellungen wurde entfernt. Der Start löscht gezielt den alten Schlüssel `app-lock` ohne PIN. Ist der sichere Speicher nicht erreichbar, wird das Löschen beim nächsten Start wiederholt. Die App wertet den alten Zustand nicht mehr aus. Im Ausgangscode gab es keinen weiteren eigenständigen Sperrspeicher für einzelne Chats. Damit hat jede Person mit Zugriff auf das entsperrte Gerät Zugriff auf die angemeldeten Konten. Gerätesperre verwenden. Telegram-Anmeldung und Zwei-Faktor-Prüfung bleiben bestehen.

## Gruppen

- Die Administratorenansicht lädt über getChatAdministrators die von Telegram gelieferte Liste samt Eigentümer und Titeln. Suche, Profil, Mitgliederauswahl und Rechteeditor sind direkt erreichbar. Vor dem Speichern werden die Rechte des handelnden Kontos und der Zielperson erneut gelesen. Entlassen setzt nach Bestätigung den Mitgliedsstatus auf normales Mitglied.
- Titel werden separat mit setChatMemberTag gespeichert, soweit Telegram das für Gruppen und die aktuellen Rechte erlaubt. Eine teilweise erfolgreiche Änderung wird gemeldet. In Basisgruppen vergibt Telegram die Rechte gemeinsam. Das Recht zum Einladen umfasst Beitrittsanfragen. Themenrechte gelten in Foren.
- Beitrittsanfragen nutzen updateChatPendingJoinRequests, getChatJoinRequests und processChatJoinRequest. Die Liste bietet Profilzugriff, Zeit, Einzelauswahl und Mehrfachaktionen. Die Gesamtzahl wird neu abgefragt. TDLib nennt im Update bis zu drei aktuelle Nutzer. Der verwendete Link ist in der allgemeinen Liste nicht zuverlässig enthalten. Die Ansicht über einen konkreten Einladungslink filtert nach diesem Link.
- Einladungslinks mit Laufzeit, Limit oder Genehmigung, QR-Code und Widerruf. Beim Löschen fremder Nachrichten sind zusätzliche Moderationsaktionen freiwillig und zunächst ausgeschaltet.

## Weitere Änderungen

- Gemeinsames Flutter-Design für beide Plattformen, überarbeitete Glasflächen, Konturen und Avatarreflexe. 15 neue Vollbildmotive und korrigiertes Wolfsmotiv ersetzen die zuletzt hinzugefügte Kollektion. Persönliche Bilder werden nicht mitgeliefert.
- Darstellungsgröße in 5-Prozent-Schritten. Bei sehr schmalen Bildschirmen wird die geometrische Vergrößerung zugunsten einer logischen Mindestbreite von 320 begrenzt. Der restliche Faktor vergrößert die Schrift.
- Lokale Chatoptionen, Chatliste mit Pin neben dem Zähler, Blockierstatus, Bearbeitung eigener Texte, Mitgliedervorschläge und interne Profilverlinkungen. Suchansicht mit Filtern, Story-Reaktionen, Medienviewer, Mehrfachauswahl und lokale zusätzliche Medienfavoriten.
- Einstellungen für Töne, Vibration und Erwähnungen. Benachrichtigungen für Anfragen prüfen die Einladungsrechte und berücksichtigen ausgeblendete Namen.

## Prüfgrenzen

Flutter-Tests verwenden Testdaten und nachgebildete Telegram-Antworten. Die Plattformsimulation ersetzt keine Installation auf echten Geräten. Es fand kein Zugriff auf persönliche Konten statt.

Keine bestätigten Gerätetests für Update und Sitzungserhalt, Codezustellung, Lesebestätigung zwischen Clients, Gruppenoperationen, Story-Reaktionen, Medienwiedergabe und Export, Metadatenentfernung aller Formate, Benachrichtigungstöne, Vibration oder Zustellung bei gesperrtem Bildschirm.

Echte Hintergrundzustellung bleibt offen. iOS setzt eine gültige APNs-Berechtigung, passende Signierung und eine funktionierende Zustellung durch Telegram voraus. Android nutzt den vorhandenen optionalen Vordergrunddienst. Keine neue FCM-Infrastruktur. Lokale Hinweise können erst erscheinen, wenn TDLib das Ereignis empfängt. Energiesparen, Fokus, stumme Kanäle und entzogene Rechte können die Zustellung verhindern.

Noch nicht vollständig umgesetzt oder abgenommen sind ein eigener Medienbrowser statt Systemauswahl, die Empfängeransicht für Einmalbilder und Timer mit Countdown, der Import eigener Töne, sämtliche Detailwünsche am Sticker- und Kontextmenü, eine pixelgenaue Prüfung aller Unteransichten und die Darstellung auf allen Geräteformaten. Der Viewer schließt geheime Medien vom normalen Export aus. Die Option zum Versand mit Timer verwendet Telegram. Bei Fremdblockierungen gibt es keine Spekulation.

## Lokales Ergebnis vor dem Build

Flutter-Analyse ohne Befund. Alle 137 automatisierten Tests bestanden. Darunter sind Sperrmigration, Loginabläufe, Adminliste und Entlassung ohne Ausschluss, Rechteänderungen und Entzug, Beitrittsanfragen mit Mehrfachauswahl, Löschung ohne Zusatzaktionen, Chatzuordnungen, Erwähnungen, Gesten, Designkatalog, simulierte Plattformvergleiche und Größenregler bei 80, 100 und 150 Prozent auf zwei Testflächen.
