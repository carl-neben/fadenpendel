import java.util.Arrays;
import java.util.function.Consumer;
import java.util.function.Supplier;
import java.util.function.Predicate;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.LinkedHashMap;

// Element, das in Bildschirmkoordinaten (px) gezeichnet wird, z.B. Toggles oder
// Textfelder. Beim Aufruf ist die Kameratransformation (cam.enter() / cam.leave)
// nicht aktiv.
interface ScreenSpaceElement {
    void drawToScreen(Camera camera, Rectangle bounds);
    PVector dimensions();

    // Rückgabe: `true` = verbraucht; `false` = transparent oder nicht verbraucht.
    default boolean handleMouse(PVector position, Rectangle bounds) { return false; }
    default boolean handleKey(char key, int keyCode) { return false; }
    default void onFocus() {}
    default void onBlur() {}
}

class Label implements ScreenSpaceElement {
    TeXIcon icon;
    Supplier<String> getTex = null;
    String lastTex;

    Label(String tex) { 
        this.setText(tex);
        this.lastTex = new String(tex);
    }

    Label(Supplier<String> getTex) {
        this.setText(getTex.get());
        this.lastTex = new String(getTex.get());
        this.getTex = getTex;
    }

    PVector dimensions() {
        if (getTex != null) setText(getTex.get());
        return new PVector(
            // "Unterlängen" (eng. descenders) wie z.B. in 'g', 'y', 'p', 'j', zählen nicht
            // zu den Dimensionen.
            this.icon.getIconWidth(), this.icon.getIconHeight() - icon.getIconDepth()
        );
    }

    void drawToScreen(Camera camera, Rectangle bounds) {
        if (getTex != null) setText(getTex.get());
        float baseline = bounds.position.y + bounds.size.y;
        camera.latexScreen(this.icon, bounds.position.x, baseline + this.icon.getIconDepth());
    }

