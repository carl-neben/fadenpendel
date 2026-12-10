// Die Display-Klasse kümmert sich um alle grafischen Elemente,
// die im Szenario dargestellt werden.

final float BOUNDING_BOX_GAP = 4.0;

class Display {
    // Festlegen der Standardfarben für die Bodies und Springs.
    int strokeBody = color(0);
    int fillBody = color(0.9 * 255);
    int strokeSpring = color(0);
    int fillSpring = color(255);

    void draw(Camera cam) {
        cam.enter();    // In die Kameramatrix wechseln, damit alle folgenden Zeichenoperationen von der Kameraposition und dem Zoom abhängig sind.

        // Alle Federn und Fäden der Umgebung durchlaufen und zeichnen.
        for (Spring s : env.getSprings()) {
            s.draw(cam);    // Die jeweilige Feder zeichnen.
        }

        // Alle Elemente der Overlays löschen, damit diese bei jedem
        // Zeichenaufruf anhand der aktuellen Werte neu erstellt werden.
        forceOverlay.elements.clear();
        velocityOverlay.elements.clear();
        inspectorArrowOverlay.elements.clear();
        accelerationOverlay.elements.clear();

        // Alle Bodies (Körper) des Szenarios durchlaufen.
        for (Body b : env.getBodies()) {

            // Die zuvor festgelegten Standardfarben für die Bodies setzen.
            fill(fillBody);
            stroke(strokeBody);

            // Die Linienstärke für das Zeichnen des Körpers festlegen.
            cam.strokeWeight(1);

            b.draw(cam);    // Den jeweiligen Body zeichnen.

            // Wenn der Body fixiert ist, werden keine weiteren Berechnungen
            // für Kräfte, Geschwindigkeit und Beschleunigung durchgeführt.
            if (b.fixed) continue;

            // Die resultierende Kraft auf den Body zunächst auf null setzen.
            // In dieser Variable werden anschließend alle wirkenden Kräfte addiert.
            PVector resulting = new PVector(0, 0);

            // Alle Kräfte durchlaufen, die zuletzt auf den Body gewirkt haben.
            for (Force f : b.lastForces) {

                // Für jede wirkende Kraft einen Kraftpfeil zum Force-Overlay
                // hinzufügen. Die Länge des Pfeils wird mit FORCE_SCALE skaliert.
                // Farbe und Beschriftung werden aus dem jeweiligen Force-Objekt übernommen.
                forceOverlay.elements.add(
                    new Arrow(b.position, PVector.mult(f.vector, FORCE_SCALE), f.stroke, f.label)
                );

                // Die aktuelle Kraft zur resultierenden Gesamtkraft addieren.
                resulting.add(f.vector);
            }

            // Wenn der Body ausgewählt ist oder sich ausreichend schnell bewegt
            // und der Editor-Modus aktiviert ist, wird ein bearbeitbarer
            // Geschwindigkeitspfeil im Inspector-Overlay angezeigt.
            if ((b == selected || b.velocity.mag() >= 1e-2) && btnEditor.state) {

                // Einen Geschwindigkeitspfeil an der Position des Bodys erzeugen.
                // Die Pfeilfarbe entspricht dem festgelegten Geschwindigkeitsthema.
                Arrow arrow = new Arrow(
                    b.position,
                    b.velocity,
                    THEME_VELOCITY,
                    "\\vec v_0"
                );

                // Festlegen, was passiert, wenn der Benutzer den Pfeil verändert.
                arrow.onChange = updated -> {

                    // Prüfen, ob der Body durch die neue Geschwindigkeit
                    // in sich selbst hineingeschoben werden würde.
                    if (b.contains(PVector.add(b.position, updated))) {

                        // Falls dies der Fall ist, wird die Geschwindigkeit auf null gesetzt.
                        b.velocity = new PVector(0, 0);

                    } else {

                        // Andernfalls wird die neue Position des Pfeilendes
                        // auf den nächstgelegenen Rasterpunkt der Kamera gerundet.
                        // Aus der Differenz zwischen diesem Punkt und der
                        // aktuellen Body-Position wird die neue Geschwindigkeit berechnet.
                        b.velocity = PVector.sub(
                            cam.closestGridPoint(PVector.add(b.position, updated)),
                            b.position
                        );
                    }
                };

                // Den bearbeitbaren Geschwindigkeitspfeil zum Inspector-Overlay hinzufügen.
                inspectorArrowOverlay.elements.add(arrow);

            } else if (round(b.velocity.mag() * 10) / 10.0 != 0.0) {

                // Wenn der Editor-Modus nicht für diesen Body verwendet wird,
                // aber eine ausreichend große Geschwindigkeit vorhanden ist,
                // wird ein normaler Geschwindigkeitspfeil angezeigt.

                // Einen nicht bearbeitbaren Geschwindigkeitspfeil erzeugen.
                Arrow arrow = new Arrow(
                    b.position,
                    b.velocity,
                    THEME_VELOCITY,
                    "\\vec v"
                );

                // Den Geschwindigkeitspfeil zum Velocity-Overlay hinzufügen.
                velocityOverlay.elements.add(arrow);
            }

            // Die Beschleunigung anhand des zweiten Newtonschen Gesetzes berechnen:
            // Beschleunigung = resultierende Kraft / Masse.
            PVector acceleration = PVector.div(resulting, b.mass);

            // Prüfen, ob die Beschleunigung nach Rundung auf eine
            // Nachkommastelle ungleich null ist.
            // Nur dann wird ein Beschleunigungspfeil dargestellt.
            if (round(acceleration.mag() * 10) / 10.0 != 0.0)

                // Einen Beschleunigungspfeil erzeugen und zum entsprechenden
                // Overlay hinzufügen. Die Länge wird durch ACCELERATION_SCALE
                // angepasst, die Farbe entspricht dem Beschleunigungsthema.
                accelerationOverlay.elements.add(
                    new Arrow(
                        b.position,
                        PVector.mult(acceleration, ACCELERATION_SCALE),
                        THEME_ACCELERATION,
                        "\\vec a"
                    )
                );
        }

        // Wenn ein Body ausgewählt ist, wird dessen Begrenzungsrahmen
        // (Bounding Box) gezeichnet.
        // Der Abstand des Rahmens wird dabei von Bildschirmkoordinaten
        // in Weltkoordinaten umgerechnet, damit er unabhängig vom Zoom bleibt.
        if (selected != null)
            selected.drawBounding(cam, cam.screenToWorld(BOUNDING_BOX_GAP));

        // Die Kameramatrix verlassen.
        // Alle nachfolgenden Zeichenoperationen sind dadurch unabhängig
        // von der Kamerabewegung und dem Zoom.
        cam.leave();


        // Bedienungshinweise am unteren linken Bildschirmrand zeichnen.
        

        // Schriftfarbe auf Schwarz setzen.
        fill(0, 0, 0);

        // Schriftgröße festlegen.
        textSize(12.5);

        // Text linksbündig ausrichten und die vertikale Position
        // anhand der Grundlinie (Baseline) bestimmen.
        textAlign(LEFT, BASELINE);

        // Tastaturbefehle zur Steuerung des Simulationsablaufs anzeigen.
        text("[Space] to pause", 30, height - 30);  // Leertaste: Simulation pausieren.
        text("[Enter] to step", 30, height - 45);   // Enter: Einen Simulationsschritt ausführen.
        text("[0-9 ; A-L] scenario", 30, height - 60);    // Zahlentasten: Szenario auswählen.
    }
}