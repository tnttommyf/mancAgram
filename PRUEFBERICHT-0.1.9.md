# mancAgram 0.1.9 · Build 15

Dieses Update beschränkt sich auf die Darstellung. Die stabile Basis ist 0.1.8 (Build 14). Die gemeinsame Glaszeichnung verwendet eine einzelne Außenkontur, fest positionierte Reflexe und perspektivische Schattierung. Soft Glass verwendet matte Flächen und eine dünne Linie. Die inneren Symbole haben keine zweite Schaltfläche als Rahmen. Die beiden Stilvorschauen erhalten jeweils ihr eigenes Theme. Roboto ist für beide Plattformen eingebettet.

Die bewegten Lichtstreifen und rotierenden Ringe der Begrüßung entfallen. Der Übergang in die Chatübersicht bleibt erhalten. Die Bedienlogik, Gerätekennungen, Signierung, Berechtigungen und Hintergrunddateien wurden nicht geändert.

## Visueller Vergleich vor dem Build

Die blau-goldene Gegenüberstellung für die Chat-Suche lag vor. Im Vergleich wurden die Suchzeilen verdichtet, der Text im Suchfeld vertikal zentriert und die Kanten und Lichtpunkte nachjustiert. Suchfilter, Informationen und das aktive Motiv bleiben die von mancAgram. Für die übrigen vier Ansichten lagen keine separaten Vorlagen vor. Eine exakte Übereinstimmung mit diesen Bildern konnte daher nicht geprüft werden.

Die folgenden Screenshots stammen aus den implementierten Flutter-Widgets mit isolierten Testdaten. Sie enthalten keine persönlichen Chats oder privaten Fotos. Der Vergleich nutzt Deutsch, dunklen Modus und 375 × 780 logische Pixel. Jede der zwölf Ansichten wurde in beiden Stilen mit iOS- und Android-Plattformkonfiguration gerendert. Alle 24 Plattformpaare waren pixelgleich. Eine zweite Abtastung nach drei Sekunden ergab bei diesen ruhenden Ansichten jeweils identische Pixel. Eine Datei pro identischem Paar ist abgebildet.

Die Flutter-Analyse meldete keine Probleme. Alle 156 automatisierten Tests liefen erfolgreich, einschließlich der Tests zur Anmeldeoberfläche und der Darstellungsgrößen. Keine Aufnahmen von physischen Geräten. Kein Live-Login, keine Updateinstallation auf einem Telefon und keine Prüfung sämtlicher Systemdialoge. Das Update enthält keine neuen Reparaturen an Push, Ton oder Telegram.

| Ansicht | Soft Glass – Clean Style | Luxury 3D Style |
| --- | --- | --- |
| Chat durchsuchen | ![soft](docs/0.1.9/search-soft.png) |![luxury](docs/0.1.9/search-luxury.png) |
| Gruppenprofil | ![soft](docs/0.1.9/group-soft.png) |![luxury](docs/0.1.9/group-luxury.png) |
| Einladungslinks | ![soft](docs/0.1.9/invite-soft.png) |![luxury](docs/0.1.9/invite-luxury.png) |
| Fotoauswahl | ![soft](docs/0.1.9/photo-soft.png) |![luxury](docs/0.1.9/photo-luxury.png) |
| Nachrichtenmenü | ![soft](docs/0.1.9/menu-soft.png) |![luxury](docs/0.1.9/menu-luxury.png) |
| Stilauswahl | ![soft](docs/0.1.9/style-soft.png) |![luxury](docs/0.1.9/style-luxury.png) |
| Deep Rose Luxury | ![soft](docs/0.1.9/f32-soft.png) |![luxury](docs/0.1.9/f32-luxury.png) |
| Manchester Luxury | ![soft](docs/0.1.9/f33-soft.png) |![luxury](docs/0.1.9/f33-luxury.png) |
| Manchester Boxing Gym | ![soft](docs/0.1.9/f34-soft.png) |![luxury](docs/0.1.9/f34-luxury.png) |
| Chat | ![soft](docs/0.1.9/room-soft.png) |![luxury](docs/0.1.9/room-luxury.png) |
| Chatmenü | ![soft](docs/0.1.9/dropdown-soft.png) |![luxury](docs/0.1.9/dropdown-luxury.png) |
| Vollbild | ![soft](docs/0.1.9/viewer-soft.png) |![luxury](docs/0.1.9/viewer-luxury.png) |
