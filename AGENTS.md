# mancAgram – verbindliche Plattformregel

Die bestehende iPhone-Oberfläche ist die Referenz für Android. Änderungen an der Android-Darstellung dürfen funktionierende iPhone-Abläufe weder verändern noch einschränken.

- Gemeinsame Flutter-Komponenten, Layouts, Designmotive, Typografie, Symbole, Farben, Glasoberflächen und Übergänge für beide Plattformen verwenden. Keine parallelen Android-Ersatzoberflächen. Alle visuellen Themes einschließlich lokaler Unterbereiche verwenden die iPhone-Darstellung.
- Dies gilt auch für Anmeldung, Welcome-Animation, Profile und Avatare, Ordner, Chats, Kopfzeilen, Medienmenüs, Einstellungen, Dialoge und alle neuen Funktionen. Luxury 3D und Soft Glass bleiben unabhängig von Motiv und Glaskugelschalter.
- Plattformunterschiede auf technisch erforderliche Integration, Berechtigungen, Systemoberflächen, Tastaturen und verfügbare Bildschirmfläche beschränken. Für native Funktionen das echte Betriebssystem abfragen, nicht die visuelle Theme-Plattform.
- Vor Releases Flutter-Analyse und Tests einschließlich login_parity_test ausführen. Beide Plattformen bei gleicher Größe und Textskalierung mit hellen und dunklen Motiven vergleichen. Echte Gerätetests getrennt von Widget-Tests dokumentieren. Ungeprüfte Zustellung von Anmeldecodes nie als bestätigt ausgeben.
- Bestehende Konten, Sitzungen, Schlüssel, App-Identitäten und Nutzerdaten erhalten. Keine Codes, QR-Anmeldelinks, Geheimnisse oder privaten Bilder veröffentlichen.
