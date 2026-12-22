# mancAgram 0.1.3 · Geräteprüfung

Build 4 basiert auf dem [Quellstand 2a4102a](https://github.com/tnttommyf/mancAgram/tree/2a4102a). Chat-Reparatur und Designs sind ein gemeinsames Update. Der [Prüfbericht zu 0.1.2](PRUEFBERICHT-0.1.2.md) beschreibt die bisherigen Funktionen und offenen Punkte.

## Chatansicht

Zwei Laufzeitfehler aus 0.1.2 ließen sich gezielt reproduzieren.

* Bei angehefteten Fotos führte der dynamische Zugriff auf die Dart-Erweiterung `firstOrNull` zu einem `NoSuchMethodError`. Das betraf die gesamte Kopfzeile einschließlich der Zurück-Schaltfläche. Die Liste der Bildgrößen wird jetzt typgeprüft. Gleiche Fehlerstellen in Antwortvorschauen, Gruppen- und Profilansichten wurden mitkorrigiert.
* Ein absichtlich ungültiger gespeicherter Hintergrundwert führte in `_Room.build` zu einem `TypeError`, bevor die Ansicht entstehen konnte. Ungültige Bildpfade und Farbwerte werden beim Lesen ignoriert. Für ungültige Blasenparameter werden sichere Anzeigewerte verwendet. Es gibt keine pauschale Rücksetzung der gespeicherten Werte.

Der genaue Auslöser auf dem gemeldeten iPhone bleibt ohne Gerätelauf und Fehlerprotokoll offen. Ein einfacher Textchat war bereits vor der Korrektur im Test unauffällig.

Die Zurück-Schaltfläche liegt jetzt außerhalb der Nachrichtenansicht. Sie ist unabhängig von Fotos, Metadaten, Nachrichtenverlauf und Eingabe. Das Mikrofon wird erst bei Aufnahme initialisiert. Die Nachrichtenliste arbeitet beim Zeichnen mit einer stabilen Kopie der Zuordnung. Laufende Änderungen können dadurch keine gerade verwendeten Listeneinträge entfernen. Öffnen und Verlaufsabruf haben jeweils 15 Sekunden Zeit. Bei Fehlern gibt es einen neuen Versuch. Fehlschläge beim Fotodownload lassen sich separat wiederholen.

## Designs

Unter **Einstellungen → Darstellung → Designs** befinden sich die zehn Standard Designs, die Special Designs und Meine Designs. Royal Glass ist die Vorgabe. Alle 50 Werte der Standardpaletten wurden mit der gelieferten JSON-Datei abgeglichen. Die hellen Varianten werden aus den dunklen Vorlagen abgeleitet. Kontrastkorrekturen, eigene Farben und die automatische Bannerfarbe können sichtbare Akzente verändern.

Neun öffentliche Vorlagen wurden in 18 dekorative Ausschnitte zerlegt. Der obere Bereich enthält das Motiv ohne die Bedienelemente der Vorlage. Beim Boxing wurde die Krone ausgeschlossen. Das untere Motiv liegt hinter der Liste, sodass auch lange Listen den Platz nutzen können. Viele Chats können das untere Motiv teilweise verdecken. Die Glaselemente verwenden Transparenz und Verläufe. Die scrollenden Chatzeilen verzichten für die Leistung auf einzelne Unschärfefilter. Der Boxhandschuh verwendet das System-Emoji.

**Lisa bleibt lokal.** Die private Bilddatei wurde nicht ins Projekt entpackt. Auf dem eigenen Gerät die Original-ZIP in der Dateien-App entpacken. In den Special Designs auf Lisa tippen und aus dem privaten Unterordner die Datei `05_Lisa.jpg` wählen. Obere und untere Ausschnitte so begrenzen, dass keine Beispielchats oder Bedienelemente enthalten sind. Nur die beiden Ausschnitte werden als neue lokale Bilddateien gespeichert. Unter Meine Designs kann man sie entfernen. Das bleibt unabhängig von der Original-ZIP und eventuell bereits im eigenen Cloud-Speicher gespeicherten Quelldateien. Android-App-Backup ist deaktiviert. iOS markiert neue App-Bilddateien beim Anlegen für den Ausschluss vom Backup. Dies wurde nicht durch eine echte iCloud-Wiederherstellung geprüft.

Unter Meine Designs lassen sich benannte Kombinationen aus Oberfläche, Hintergrund, Banner, Farben und Modus speichern. Zum Ändern eine Kombination laden, in Darstellung anpassen und über den Stift erneut speichern. Der Sprechblasenstil und die Profilpalette bleiben unabhängig. Beim Löschen eines Presets werden gemeinsam verwendete Bilddateien nicht automatisch entfernt.

## Durchgeführte Tests

- Flutter-Analyse ohne Beanstandungen. 67 automatisierte Tests bestanden. Darunter sind native TDLib-Starttests, sechs unabhängige Clients bis zur Parametereinrichtung sowie Tests bestehender Profil-, Ordner- und Sperrfunktionen.
- Widget-Tests mit simulierten Telegram-Antworten öffnen private Chats, Gruppen, Bots, Kanäle und gespeicherte Nachrichten aus der Liste. Geprüft wurden Textanzeige, Leseanforderung, Versandanforderung in beschreibbaren Chats, Rückkehr zur Liste und Freigabe über closeChat. Zwei weitere Fälle prüfen Zeitüberschreitung mit Wiederholung und Verlassen bei noch ausstehender Antwort.
- Im Gruppentest wurden leere Fotogrößen, fehlgeschlagene Foto- und Videoabrufe und eine Telegram-Systemnachricht berücksichtigt. Echte Videowiedergabe, Codecs und erfolgreiche Mediendownloads aus einem Konto sind offen.
- 19 öffentliche Oberflächen in beiden Helligkeitsmodi bei 320 × 670 logischen Pixeln. Weitere Tests für lokales Zuschneiden mit synthetischen Bilddaten, Importzugang, Farbauswahl, gespeicherte Kombinationen und unveränderte Ordner, Pins und Sprechblasen. Visuelle Stichproben mit Flutter bei 390 × 844 für Royal Glass, TNT Fury, Gothic Romance und eine geöffnete Unterhaltung. Hierfür wurden nur Testdaten verwendet.
- Ein früher Versuch, die native TDLib-Engine innerhalb eines Flutter-Widget-Tests zu betreiben, hing und wurde beendet. Die nativen Tests und die Widget-Tests wurden getrennt ausgeführt. Die Testdaten sind nicht Bestandteil der App.

## Geräteabnahme

Kein Zugriff auf private Telegram-Konten, physische Geräte oder AltLoad. Offen bleiben die Installation über 0.1.2, Übernahme der bestehenden Sitzungen, reale Nachrichtenzustellung und Lesebestätigung, Medienwiedergabe, private Bildauswahl und Verhalten nach einem echten Neustart. Die API-Registrierung, Anmeldemaske, Datenbankpfade und Schlüssel für Konten wurden beibehalten. Die bisherige Installation nicht löschen. Bei iOS mit derselben Apple-Identität, Team-ID, Bundle-ID und kompatiblen Schlüsselbundrechten signieren.

## Installationspakete

Beide Builds haben die Registrierung bei Telegram über ein kurzlebiges Anmeldetoken und die kompilierte API-Konfiguration geprüft. Die iOS-IPA ist für die eigene Signierung ab iOS 15 vorgesehen. Die Android-APK ist mit dem bisherigen Zertifikat signiert. Beide Pakete verwenden com.mancagram.app. Die nativen Bibliotheken, das bisherige Logo, die sechs ursprünglichen Banner und die 18 öffentlichen Dekorationen wurden in beiden Paketen verifiziert. Die private Vorlage und die Vorlagen-ZIP wurden ausgeschlossen.

| Plattform | Build | SHA-256 der verschlüsselten ZIP |
|---|---|---|
| [iOS](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-ios/mancAgram-0.1.3.ipa.zip) | [GitHub Actions](https://github.com/tnttommyf/mancAgram/actions/runs/50932239442) | `fdbaf2dbf3fe596c5cd19fcc5833d67fe4fa2722f5ed417a5ee051e9e725717b` |
| [Android](https://raw.githubusercontent.com/tnttommyf/mancAgram/downloads-android/mancAgram-0.1.3.apk.zip) | [GitHub Actions](https://github.com/tnttommyf/mancAgram/actions/runs/50932250232) | `2c6bac07c4fdac810ad54f3fe5b640c9b671962e24f37aa2ae6f376851fd04d3` |

Beide Downloads wurden ohne Anmeldung abgerufen und mit den lokalen AES-256-Archiven verglichen. Jede ZIP wurde entschlüsselt und enthielt genau eine bytegleiche Installationsdatei. Passwörter und entpackte Pakete privat halten.
