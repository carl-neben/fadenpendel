// Element, das in Weltkoordinaten (Meter) gezeichnet wird, z.B. Kräftepfeile oder
// Labels. Beim Aufruf ist die Kameratransformation (cam.enter() / cam.leave)
// bereits aktiv.
interface WorldSpaceElement {
    void draw(Camera camera);

    default boolean handleMouse(PVector worldPosition, Camera camera) { return false; }
    default void handleDrag(PVector worldPosition, MouseEvent e, Camera camera) {}
    default void onRelease() {}
}

// Ein LaTeX-Label, das an einem Punkt in Weltkoordinaten hängt.
// Die Größe bleibt beim Zoomen gleich (immer THEME_LABEL_SIZE px), und
// `pivot` wird wie bei Bildschirm-Elementen gelesen: (0, 0) = links oben,
// y zeigt nach *unten*. Die y-Spiegelung der Welt wird nur hier aufgehoben.
class WorldLabel implements WorldSpaceElement {
    String tex;
    PVector point;                         // Weltkoordinaten (m)
    PVector pivot = CENTRE_CENTRE.copy();  // relativ zum Label, Bildschirm-Logik

    WorldLabel(String tex, PVector point) {
        this.tex = tex;
        this.point = point.copy();
    }

    void draw(Camera camera) {
        TeXIcon icon = latexIcon(tex, THEME_LABEL_SIZE);
        PVector size = new PVector(icon.getIconWidth(), icon.getIconHeight());
        PVector topLeft = place(new PVector(0, 0), size, pivot);  // in px, relativ zu `point`

        pushMatrix();
        translate(point.x, point.y);
        scale(1 / camera.zoom, -1 / camera.zoom);  // ab hier: Pixel, y nach unten
        camera.latexScreen(icon, topLeft.x, topLeft.y + size.y);  // latexScreen erwartet links unten
        popMatrix();
    }
}

// Ein Pfeil von `origin` nach `origin + vector` (beides Weltkoordinaten),
// z. B. für Kräfte oder Geschwindigkeiten. Optional mit Label neben der Mitte.
class Arrow implements WorldSpaceElement {
    final float STROKE_WEIGHT = 1.5;  // px
    final float HEAD_LENGTH   = 10;   // px; bleibt beim Zoomen gleich groß
    final float HEAD_WIDTH    = 7;    // px
    final float HEAD_NOTCH    = 0.25; // Einkerbung hinten an der Spitze (TikZ "stealth"), Anteil der Länge
    final float LABEL_GAP     = 6;    // px zwischen Pfeil und Label

    final float TIP_RADIUS = 5;

    PVector origin, vector;
    int stroke;
    WorldLabel label = null;  // null = kein Label
    Consumer<PVector> onChange = null;

    Arrow(PVector origin, PVector vector, int stroke) {
        this.origin = origin.copy();
        this.vector = vector.copy();
        this.stroke = stroke;
    }

    Arrow(PVector origin, PVector vector, int stroke, String tex) {
        this(origin, vector, stroke);
        this.label = new WorldLabel(tex, origin);
    }

    void drawHandle(Camera camera, PVector position) {
        push();
        stroke(stroke);
        fill(color(255));
        circle(position.x, position.y, 2 * camera.screenToWorld(TIP_RADIUS));
        pop();
    }

    void draw(Camera camera) {
        float len = vector.mag();
        if (len < 1e-6) {
            if (onChange == null) return;
            drawHandle(camera, this.origin);
            return;
        } 

        PVector tip  = tip();
        PVector dir  = PVector.div(vector, len);
        PVector perp = new PVector(-dir.y, dir.x);  // links von der Pfeilrichtung (Welt, y oben)

        // Spitze in Pixeln bemessen, damit sie bei jedem Zoom gleich aussieht.
        // Kurze Pfeile bekommen höchstens die Hälfte ihrer Länge als Spitze.
        float head  = min(camera.screenToWorld(HEAD_LENGTH), len * 0.5);
        float half  = head * HEAD_WIDTH / HEAD_LENGTH / 2;
        PVector back  = PVector.sub(tip, PVector.mult(dir, head));                 // hintere Ecken
        PVector notch = PVector.sub(tip, PVector.mult(dir, head * (1 - HEAD_NOTCH))); // Einkerbung

        push();
        // Schaft endet in der Einkerbung, damit er nicht durch die Spitze sticht.
        stroke(stroke);
        strokeCap(ROUND);
        camera.strokeWeight(STROKE_WEIGHT);
        line(origin.x, origin.y, notch.x, notch.y);

        // Gefüllte Spitze mit Einkerbung.
        if (onChange == null) {
            noStroke();
            fill(stroke);
            beginShape();
            vertex(tip.x, tip.y);
            vertex(back.x + perp.x * half, back.y + perp.y * half);
            vertex(notch.x, notch.y);
            vertex(back.x - perp.x * half, back.y - perp.y * half);
            endShape(CLOSE);
        } else {
            drawHandle(camera, this.tip());
        }
        pop();

        if (label == null) return;
        if (len < camera.screenToWorld(20)) return; // Zeichnet Label nur, wenn der Pfeil eine gewisse Größe erreicht

        // Label neben die Mitte, auf die Seite von `perp`. Der Pivot ist die
        // gegenüberliegende Seite des Labels: zeigt `perp` nach rechts, liegt
        // der linke Rand des Labels am Pfeil. y wird für die Bildschirm-Logik gespiegelt.
        PVector mid = PVector.add(origin, PVector.mult(vector, 0.5));
        label.point = PVector.add(mid, PVector.mult(perp, camera.screenToWorld(LABEL_GAP)));
        label.pivot = new PVector((1 - perp.x) / 2, (1 + perp.y) / 2);
        label.draw(camera);
    }

    PVector tip() {
        return PVector.add(origin, vector);
    }

    boolean handleMouse(PVector worldPosition, Camera camera) { 
        PVector delta = PVector.sub(worldPosition, tip());
        if (delta.mag() <= camera.screenToWorld(TIP_RADIUS)) {
            captured = this;
            return true;
        }
        return false;
    }

    void handleDrag(PVector worldPosition, MouseEvent e, Camera camera) {
        this.onChange.accept(PVector.sub(worldPosition, this.origin));
    }
    void onRelease() {}
}
