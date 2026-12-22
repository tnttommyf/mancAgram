# mancAgram 0.1.8 · Build 14

## Änderungen und Grenzen

* Der Stift rechts im Kopfbereich ruft dieselbe vollständige Designseite auf wie die Einstellungen. Die Chatübersicht bleibt im Navigationsstapel erhalten.

* Der gemeinsame Bildbetrachter füllt den verfügbaren Bereich unabhängig von der Höhe der Bedienleiste. Die größte von Telegram angebotene Fotovariante wird zentriert und proportional dargestellt. Profilbilder, Chatfotos und antippbare Vorschauen in Suche, Gruppenmedien und angehefteten Nachrichten nutzen diesen Viewer. Wischen nach unten schließt ihn in der Ausgangsgröße. Bei Vergrößerung dient die Bewegung zum Verschieben. Seitlich sind die geladenen Bilder erreichbar. Geschützte Fotos bleiben getrennt. Absenderzugriff nur auf noch verfügbare Bilder ohne Auslösen der Empfängeransicht.
* Neue gemeinsame Glaszeichnung und matte Variante, separate Glaskugeln, kompakte Chat-Kopfzeile mit Profilbereich und schwebendem Menü für Suche und chatbezogene Übersetzung. Vollständige Gruppenbeschreibung. Drei neue Motive aus den Originalen. Manchester Luxury ersetzt das entfernte Crystal Glass als Standard. Alte ungültige Zuordnungen fallen auf verfügbare Motive zurück. Die privaten Familienbilder sind nicht enthalten.
* Eigene Fotoauswahl mit Systemberechtigung, Qualitätswahl, Spoiler und Telegram-Timern. Fotos werden zur Metadatenentfernung neu kodiert. Originalqualität bezeichnet die volle Auflösung, keine bytegleiche Datei.
* Rahmenlose GIFs, separate Suche über den Telegram-Inlinebot mit Folgeseiten, Versand und Schließen nach Annahme durch TDLib. Getrennte Stickerbereiche mit nachladbaren Paketen. Die Grenze von 30 betrifft das Hinzufügen von Stickerfavoriten. Gruppen-Stories sind vorbereitet, die Veröffentlichung bleibt ohne Backend deaktiviert.
* Acht kurze App-Töne zusätzlich zum Systemton. Vorschau ohne Schleife mit Stopp beim Wechsel und Verlassen. Der kurze iOS-Systemton selbst lässt sich nach dem Start nicht abbrechen. Die bisherige APK enthielt die Töne nur in den Flutter-Assets. Android erhält native Tonressourcen und kanalbezogene Einstellungen.
* TDLib-Benachrichtigungsereignisse, Duplikatprüfung, Erwähnungen, Antworten und Startverarbeitung angepasst. Android nutzt bei erteilter Berechtigung standardmäßig einen sichtbaren, abschaltbaren Hintergrunddienst, sofern nicht bereits deaktiviert. Er kann den Akku stärker belasten. Es gibt keine nachgewiesene FCM-Zustellung bei beendetem Prozess. Für iOS sind eine passende APNs-Signatur, Registrierung und ein funktionierender Serverversand erforderlich. Eine lokale Neusignierung garantiert diese Voraussetzungen nicht. Sofortige Zustellung im Hintergrund ist auf beiden Systemen offen.

## Prüfung

Flutter-Analyse ohne Beanstandungen und 156 bestandene automatisierte Tests einschließlich Anmeldeoberfläche und Plattformvergleich. Der Bildtest prüft die Fläche des Bildwidgets selbst bei 375 × 812, Mittelpunkt, proportionale Einpassung, Seitenwechsel und Schließen. Die GIF-Suche mit „Notiert“ und die Tonsteuerung wurden mit Testantworten geprüft.

Die ergänzenden Tests dekodieren ein quadratisches Bild, ein breites PNG und ein Hochformatfoto. Bei 375 logischen Pixeln Breite ergaben sich mit proportionaler Einpassung Höhen von 375, 125 und 666,3 Pixeln. Simulierte Zwei-Finger-Gesten vergrößerten die Bilder. Nach dem Zurücksetzen des Zooms und Wischen nach unten lag der Listenausschnitt wieder exakt bei der Startposition von 620 Pixeln. Zusätzlich konnte in beiden Plattformkonfigurationen bei 30 Testfavoriten der 65. Sticker eines Pakets an die simulierte Telegram-Schnittstelle übergeben werden. Der Stift öffnete in beiden Stilen den vollständigen Designbereich und der Rückweg behielt dieselbe Übersichtsinstanz.

Keine physischen Geräte, keine Live-Anmeldung, keine reale Telegram-Zustellung, kein Gespräch zwischen Konten. Ungeprüft bleiben insbesondere das Update auf bestehenden Geräten, Medienzugriff unter echten Berechtigungen, Mehrfingergesten auf Hardware, Selbstzerstörung beim Empfänger, reale Stickerbibliotheken mit 30 Favoriten, hörbare Töne, Vibration sowie Push im Vordergrund, bei App-Wechsel, auf dem Sperrbildschirm und nach längerer Inaktivität. Nur die direkte Stilvergleichsvorlage lag zum Abgleich vor. Eine exakte Übereinstimmung aller Untermenüs mit allen fünf Vorlagen ist offen.

## Flutter-Aufnahmen vor dem Build

Echte Widget-Renderings mit Testdaten bei 375 × 780. Keine Geräteaufnahmen. Die Testschrift zeigt einzelne Texte und Emojis als Blöcke. Beide Plattformkonfigurationen liefern je Ansicht identische PNGs. Pro Paar ist eine Datei abgebildet.

| Bereich | Luxury 3D | Soft Glass |
| --- | --- | --- |
| Deep Rose Luxury | ![luxury](docs/0.1.8/f32-luxury.png) | ![soft](docs/0.1.8/f32-soft.png) |
| Manchester Luxury | ![luxury](docs/0.1.8/f33-luxury.png) | ![soft](docs/0.1.8/f33-soft.png) |
| Manchester Boxing Gym | ![luxury](docs/0.1.8/f34-luxury.png) | ![soft](docs/0.1.8/f34-soft.png) |
| Stile | ![luxury](docs/0.1.8/style-luxury.png) | ![soft](docs/0.1.8/style-soft.png) |
| Chat | ![luxury](docs/0.1.8/room-luxury.png) | ![soft](docs/0.1.8/room-soft.png) |
| Menü | ![luxury](docs/0.1.8/dropdown-luxury.png) | ![soft](docs/0.1.8/dropdown-soft.png) |
| Gruppe | ![luxury](docs/0.1.8/group-luxury.png) | ![soft](docs/0.1.8/group-soft.png) |
| Einladungen | ![luxury](docs/0.1.8/invite-luxury.png) | ![soft](docs/0.1.8/invite-soft.png) |
| Nachricht | ![luxury](docs/0.1.8/menu-luxury.png) | ![soft](docs/0.1.8/menu-soft.png) |
| Fotoauswahl | ![luxury](docs/0.1.8/photo-luxury.png) | ![soft](docs/0.1.8/photo-soft.png) |
| Vollbild | ![luxury](docs/0.1.8/viewer-luxury.png) | ![soft](docs/0.1.8/viewer-soft.png) |
