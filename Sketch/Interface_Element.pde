import java.util.Arrays;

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

class Columns implements ScreenSpaceElement {
    final float GAP = 10;
    
    ArrayList<ScreenSpaceElement> elements = new ArrayList();

    Columns(ScreenSpaceElement... elements) {
        this.elements.addAll(Arrays.asList(elements));
    }

    PVector dimensions() {
        float totalWidth = 0;
        float totalHeight = 0;

        for (ScreenSpaceElement e : this.elements) {
            PVector dimensions = e.dimensions();
            totalWidth += dimensions.x;
            totalHeight = (dimensions.y > totalHeight) ? dimensions.y : totalHeight; 
        }

        return new PVector(
            totalWidth + GAP * (this.elements.size() - 1),
            totalHeight
        );
    }

    Rectangle getElementBounds(int index, Rectangle bounds) {
        float widthBefore = 0;

        for (int j = 0; j < index; j++) {
            ScreenSpaceElement e = this.elements.get(j);
            PVector dimensions = e.dimensions();
            widthBefore += dimensions.x;
        }

        widthBefore += GAP * index;

        ScreenSpaceElement e = this.elements.get(index);

        PVector size = e.dimensions();
        PVector point = bounds.absolute(CENTRE_LEFT);
        point.x += widthBefore;
        return new Rectangle(place(point, size, CENTRE_LEFT), size);
    }

    void drawToScreen(Camera camera, Rectangle bounds) {
        for (int i = 0; i < this.elements.size(); i++) {
            ScreenSpaceElement e = this.elements.get(i);
            e.drawToScreen(camera, getElementBounds(i, bounds));
        }
    }

    boolean handleMouse(PVector position, Rectangle bounds) {
        for (int i = 0; i < this.elements.size(); i++) {
            ScreenSpaceElement e = this.elements.get(i);
            Rectangle elementBounds = getElementBounds(i, bounds);
            if (!elementBounds.contains(position)) continue;
            if (e.handleMouse(position, bounds)) return true;
        }
        return false;
    }
}

class Toggle implements ScreenSpaceElement {
    final float WIDTH   = 40;
    final float HEIGHT  = 25;
    
    boolean state;

    float animation; // Describes the progerssion of the animation, from 0.0 (left) to 1.0 (right)

    PVector dimensions() {
        return new PVector(WIDTH, HEIGHT);
    }

    void animate() {
        float target = state ? 1.0 : 0.0;
        animation += (target - animation) * 0.2;
    }

    void drawToScreen(Camera camera, Rectangle bounds) {
        animate();

        strokeWeight(THEME_TOGGLE_STROKE_WEIGHT);
        stroke(THEME_TOGGLE_STROKE);

        fill(lerpColor(THEME_TOGGLE_TRACK_OFF, THEME_TOGGLE_TRACK_ON, animation));
        rect(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y, bounds.size.y / 2);

        fill(lerpColor(THEME_TOGGLE_KNOB_OFF, THEME_TOGGLE_KNOB_ON, animation));
        float offset = 0.1;
        float radius = bounds.size.y * 0.5;
        float radiusRelative = radius / bounds.size.x;
        PVector left = new PVector(radiusRelative - offset, 0.5);
        PVector right = new PVector(1.0 - (radiusRelative - offset), 0.5);
        PVector point = PVector.lerp(left, right, animation);
        PVector centre = bounds.absolute(point);
        circle(centre.x, centre.y, 2 * radius);
    }

    boolean handleMouse(PVector position, Rectangle bounds) {
        state = !state;
        return true;
    }
}