    void setText(String tex) {
        if (tex.equals(lastTex)) return;
        this.icon = latexIcon(tex, THEME_LABEL_SIZE);
        this.lastTex = tex;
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

// Ein Eingabefeld, dessen Inhalt live als LaTeX gesetzt wird.
// Enter = übernehmen, Escape oder Klick daneben = verwerfen.
class TextField implements ScreenSpaceElement {
    final float MIN_WIDTH = 40;
    final float HEIGHT    = 24;
    final float PADDING   = 6;

    String text;
    String committed;        // zuletzt übernommener Text, für Escape/Blur
    TeXIcon icon;            // null = (noch) kein gültiges LaTeX
    Consumer<String> onCommit = null;

    TextField(String text) {
        this.committed = text;
        setText(text);
    }

    void setText(String text) {
        this.text = text;
        try {
            // Nicht über latexIcon(): sonst landet jeder Tastendruck im Cache.
            icon = new TeXFormula(text).createTeXIcon(TeXConstants.STYLE_DISPLAY, THEME_LABEL_SIZE);
            icon.setForeground(java.awt.Color.BLACK);
        } catch (Exception e) {
            icon = null;
        }
    }

    boolean isFocused() { return focused == this; }

    // Ob der aktuelle Text übernommen werden kann. Unterklassen schränken das ein.
    boolean isValid() { return icon != null; }

    // Wird bei Enter aufgerufen, nur wenn isValid(). Unterklassen wandeln den Text um.
    void accept(String text) {
        if (onCommit != null) onCommit.accept(text);
    }

    void commit() {
        if (!isValid()) return;           // ungültig: Fokus bleibt, Text bleibt grau
        committed = text;
        accept(text);
        focus(null);
    }

    void onBlur() {
        if (!text.equals(committed)) setText(committed);  // nicht bestätigt → verwerfen
    }

    float contentWidth() {
        if (icon != null) return icon.getIconWidth();
        textSize(THEME_LABEL_SIZE);
        return textWidth(text);
    }

    PVector dimensions() {
        return new PVector(max(MIN_WIDTH, contentWidth() + 2 * PADDING), HEIGHT);
    }

    boolean handleMouse(PVector position, Rectangle bounds) {
        focus(this);
        return true;
    }

    boolean handleKey(char key, int keyCode) {
        if (key == CODED)                     return true;  // Pfeile, Shift, ... schlucken
        if (key == ENTER || key == RETURN)    commit();
        else if (key == ESC)                  focus(null);  // onBlur verwirft
        else if (key == BACKSPACE) {
            if (text.length() > 0) setText(text.substring(0, text.length() - 1));
        }
        else if (key >= ' ')                  setText(text + key);
        return true;
    }

    void drawToScreen(Camera camera, Rectangle bounds) {
        float x = bounds.position.x, y = bounds.position.y;
        float w = bounds.size.x,     h = bounds.size.y;

        push();
        // Box: Rand wird blau, solange das Feld den Fokus hat.
        fill(THEME_PANEL);
        stroke(isFocused() ? THEME_SELECTION : THEME_PANEL_EDGE);
        strokeWeight(isFocused() ? 1 : 0.5);
        rect(x, y, w, h, THEME_PANEL_RADIUS);

        // Inhalt: vertikal zentriert, ohne Unterlängen (wie bei Label).
        float left = x + PADDING;
        if (icon != null && isValid()) {
            float above = icon.getIconHeight() - icon.getIconDepth();
            float baseline = y + (h + above) / 2;
            camera.latexScreen(icon, left, baseline + icon.getIconDepth());
        } else {
            fill(120);                         // ungültig: Quelltext grau
            textSize(THEME_LABEL_SIZE);
            textAlign(LEFT, CENTER);
            text(text, left, y + h / 2);
        }

        // Blinkender Cursor am Ende
        if (isFocused() && millis() % 1000 < 500) {
            float cx = left + contentWidth() + 1;
            stroke(0);
            strokeWeight(1);
            line(cx, y + PADDING / 2, cx, y + h - PADDING / 2);
        }
        pop();
    }
}

// Ein TextField, das nur Zahlen übernimmt. Komma und Punkt sind beide erlaubt.
class NumberField extends TextField {
    Consumer<Float> onValue = null;
    Predicate<Float> validate = null;

    NumberField(float value) {
        super(str(value));
    }

    NumberField(float value, Predicate<Float> validate) {
        super(str(value));
        this.validate = validate;
    }

    Float parse(String text) {
        try {
            return Float.parseFloat(text.trim().replace(',', '.'));
        } catch (NumberFormatException e) {
            return null;
        }
    }

    boolean isValid() { 
        Float value = parse(text);
        if (value == null) return false;
        if (!Float.isFinite(value)) return false; // NaN / Infinity
        return this.validate == null || this.validate.test(value);
    }

    void accept(String text) {
        if (onValue != null) onValue.accept(parse(text));
    }

    // Setzt den angezeigten Wert von außen, z. B. nach einem Reset.
    // Löst onValue NICHT aus, sonst würde der Wert direkt zurückgeschrieben.
    void setValue(float value) {
        committed = str(value);
        setText(committed);
    }
}

class Diagram implements ScreenSpaceElement {
    final float TEXT_SIZE     = 10;
    final float LEGEND_ROW    = 14;   // Höhe einer Legendenzeile
    final float LEGEND_GAP    = 12;   // Abstand zwischen zwei Legendeneinträgen
    final float MARGIN_BOTTOM = 14;   // Platz für die Zeitachse
    final int   TICKS         = 4;    // ungefähre Anzahl Hilfslinien
    final float SMOOTHING     = 0.1;  // wie schnell der y-Bereich nachzieht (0..1)

    PVector size;
    int length = 240;
    // LinkedHashMap: Reihenfolge der Legende = Reihenfolge des Hinzufügens.
    LinkedHashMap<String, Deque<PVector>> datas = new LinkedHashMap();
    HashMap<String, Integer> colors = new HashMap();
    HashMap<String, Float> weights = new HashMap();

    // Angezeigter y-Bereich {minY, maxY}. Wird jeden Frame nur ein Stück in Richtung
    // des Zielbereichs bewegt, damit Achse und Beschriftung nicht springen.
    float[] shown = null;

    Diagram(PVector size) {
        this.size = size;
    }

    PVector dimensions() {
        return this.size;
    }

    // Neue Linie mit fester Farbe und Strichstärke anlegen.
    void addData(String ident, int c, float weight) {
        this.datas.put(ident, new ArrayDeque());
        this.colors.put(ident, c);
        this.weights.put(ident, weight);
    }

    // Fallback für Linien, die ohne addData(...) direkt über add(...) entstehen.
    void addData(String ident) {
        addData(ident, newColor(this.datas.size()), 1.0);
    }

    // Farbton springt jeweils um den goldenen Winkel (~137.5°).
    int newColor(int index) {
        float hue = (index * 137.508) % 360.0;
        pushStyle();
        colorMode(HSB, 360, 100, 100);
        int c = color(hue, 65, 75);
        popStyle();
        return c;
    }

    void add(String ident, PVector data) {
        if (this.datas.get(ident) == null) this.addData(ident);
        Deque<PVector> deque = this.datas.get(ident);
        if (deque.size() >= this.length) deque.removeFirst();
        deque.addLast(data);
    }

    public ArrayList<PVector> getLogs(String ident) {
        return new ArrayList(this.datas.get(ident));
    }

    // Leert nur die Messwerte. Linien, Farben und Strichstärken bleiben erhalten.
    void clear() {
        for (Deque<PVector> data : this.datas.values()) data.clear();
        this.shown = null;
    }

    // Gemeinsamer Wertebereich aller Linien: {minX, maxX, minY, maxY}.
    float[] range() {
        float minX = Float.POSITIVE_INFINITY, maxX = Float.NEGATIVE_INFINITY;
        float minY = Float.POSITIVE_INFINITY, maxY = Float.NEGATIVE_INFINITY;
        for (Deque<PVector> data : this.datas.values()) {
            for (PVector entry : data) {
                minX = min(entry.x, minX);
                maxX = max(entry.x, maxX);
                minY = min(entry.y, minY);
                maxY = max(entry.y, maxY);
            }
        }

        // Mindestspanne in y, sonst wird numerisches Rauschen auf volle Höhe gestreckt.
        float minSpan = max(1.0, 0.1 * max(abs(minY), abs(maxY)));
        if (maxY - minY < minSpan) {
            float mid = 0.5 * (minY + maxY);
            minY = mid - 0.5 * minSpan;
            maxY = mid + 0.5 * minSpan;
        }
        return new float[] { minX, maxX, minY, maxY };
    }

    // "Runder" Abstand der Hilfslinien: 1, 2 oder 5 mal eine Zehnerpotenz.
    float niceStep(float span, int ticks) {
        float raw = span / ticks;
        float mag = pow(10, floor(log(raw) / log(10)));
        float n = raw / mag;
        return (n < 1.5 ? 1 : n < 3 ? 2 : n < 7 ? 5 : 10) * mag;
    }

    // Datenpunkt -> Bildschirmposition. r = {minX, maxX, minY, maxY}
    PVector toScreen(float x, float y, Rectangle plot, float[] r) {
        float dx = r[1] - r[0];
        float rx = dx > 0 ? (x - r[0]) / dx : 0.0;
        float ry = 1.0 - (y - r[2]) / (r[3] - r[2]);  // Bildschirm-y zeigt nach unten
        return plot.absolute(new PVector(rx, ry));
    }

    // Legende als Fließtext: Einträge nebeneinander, Umbruch wenn die Breite nicht reicht.
    // Gibt die benötigte Höhe zurück.
    float drawLegend(Rectangle bounds) {
        if (this.datas.isEmpty()) return 0;
        float x = 0, y = 0;
        for (String ident : this.datas.keySet()) {
            float w = 10 + textWidth(ident);
            if (x > 0 && x + w > bounds.size.x) {
                x = 0;
                y += LEGEND_ROW;
            }
            float cx = bounds.position.x + x;
            float cy = bounds.position.y + y + LEGEND_ROW / 2;

            noStroke();
            fill(this.colors.get(ident));
            circle(cx + 3, cy, 6);

            fill(0, 180);
            textAlign(LEFT, CENTER);
            text(ident, cx + 10, cy);

            x += w + LEGEND_GAP;
        }
        return y + LEGEND_ROW + 6;
    }

    // Waagerechte Hilfslinien mit Beschriftung. Gibt die Breite der Beschriftung zurück,
    // damit die Zeichenfläche rechts daneben beginnen kann.
    float labelWidth(float lo, float hi, float step, int decimals) {
        float w = 0;
        for (int k = ceil(lo / step); k * step <= hi; k++) {
            w = max(w, textWidth(nf(k * step, 0, decimals)));
        }
        return w + textWidth(" J") + 6;
    }

    void drawGrid(Rectangle plot, float[] r, float step, int decimals) {
        float left = plot.position.x;
        float right = left + plot.size.x;
        for (int k = ceil(r[2] / step); k * step <= r[3]; k++) {
            float v = k * step;
            float y = toScreen(r[0], v, plot, r).y;

            stroke(0, k == 0 ? 70 : 22);  // Nulllinie etwas kräftiger
            strokeWeight(0.5);
            line(left, y, right, y);

            noStroke();
            fill(0, 140);
            textAlign(RIGHT, CENTER);
            text(nf(v, 0, decimals) + " J", left - 6, y);
        }
    }

    // Zeitachse relativ zu jetzt: links "−4.0 s", rechts "jetzt".
    void drawTimeAxis(Rectangle plot, float[] r) {
        float left = plot.position.x;
        float right = left + plot.size.x;
        float bottom = plot.position.y + plot.size.y;

        noStroke();
        fill(0, 140);
        textAlign(LEFT, TOP);
        text("-" + nf(r[1] - r[0], 0, 1) + " s", left, bottom + 3);
        textAlign(RIGHT, TOP);
        text("jetzt", right, bottom + 3);
    }

    void drawData(Deque<PVector> data, Rectangle plot, float[] r) {
        noFill();
        beginShape();
        for (PVector entry : data) {
            PVector p = toScreen(entry.x, entry.y, plot, r);
            vertex(p.x, p.y);
        }
        endShape();
    }

    void drawToScreen(Camera camera, Rectangle bounds) {
        push();
        textSize(TEXT_SIZE);

        float legendHeight = drawLegend(bounds);

        float[] r = range();
        if (Float.isInfinite(r[0])) {  // noch keine Daten
            pop();
            return;
        }

        // Ziel-y-Bereich auf ganze Vielfache von step runden, dann weich nachziehen.
        float step = niceStep(r[3] - r[2], TICKS);
        float lo = floor(r[2] / step) * step;
        float hi = ceil(r[3] / step) * step;
        if (this.shown == null) this.shown = new float[] { lo, hi };
        this.shown[0] = lerp(this.shown[0], lo, SMOOTHING);
        this.shown[1] = lerp(this.shown[1], hi, SMOOTHING);
        float[] view = { r[0], r[1], this.shown[0], this.shown[1] };

        // Hilfslinien nach dem angezeigten Bereich, nicht nach dem Ziel (sonst entstehen
        // beim Nachziehen kurzzeitig sehr viele Linien).
        float gridStep = niceStep(view[3] - view[2], TICKS);
        int decimals = max(0, -floor(log(gridStep) / log(10)));
        float marginLeft = labelWidth(view[2], view[3], gridStep, decimals);

        Rectangle plot = new Rectangle(
            new PVector(bounds.position.x + marginLeft, bounds.position.y + legendHeight),
            new PVector(bounds.size.x - marginLeft, bounds.size.y - legendHeight - MARGIN_BOTTOM)
        );

        drawGrid(plot, view, gridStep, decimals);
        drawTimeAxis(plot, view);

        // Linien auf die Zeichenfläche begrenzen (der y-Bereich hinkt beim Nachziehen hinterher).
        clip(plot.position.x, plot.position.y - 2, plot.size.x, plot.size.y + 4);
        strokeJoin(ROUND);
        strokeCap(ROUND);
        for (String ident : this.datas.keySet()) {
            stroke(this.colors.get(ident));
            strokeWeight(this.weights.get(ident));
            drawData(this.datas.get(ident), plot, view);
        }
        noClip();

        pop();
    }
}