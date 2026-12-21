# Boxing-Kollektor

Separater Prozess für freigegebene RSS- und Atom-Feeds. Der Dienst legt alle 15 Minuten eine statische JSON-Datei an und verarbeitet keine Telegram-Inhalte. Er öffnet keinen eingehenden Port. Ein separater HTTPS-Server kann ausschließlich die Datei bereitstellen. Bisher ist kein Produktionsbetrieb eingerichtet.

## Einrichtung

1. Python 3.11 oder neuer verwenden und `python3 -m pip install -r requirements.txt` in einer virtuellen Umgebung ausführen.
2. Nur nach Freigabe zur Nutzung und Weitergabe der Überschriften die Umgebungsvariable `BOXING_AUTHORIZED_FEEDS` setzen. Sie enthält ein JSON-Objekt mit exakten Herausgebernamen als Schlüsseln und zulässigen HTTPS-Feed-URLs als Werten. Domains in SOURCES sind eine technische Begrenzung und keine Bestätigung der Nutzungsrechte. Keine persönlichen Accounts, keine Tokens in Links, keine direkten Leserzugriffe auf den Konfigurationsspeicher.
3. `BOXING_OUTPUT` kann auf den Zielpfad gesetzt werden. Standard ist public/boxing.json. Mit `python3 collector.py` starten. Ohne Freigaben bleibt der Dienst ausgeschaltet.
4. Zum lokalen Prüfen `python3 -B -m unittest -q` aus diesem Ordner starten. Die Tests erzeugen keine öffentlichen Daten und benötigen kein Netz.

Nur datierte Überschriften, Originalverweise, Quellenname und Kategorie werden übernommen. Bilder und Artikeltexte werden ausgelassen. Identische URLs und normalisierte Überschriften werden zusammengeführt. Bei einem Teilausfall werden betroffene Herausgeber in staleSources markiert. Bei Totalausfall bleibt die Datei mit dem bisherigen Zeitstempel bestehen. Die Klassifikation basiert auf englischen Signalwörtern und muss fachlich geprüft werden. Keine automatische Ableitung von Kampfterminen aus dem Veröffentlichungsdatum. Übersetzung, Push-Zustellung und Terminänderungen benötigen weitere Arbeit.
