import java.util.Arrays;
import java.util.function.Consumer;

// Element, das in Weltkoordinaten (Meter) gezeichnet wird, z.B. Kräftepfeile oder
// Labels. Beim Aufruf ist die Kameratransformation (cam.enter() / cam.leave)
// bereits aktiv.
interface WorldSpaceElement {
    void draw(Camera camera);
}

// Element, das in Bildschirmkoordinaten (px) gezeichnet wird, z.B. Toggles oder
// Textfelder. Beim Aufruf ist die Kameratransformation (cam.enter() / cam.leave)
// nicht aktiv.
interface ScreenSpaceElement {
    void drawToScreen(Camera camera, Rectangle bounds);
    PVector dimensions();

    // Rückgabe: `true` = verbraucht; `false` = transparent oder nicht verbraucht.
    default boolean handleMouse(PVector position, Rectangle bounds) { return false; }
}

class Label implements ScreenSpaceElement {
    TeXIcon icon;

    Label(String tex) { 
        this.icon = latexIcon(tex, THEME_LABEL_SIZE); 
    }

    PVector dimensions() {
        return new PVector(
            // "Unterlängen" (eng. descenders) wie z.B. in 'g', 'y', 'p', 'j', zählen nicht
            // zu den Dimensionen.
            this.icon.getIconWidth(), this.icon.getIconHeight() - icon.getIconDepth()
        );
    }

    void drawToScreen(Camera camera, Rectangle bounds) {
        float baseline = bounds.position.y + bounds.size.y;
        camera.latexScreen(this.icon, bounds.position.x, baseline + this.icon.getIconDepth());
    }
}

abstract class Container implements ScreenSpaceElement {
    ArrayList<ScreenSpaceElement> elements = new ArrayList();

    Container(ScreenSpaceElement... elements) {
        this.elements.addAll(Arrays.asList(elements));
    }

    // Gibt die `bounds` aller unter-Elemente zurück.
    abstract ArrayList<Rectangle> childBounds(Rectangle bounds);

    void drawToScreen(Camera camera, Rectangle bounds) {
        ArrayList<Rectangle> children = childBounds(bounds);
        for (int i = 0; i < elements.size(); i++) {
            elements.get(i).drawToScreen(camera, children.get(i));
        }
    }

    boolean handleMouse(PVector position, Rectangle bounds) {
        ArrayList<Rectangle> children = childBounds(bounds);
        for (int i = elements.size() - 1; i >= 0; i--) {      // oberstes zuerst
            Rectangle b = children.get(i);
            if (b.contains(position) && elements.get(i).handleMouse(position, b)) return true;
        }
        return false;
    }
}

class Columns extends Container {
    final float GAP = 10;
    
    PVector align = CENTRE_LEFT;
    
    Columns(ScreenSpaceElement... elements) {
        this.elements.addAll(Arrays.asList(elements));
    }

    PVector dimensions() {
        float w = 0, h = 0;

        for (ScreenSpaceElement e : this.elements) {
            PVector dimensions = e.dimensions();
            w += dimensions.x;
            h = max(h, dimensions.y); 
        }

        return new PVector(w + GAP * max(0, (this.elements.size() - 1)), h);
    }

    ArrayList<Rectangle> childBounds(Rectangle bounds) {
        ArrayList<Rectangle> result = new ArrayList();
        float x = bounds.position.x;
        for (ScreenSpaceElement e : this.elements) {
            PVector size  = e.dimensions();
            PVector point = new PVector(x, bounds.absolute(align).y);
            result.add(new Rectangle(place(point, size, new PVector(0, align.y)), size));
            x += size.x + GAP;
        }
        return result;
    }
}

class Rows extends Container {
    final float GAP = 10;
    
    PVector align = CENTRE_LEFT;
    
    Rows(ScreenSpaceElement... elements) {
        this.elements.addAll(Arrays.asList(elements));
    }

    PVector dimensions() {
        float w = 0, h = 0;

        for (ScreenSpaceElement e : this.elements) {
            PVector dimensions = e.dimensions();
            w = max(w, dimensions.x); 
            h += dimensions.y;
        }

        return new PVector(w, h + GAP * max(0, (this.elements.size() - 1)));
    }

    ArrayList<Rectangle> childBounds(Rectangle bounds) {
        ArrayList<Rectangle> result = new ArrayList();
        float y = bounds.position.y;
        for (ScreenSpaceElement e : this.elements) {
            PVector size  = e.dimensions();
            PVector point = new PVector(bounds.absolute(align).x, y);
            result.add(new Rectangle(place(point, size, new PVector(align.x, 0)), size));
            y += size.y + GAP;
        }
        return result;
    }
}

class Panel extends Container {
    final PVector PADDING = new PVector(10, 10);

    Panel(ScreenSpaceElement child) { super(child); }

    PVector dimensions() {
        return PVector.add(elements.get(0).dimensions(), PVector.mult(PADDING, 2));
    }

    ArrayList<Rectangle> childBounds(Rectangle bounds) {
        ArrayList<Rectangle> result = new ArrayList();
        result.add(new Rectangle(
            PVector.add(bounds.position, PADDING),
            elements.get(0).dimensions()
        ));
        return result;
    }

    void drawToScreen(Camera camera, Rectangle bounds) {
        push();
        fill(THEME_PANEL);
        stroke(THEME_PANEL_EDGE);
        strokeWeight(0.5);
        rect(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y, THEME_PANEL_RADIUS);
        pop();

        // Zeichnet die Kinder
        super.drawToScreen(camera, bounds);
    }
}

class Toggle implements ScreenSpaceElement {
    final float WIDTH      = 34;
    final float HEIGHT     = 18;
    final float KNOB_INSET = 3;    // Abstand zwischen Knopf und Rand der Spur

    boolean state;
    float animation; // Fortschritt der Animation, von 0.0 (aus, links) bis 1.0 (an, rechts)
    Consumer<Boolean> onChange = null;

    Toggle() { this(false); }

    Toggle(boolean state) {
        this.state = state;
        this.animation = state ? 1.0 : 0.0;  // startet ohne Animation im richtigen Zustand
    }

    void set(boolean state) {
        if (this.state == state) return;
        this.state = state;
        if (onChange != null) onChange.accept(state);
    }

    PVector dimensions() {
        return new PVector(WIDTH, HEIGHT);
    }

    void animate() {
        float target = state ? 1.0 : 0.0;
        animation += (target - animation) * 0.25;
        if (abs(target - animation) < 0.001) animation = target;
    }

    void drawToScreen(Camera camera, Rectangle bounds) {
        animate();

        float x = bounds.position.x, y = bounds.position.y;
        float w = bounds.size.x,     h = bounds.size.y;

        push();
        stroke(THEME_TOGGLE_STROKE);
        strokeWeight(THEME_TOGGLE_STROKE_WEIGHT);

        // Spur
        fill(lerpColor(THEME_TOGGLE_TRACK_OFF, THEME_TOGGLE_TRACK_ON, animation));
        rect(x, y, w, h, h / 2);

        // Knopf
        float diameter = h - 2 * KNOB_INSET;
        float cx = lerp(x + h / 2, x + w - h / 2, animation);
        noStroke();
        fill(lerpColor(THEME_TOGGLE_KNOB_OFF, THEME_TOGGLE_KNOB_ON, animation));
        circle(cx, y + h / 2, diameter);
        
        pop();
    }

    boolean handleMouse(PVector position, Rectangle bounds) {
        set(!state);
        return true;
    }
}