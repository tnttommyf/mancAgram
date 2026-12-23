# mancAgram 0.2.3 · Build 20

Basis war 0.2.2 (Build 19). Der [Quellstand für beide Builds](https://github.com/tnttommyf/mancAgram/commit/bf5b679b56232ba40dc266907f92752bfb8d8fcc) enthält die drei Reparaturen, Tests und die Versionsanpassung. Boxing, Blitz, Anmeldung und die vorhandenen Designbilder wurden nicht geändert.

## 1 · Persönliche Designs im Privatchat

In 0.2.2 konnte eine frühere private Designzuweisung weiterhin das App-Design verdrängen, nachdem „Automatisch vom Design“ den Hintergrund zurückgesetzt hatte. Zudem schrieb „Bisherige Sprechblasen beibehalten“ auch geerbte Werte als feste Chatwerte zurück. Diese beiden lokalen Fehler können einen einzelnen Chat beim Designwechsel abweichend aussehen lassen. Für eine Übertragung persönlicher Farben über Telegram-Chat-Themes gab es im untersuchten Code keinen Beleg. Die konkreten gespeicherten Werte auf den betroffenen Geräten lagen nicht vor.

Die Anwendung trennt Einstellungen nach Kontoplatz, eigener Telegram-ID und Chat-ID. Beim Laden gelten nur unterstützte Chatfelder. Unbekannte alte Werte bleiben im Speicher erhalten. Ein explizit auf automatisch gesetzter alter Hintergrund lässt den Privatchat dem App-Design folgen. Bei einem fehlenden Hintergrundfeld bleibt die private Designzuweisung wirksam. Eine neue ausdrückliche Zuweisung hat wieder Vorrang. Alte Daten lassen die zeitliche Reihenfolge beider Aktionen nicht eindeutig erkennen.

Für einen bereits betroffenen Chat können Nutzer unter **⋯ → Design** „Automatisch vom Design“ und „Sprechblasen dem Design anpassen“ wählen und speichern. Wer bisherige Sprechblasenfarben behalten möchte, wählt stattdessen „Bisherige Sprechblasen beibehalten“.

**Geprüft.** Zwei lokale Testidentitäten als Gegenstellen eines Privatchats speicherten abweichende Farben, Hintergrund, Transparenz und Umrandung. Nach erneuter Initialisierung blieben sie getrennt. Ein Zusatztest verwendete für beide Identitäten denselben Kontoplatz, den echten `Session.identify`-Code, simulierte Telegram-Antworten und einen simulierten sicheren Speicher. Die vier Identifizierungen riefen nur `getMe` auf. Es gab keinen Telegram-Schreibzugriff.

**Offen.** Kein Live-Test mit zwei angemeldeten Telegram-Konten auf physischen Geräten, kein Zugriff auf den tatsächlichen Gerätespeicher. Die konkrete Ursache des Einzelfalls ist deshalb nicht abschließend bestätigt.

## 2 · Sprechblasen

Drei farblich angepasste Auswahlkreise zeigen genau eine aktive Option. Die Vorschau arbeitet auf einer lokalen Kopie. „Individuell“ öffnet den Sprechblaseneditor. „Beibehalten“ stellt den ursprünglichen Stand einschließlich geerbter Werte wieder her. Erst „Speichern“ übernimmt den Entwurf.

**Geprüft.** Auf beiden Flutter-Plattformprofilen wurden die Optionen gewechselt, der Stil Classic gewählt, die Rückkehr zur Vorschau, die Wiederherstellung und das Speichern geprüft. Je Motiv waren die gerenderten Pixel für iOS und Android bei 375 × 812 logischen Pixeln identisch und nach drei Sekunden unverändert.

| Pampas Luxury · Luxury 3D | Dark Raven · Soft Glass Clean |
| --- | --- |
| ![Helle Sprechblasenauswahl](docs/0.2.3/pampas.png) | ![Dunkle Sprechblasenauswahl](docs/0.2.3/raven.png) |

Die Aufnahmen stammen aus Flutter-Widget-Tests mit Testdaten. Die Testschrift zeigt das Emoji in der Beispielnachricht als fehlendes Zeichen. Die vorhandene Hintergrundskalierung der kleinen Vorschau blieb unverändert.

## 3 · Artikelbilder in Football und True Crime

Der frühere Filter verlangte dieselbe Domain und ein explizites CC0-Attribut. So wurden auch die verlinkten Vorschaubilder der eigenen Bildserver der Herausgeber verworfen. Die Reparatur liest RSS-Medienfelder, Bildanhänge und eingebettete Artikelbilder. Fehlen diese oder schlägt der Download fehl, prüft sie Open-Graph- und Twitter-Bildangaben der Originalseite. Die Bildquelle muss zur zugelassenen HTTPS-Quelle passen. Der unveränderte Boxing-Downloader begrenzt Dateigröße und Formate. Weiterleitungen werden nicht verfolgt.

Aufmacher erhalten 184 logische Pixel Bildhöhe, weitere Artikel eine Vorschau von 84 × 78 Pixeln. Ein gemeinsamer Arbeitsspeicher-Cache fasst parallele Anfragen zusammen und hält bis zu 96 Einträge mit zusammen maximal 12 MB komprimierten Bilddaten. Bilder bleiben bis zu 30 Minuten, fehlende Treffer drei Minuten im Cache. Das Limit umfasst nicht Flutters separat dekodierte Bilder. Bei fehlenden oder unbrauchbaren Bildern erscheint ein neutrales Fußball- oder Fingerabdrucksymbol.

**Geprüft.** Sieben öffentliche Feeds wurden per HTTPS abgerufen und mit dem App-Parser verarbeitet. Die Zahlen sind eine Momentaufnahme vor der Zusammenführung der Quellen.

| Quelle | Akzeptierte Beiträge | Bild direkt im Feed | Dekodierte Stichprobe |
| --- | ---: | ---: | --- |
| BBC Sport | 81 | 81 | 240 × 135 |
| Sportschau | 21 | 21 | 1920 × 1080 |
| kicker | 20 | 0 | 1200 × 674 über Artikelmetadaten |
| Sky Sports | 20 | 20 | 1920 × 1080 |
| Polizeipresse | 6 | 1 | 709 × 355 |
| Serious Fraud Office | 1 | 0 | 960 × 640 über Artikelmetadaten |
| National Crime Agency | 1 | 0 | 960 × 640 über Artikelmetadaten |

Flutter dekodierte alle sieben heruntergeladenen Stichproben. Ein zusätzlicher Test spielte die echten Dateien für BBC, kicker, Polizeipresse und Serious Fraud Office über eine simulierte HTTP-Verbindung in den App-Downloader und die Artikelansicht ein. Die vier Artikel zeigten auf beiden Plattformprofilen dekodierte Bilder in den vorgesehenen Größen. Im zweiten Durchlauf waren keine weiteren Abrufe nötig. Fehlerfälle, Sperre fremder Bildhosts und neutraler Ersatz wurden gesondert geprüft.

**Grenzen.** Fünf der sechs geprüften Polizeimeldungen lieferten nur das allgemeine Standardbild der Website. Dafür wird bewusst kein falsches Fallfoto angezeigt. Ein weiterer kicker-Link antwortete mit einer Weiterleitung. Bildverfügbarkeit, Nutzungsrechte und Abrufregeln hängen vom Anbieter ab. Eine Vorschauangabe allein belegt keine freie Lizenz. Keine pauschale Rechteprüfung aller Artikel oder Veröffentlichung der heruntergeladenen Originalfotos im Repository. Kein mobiler Live-Netztest.

## Gesamtprüfung

`flutter analyze --no-pub` ohne Befund. Alle 230 lokalen Flutter-Tests bestanden, einschließlich der vorhandenen Tests zur Anmeldeoberfläche und zum plattformübergreifenden Layout. Die Zusatzprüfungen mit lokalen Feed-Dateien, simuliertem Speicher und Bildvergleichen liefen separat. Die Tests ersetzen keine Installation über eine vorhandene App auf iPhone oder Android.

## Pakete und Updatefähigkeit

Die Builds für [Android](https://github.com/tnttommyf/mancAgram/actions/runs/51378564213) und [iOS](https://github.com/tnttommyf/mancAgram/actions/runs/51378557531) waren erfolgreich. Beide Build-Systeme führten die Analyse aus. Der Android-Workflow wiederholte die Flutter-Tests, der iOS-Workflow übersprang diesen Schritt.

Beide Pakete haben die Kennung `com.mancagram.app` und Version 0.2.3 mit Buildnummer 20. Die 97 Dateien der Designmotive, 20 Chathintergründe, acht Töne und Originaldateien einschließlich des Logos sind gegenüber den Paketen von 0.2.2 bytegleich.

- **Android** · Die APK ist mit dem bisherigen Zertifikat signiert. Der SHA-256-Fingerabdruck stimmt mit 0.2.2 überein. APK-Signaturen v2 und v3 sind verifiziert.
- **iOS** · Die IPA ist ohne Apple-Signatur gebaut. Für ein Update ist die lokale Signierung mit derselben Apple-Identität, demselben Team und der bisherigen effektiven Bundle-ID erforderlich. Die bestehende App nicht deinstallieren. Wenn der Installer eine Deinstallation verlangt, den Vorgang abbrechen und die Signierung prüfen.

Beide AES-256-ZIP-Archive wurden nach der Veröffentlichung erneut heruntergeladen, byteweise verglichen und entschlüsselt. Die enthaltene jeweilige Installationsdatei stimmt mit dem geprüften Paket überein.

| Archiv | SHA-256 des verschlüsselten Downloads |
| --- | --- |
| mancAgram-0.2.3.apk.zip | `d30c451780cbb1f80eddee2677a3a45b86372589fe0738e8a5f7357bd04f7941` |
| mancAgram-0.2.3.ipa.zip | `773797b11b63bb7a6915d6271263019d9f3363daaa13c07e2cb82bf833066cf4` |
