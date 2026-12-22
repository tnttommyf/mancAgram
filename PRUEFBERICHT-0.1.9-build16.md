# mancAgram 0.1.9 · Build 16

In der Chatliste führt das @ neben dem Nachrichtenzähler zur ungelesenen Erwähnung im normalen Verlauf. Im Chat führt das runde @ zur nächsten ungelesenen Erwähnung. Das Ziel wird kurz hervorgehoben. Der Zähler folgt TDLib. Bei null verschwindet der Button. Das Nachladen weit zurückliegender Seiten kann etwas dauern.

Luxury 3D zeichnet die statischen Reflexe hinter den Inhalten und richtet die einzelne Metallkante an der Pixeldichte aus. Soft Glass filtert nur den Hintergrund der äußeren Glasfläche. Die Standardskalierung vermeidet eine zusätzliche Größenanpassung. Für große Avatare wird bei Bedarf die größere verfügbare Bilddatei angefordert. Die Full-Cover-Motive bleiben erhalten.

## Prüfung

- Flutter-Analyse ohne Befund. Alle 160 Tests bestanden, einschließlich der Anmeldung im Testaufbau und der Darstellungsvergleiche für helle und dunkle Oberflächen.
- Vier Navigationstests mit simulierten TDLib-Antworten, jeweils beide Stile auf iOS und Android. Sprung aus der Übersicht, zweite Erwähnung auf einer älteren Seite, Sichtbarkeitsmeldung, Zähler und Rückkehr zur Übersicht.
- 24 Paare echter Flutter-Renderings bei dreifacher Pixeldichte mit synthetischen Testdaten. Die Bildpunkte stimmen zwischen den zwei Plattformkonfigurationen überein und bleiben nach drei Sekunden im Ruhezustand unverändert. Unten steht jeweils ein Bild pro identischem Paar.
- Der Bildvergleich zeigte zunächst eine Überdeckung der letzten Nachricht. Für das @ ist jetzt unter der letzten Nachricht Platz reserviert.
- Keine physischen Geräte, keine Installation und keine Live-Synchronisation mit Telegram getestet. Die zwei separaten @-Referenzen lagen für diesen Durchlauf nicht vor. Die Ansichten belegen die Darstellung im Testaufbau, keine exakte Übereinstimmung mit allen Vorlagen.

| Ansicht | Soft Glass | Luxury 3D |
| --- | --- | --- |
| Chatübersicht | ![soft](docs/0.1.9-build16/f33-soft.png) |![luxury](docs/0.1.9-build16/f33-luxury.png) |
| Chat | ![soft](docs/0.1.9-build16/room-soft.png) |![luxury](docs/0.1.9-build16/room-luxury.png) |
| Suche | ![soft](docs/0.1.9-build16/search-soft.png) |![luxury](docs/0.1.9-build16/search-luxury.png) |
