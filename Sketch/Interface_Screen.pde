//Die Interface_Screen Datei Definiert alle Elemente
//der Screen Based UI für das Gesamte Programm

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
    float maxWidth = -1.0;

    Label(String tex) { 
        this.setText(tex);
        this.lastTex = new String(tex);
    }

    Label(String tex, float maxWidth) { 
        this.maxWidth = maxWidth;
        this.setText(tex);
        this.lastTex = new String(tex);
    }

    Label(Supplier<String> getTex, float maxWidth) {
        this.maxWidth = maxWidth;
        this.setText(getTex.get());
        this.lastTex = new String(getTex.get());
        this.getTex = getTex;
    }

    Label(Supplier<String> getTex) {
        this.setText(getTex.get());
        this.lastTex = new String(getTex.get());
        this.getTex = getTex;
    }

    PVector dimensions() {
        if (getTex != null) setText(getTex.get());
        float h = (maxWidth > 0) ? icon.getIconHeight()
                         : icon.getIconHeight() - icon.getIconDepth();
        return new PVector(
            // "Unterlängen" (eng. descenders) wie z.B. in 'g', 'y', 'p', 'j', zählen nicht
            // zu den Dimensionen.
            this.icon.getIconWidth(), h
        );
    }

    void drawToScreen(Camera camera, Rectangle bounds) {
        if (getTex != null) setText(getTex.get());
        camera.latexScreen(this.icon, bounds.position.x, bounds.position.y + this.icon.getIconHeight());
    }

    void setText(String tex) {
        if (tex.equals(lastTex)) return;
        this.icon = (maxWidth <= 0.0) ? latexIcon(tex, THEME_LABEL_SIZE) : latexIcon(tex, THEME_LABEL_SIZE, maxWidth);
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

    // Bewegt `animation` jeden Frame ein Stück (25 %) zum Zielwert: weiches Ausgleiten.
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

class Button implements ScreenSpaceElement {
    final PVector PADDING = new PVector(10, 4);
    final float   MIN_WIDTH = 34;
    final float   HEIGHT    = 22;

    Label label;
    float animation = 0.0;   // 1.0 direkt nach dem Klick, klingt auf 0.0 ab
    Runnable onPress;

    Button(String tex, Runnable onPress) {
        this.label = new Label(tex);
        this.onPress = onPress;
    }

    PVector dimensions() {
        PVector text = label.dimensions();
        return new PVector(
            max(MIN_WIDTH, text.x + 2 * PADDING.x),
            max(HEIGHT,    text.y + 2 * PADDING.y)
        );
    }

    void animate() {
        animation *= 0.85;
        if (animation < 0.001) animation = 0.0;
    }

    void drawToScreen(Camera camera, Rectangle bounds) {
        animate();

        float x = bounds.position.x, y = bounds.position.y;
        float w = bounds.size.x,     h = bounds.size.y;

        push();
        stroke(THEME_TOGGLE_STROKE);
        strokeWeight(THEME_TOGGLE_STROKE_WEIGHT);
        fill(lerpColor(THEME_BUTTON_FILL, THEME_BUTTON_FILL_PRESSED, animation));
        rect(x, y, w, h, h / 2);
        pop();

        // Text mittig im Knopf
        PVector text = label.dimensions();
        label.drawToScreen(camera, new Rectangle(
            new PVector(x + (w - text.x) / 2, y + (h - text.y) / 2),
            text
        ));
    }

    boolean handleMouse(PVector position, Rectangle bounds) {
        animation = 1.0;
        if (onPress != null) onPress.run();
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
    final float LABEL_SIZE    = 13;   // Beschriftung am Linienende
    final float AXIS_SIZE     = 11;
    final java.awt.Color AXIS_COLOR = new java.awt.Color(120, 120, 120);

    final float LABEL_GAP     = 8;    // Abstand Linienende -> Beschriftung
    final float LABEL_SPACING = 3;    // Mindestabstand zweier Beschriftungen übereinander
    final float MARGIN_TOP    = 6;    // Luft über der obersten Achsenzahl
    final float MARGIN_BOTTOM = 20;   // Platz für die Zeitachse
    final float HEADROOM      = 0.08; // Anteil Luft über/unter den Linien
    final int   TICKS         = 4;    // ungefähre Anzahl Hilfslinien
    final float SMOOTHING     = 0.1;  // wie schnell der y-Bereich nachzieht (0..1)

    PVector size;
    int length = 240;
    // LinkedHashMap: Reihenfolge der Legende = Reihenfolge des Hinzufügens.
    LinkedHashMap<String, Deque<PVector>> datas = new LinkedHashMap();
    HashMap<String, String> labels = new HashMap();   // TeX-Beschriftung am Linienende
    HashMap<String, Integer> colors = new HashMap();
    HashMap<String, Float> weights = new HashMap();

    // Eigener Cache für farbige TeX-Icons (latexIcon() färbt immer schwarz).
    HashMap<String, TeXIcon> icons = new HashMap();

    // Angezeigter y-Bereich {minY, maxY}. Wird jeden Frame nur ein Stück in Richtung
    // des Zielbereichs bewegt, damit Achse und Beschriftung nicht springen.
    float[] shown = null;

    Diagram(PVector size) {
        this.size = size;
    }

    PVector dimensions() {
        return this.size;
    }

    // Neue Linie anlegen: ident für add(...), label als TeX für die Beschriftung.
    void addData(String ident, String label, int c, float weight) {
        this.datas.put(ident, new ArrayDeque());
        this.labels.put(ident, label);
        this.colors.put(ident, c);
        this.weights.put(ident, weight);
    }

    // Fallback für Linien, die ohne addData(...) direkt über add(...) entstehen.
    void addData(String ident) {
        addData(ident, "\\text{" + ident + "}", newColor(this.datas.size()), 1.0);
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

    // Fügt einen Messpunkt (x = Zeit, y = Wert) hinzu; älteste Punkte fallen heraus.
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

    // ---- Wertebereich ------------------------------------------------------------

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

    // ---- TeX -----------------------------------------------------------------------

    TeXIcon icon(String tex, float size, java.awt.Color c) {
        String key = size + "|" + c.getRGB() + "|" + tex;
        TeXIcon icon = this.icons.get(key);
        if (icon == null) {
            icon = new TeXFormula(tex).createTeXIcon(TeXConstants.STYLE_DISPLAY, size);
            icon.setForeground(c);
            this.icons.put(key, icon);
        }
        return icon;
    }

    TeXIcon axisIcon(String tex) {
        return icon(tex, AXIS_SIZE, AXIS_COLOR);
    }

    // Beschriftung einer Linie in ihrer Farbe (voll deckend, damit der Text lesbar bleibt).
    TeXIcon labelIcon(String ident) {
        java.awt.Color c = new java.awt.Color(this.colors.get(ident) & 0xFFFFFF);
        return icon(this.labels.get(ident), LABEL_SIZE, c);
    }

    // Zahl als TeX, mit deutschem Dezimalkomma ({,} verhindert den Abstand nach dem Komma).
    String texNumber(float v, int decimals) {
        return nf(v, 0, decimals).replace(".", ",").replace(",", "{,}");
    }

    // Zeichnet ein TeX-Icon. alignX: LEFT/RIGHT, die y-Koordinate ist die Mitte
    // der Zeile (Unterlängen zählen nicht mit, wie bei Label).
    void drawIcon(Camera camera, TeXIcon icon, float x, float y, int alignX) {
        float h = icon.getIconHeight() - icon.getIconDepth();
        float left = alignX == RIGHT ? x - icon.getIconWidth() : x;
        float baseline = y + h / 2;
        camera.latexScreen(icon, left, baseline + icon.getIconDepth());
    }

    float iconHeight(TeXIcon icon) {
        return icon.getIconHeight() - icon.getIconDepth();
    }

    // ---- Zeichnen ------------------------------------------------------------------

    // Breite des Platzes rechts für die Beschriftungen an den Linienenden.
    float labelsWidth() {
        float w = 0;
        for (String ident : this.datas.keySet()) {
            w = max(w, labelIcon(ident).getIconWidth());
        }
        return w + LABEL_GAP;
    }

    // Beschriftung am rechten Ende jeder Linie, auf Höhe des letzten Werts. Liegen zwei
    // Werte zu dicht beieinander, werden die Beschriftungen auseinandergeschoben.
    void drawEndLabels(Camera camera, Rectangle plot, float[] r) {
        ArrayList<String> idents = new ArrayList();
        HashMap<String, Float> ys = new HashMap();
        for (String ident : this.datas.keySet()) {
            Deque<PVector> data = this.datas.get(ident);
            if (data.isEmpty()) continue;
            PVector last = data.peekLast();
            idents.add(ident);
            ys.put(ident, toScreen(last.x, last.y, plot, r).y);
        }
        idents.sort((a, b) -> Float.compare(ys.get(a), ys.get(b)));  // von oben nach unten

        // Von oben nach unten: jede Beschriftung mindestens eine Zeile unter der vorigen.
        float[] pos = new float[idents.size()];
        for (int i = 0; i < idents.size(); i++) {
            float h = iconHeight(labelIcon(idents.get(i)));
            pos[i] = ys.get(idents.get(i));
            if (i > 0) pos[i] = max(pos[i], pos[i - 1] + h + LABEL_SPACING);
        }
        // Ragt die unterste über die Zeichenfläche hinaus, alles von unten wieder hochschieben.
        float bottom = plot.position.y + plot.size.y;
        for (int i = idents.size() - 1; i >= 0; i--) {
            float h = iconHeight(labelIcon(idents.get(i)));
            if (i == idents.size() - 1) pos[i] = min(pos[i], bottom - h / 2);
            else pos[i] = min(pos[i], pos[i + 1] - h - LABEL_SPACING);
        }

        float right = plot.position.x + plot.size.x;
        for (int i = 0; i < idents.size(); i++) {
            String ident = idents.get(i);
            // Punkt am Linienende = aktueller Wert
            noStroke();
            fill(this.colors.get(ident) | 0xFF000000);
            circle(right, ys.get(ident), 5);

            drawIcon(camera, labelIcon(ident), right + LABEL_GAP, pos[i], LEFT);
        }
    }

    // Werte der Hilfslinien im Bereich [lo, hi].
    ArrayList<Float> ticks(float lo, float hi, float step) {
        ArrayList<Float> result = new ArrayList();
        for (int k = ceil(lo / step); k * step <= hi; k++) result.add(k * step);
        return result;
    }

    // Achsenzahl; die oberste bekommt die Einheit, damit sie nicht an jeder Zeile steht.
    String tickLabel(float v, int decimals, boolean withUnit) {
        return texNumber(v, decimals) + (withUnit ? "\\,\\text{J}" : "");
    }

    void drawGrid(Camera camera, Rectangle plot, float[] r, float step, int decimals) {
        float left = plot.position.x;
        float right = left + plot.size.x;
        ArrayList<Float> values = ticks(r[2], r[3], step);
        for (int i = 0; i < values.size(); i++) {
            float v = values.get(i);
            float y = toScreen(r[0], v, plot, r).y;

            stroke(0, abs(v) < step / 2 ? 60 : 18);  // Nulllinie etwas kräftiger
            strokeWeight(0.5);
            line(left, y, right, y);

            drawIcon(camera, axisIcon(tickLabel(v, decimals, i == values.size() - 1)), left - 8, y, RIGHT);
        }
    }

    // Zeitachse relativ zu jetzt: links "−4,1 s", rechts "jetzt".
    void drawTimeAxis(Camera camera, Rectangle plot, float[] r) {
        float left = plot.position.x;
        float right = left + plot.size.x;
        float bottom = plot.position.y + plot.size.y;
        float y = bottom + MARGIN_BOTTOM / 2 + 2;

        // Dünne x-Achse als Abschluss der Zeichenfläche
        stroke(0, 45);
        strokeWeight(0.5);
        line(left, bottom, right, bottom);

        drawIcon(camera, axisIcon("-" + texNumber(r[1] - r[0], 1) + "\\,\\text{s}"), left, y, LEFT);
        drawIcon(camera, axisIcon("\\text{jetzt}"), right, y, RIGHT);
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

    // Ablauf: y-Bereich bestimmen und weich nachziehen -> Hilfslinien und Randbreiten
    // berechnen -> Zeichenfläche (plot) anlegen -> Raster, Zeitachse, Linien (geclippt),
    // Beschriftungen am Linienende.
    void drawToScreen(Camera camera, Rectangle bounds) {
        push();

        // Java2D rastet Linien standardmäßig auf ganze Pixel ein, dadurch entstehen bei
        // flachen Kurven Treppenstufen. STROKE_PURE schaltet das nur für das Diagramm ab.
        hint(ENABLE_STROKE_PURE);
        strokeJoin(ROUND);
        strokeCap(ROUND);

        float top = bounds.position.y + MARGIN_TOP;

        float[] r = range();
        if (!Float.isInfinite(r[0])) {  // sonst: noch keine Daten
            // Ziel-y-Bereich: Daten plus etwas Luft oben und unten, dann weich nachziehen.
            float pad = HEADROOM * (r[3] - r[2]);
            float lo = r[2] - pad;
            float hi = r[3] + pad;
            if (this.shown == null) this.shown = new float[] { lo, hi };
            this.shown[0] = lerp(this.shown[0], lo, SMOOTHING);
            this.shown[1] = lerp(this.shown[1], hi, SMOOTHING);
            float[] view = { r[0], r[1], this.shown[0], this.shown[1] };

            // Hilfslinien nach dem angezeigten Bereich, nicht nach dem Ziel (sonst entstehen
            // beim Nachziehen kurzzeitig sehr viele Linien).
            float step = niceStep(view[3] - view[2], TICKS);
            int decimals = max(0, -floor(log(step) / log(10)));

            // Platz links so breit wie die breiteste Zahl.
            float marginLeft = 0;
            ArrayList<Float> values = ticks(view[2], view[3], step);
            for (int i = 0; i < values.size(); i++) {
                String tex = tickLabel(values.get(i), decimals, i == values.size() - 1);
                marginLeft = max(marginLeft, axisIcon(tex).getIconWidth());
            }
            marginLeft += 8;
            float marginRight = labelsWidth();

            float bottom = bounds.position.y + bounds.size.y - MARGIN_BOTTOM;
            Rectangle plot = new Rectangle(
                new PVector(bounds.position.x + marginLeft, top),
                new PVector(bounds.size.x - marginLeft - marginRight, bottom - top)
            );

            drawGrid(camera, plot, view, step, decimals);
            drawTimeAxis(camera, plot, view);

            // Linien auf die Zeichenfläche begrenzen (der y-Bereich hinkt beim Nachziehen hinterher).
            clip(plot.position.x - 2, plot.position.y - 2, plot.size.x + 4, plot.size.y + 4);
            for (String ident : this.datas.keySet()) {
                stroke(this.colors.get(ident));
                strokeWeight(this.weights.get(ident));
                drawData(this.datas.get(ident), plot, view);
            }
            noClip();

            drawEndLabels(camera, plot, view);
        }

        hint(DISABLE_STROKE_PURE);
        pop();
    }
}

class TutorialPanel implements ScreenSpaceElement {
    Button next = new Button("\\text{Next}", () -> next());
    Button prev = new Button("\\text{Previous}", () -> prev());
    Button skip = new Button("\\text{Skip}", () -> close());   // bricht das Tutorial jederzeit ab (alternativ Esc)

    ScreenSpaceElement[] steps = new ScreenSpaceElement[] {
        // 1) Willkommen
        new Rows(
            new Label("\\underline{\\text{Welcome}}"),
            new Label("\\text{This is a sandbox for mechanical oscillations. Bodies hang on threads or springs, and the program works out the forces and moves them. You see the world from the side, and 1 grid unit is 1 m.}", 250),
            new Label("\\rightarrow\\text{Press Space to start the simulation.}")
        ),
        // 2) Start, Pause, Reset
        new Rows(
            new Label("\\underline{\\text{Start, pause, reset}}"),
            new Label("\\textbf{Space}\\text{: start / pause}"),
            new Label("\\textbf{Enter}\\text{: one tiny step while paused}"),
            new Label("\\textbf{R}\\text{: back to the starting state}"),
            new Label("\\rightarrow\\text{Pause, then press R.}")
        ),
        // 3) Kamera
        new Rows(
            new Label("\\underline{\\text{Moving around}}"),
            new Label("\\text{Drag empty space to move the view.}"),
            new Label("\\text{Use the mouse wheel to zoom.}")
        ),
        // 4) Szenarien
        new Rows(
            new Label("\\underline{\\text{Scenarios}}"),
            new Label("\\text{The number and letter keys load ready-made experiments:}", 250),
            new Columns(
                new Rows(
                    new Label("\\textbf{1}\\;\\text{Simple pendulum}"),
                    new Label("\\textbf{2}\\;\\text{Spring oscillator}"),
                    new Label("\\textbf{3}\\;\\text{Three springs}"),
                    new Label("\\textbf{4}\\;\\text{Elastic pendulum}"),
                    new Label("\\textbf{5}\\;\\text{Double pendulum}"),
                    new Label("\\textbf{6}\\;\\text{Newton's cradle}"),
                    new Label("\\textbf{7}\\;\\text{Chain}"),
                    new Label("\\textbf{8}\\;\\text{Unequal collision}"),
                    new Label("\\textbf{9}\\;\\text{Coupled pendulums}"),
                    new Label("\\textbf{0}\\;\\text{Ground}")
                ),
                new Rows(
                    new Label("\\textbf{A}\\;\\text{Triple pendulum}"),
                    new Label("\\textbf{S}\\;\\text{Pendulum wave}"),
                    new Label("\\textbf{D}\\;\\text{Pendulum chain}"),
                    new Label("\\textbf{F}\\;\\text{Spring chain}"),
                    new Label("\\textbf{G}\\;\\text{Spring network}"),
                    new Label("\\textbf{H}\\;\\text{Resonance pendulum}"),
                    new Label("\\textbf{J}\\;\\text{Graded cradle}"),
                    new Label("\\textbf{K}\\;\\text{Elastic double pendulum}"),
                    new Label("\\textbf{L}\\;\\text{Trampoline}")
                )
            )
        ),
        // 5) Körper greifen
        new Rows(
            new Label("\\underline{\\text{Grabbing a body}}"),
            new Label("\\text{While the simulation runs, you can drag a body with the mouse. A hand force }F_H\\text{ pulls it towards the mouse.}", 250),
            new Label("\\rightarrow\\text{Pull the pendulum aside and let go.}")
        ),
        // 6) Vektoren
        new Rows(
            new Label("\\underline{\\text{Showing vectors}}"),
            new Label("\\textbf{Force}\\text{: every force on its own}"),
            new Label("F_g\\text{ weight, }F_D\\text{ thread or spring, }F_L\\text{ drag, }F_H\\text{ hand}", 250),
            new Label("\\textbf{Velocity}\\text{: }\\vec v"),
            new Label("\\textbf{Acceleration}\\text{: }\\vec a"),
            new Label("\\rightarrow\\text{Turn on Force and Velocity and watch the turning points.}", 250)
        ),
        // 7) Umgebung
        new Rows(
            new Label("\\underline{\\text{Changing the environment}}"),
            new Label("\\textbf{Gravity}\\text{ turns gravity on or off. The field next to it sets }g\\text{: Enter applies, Esc cancels.}", 250),
            new Label("\\textbf{Drag}\\text{ turns on air resistance.}"),
            new Label("\\rightarrow\\text{Set }g = 1.62\\text{ (Moon) and compare.}")
        ),
        // 8) Energiediagramm
        new Rows(
            new Label("\\underline{\\text{Energy diagram}}"),
            new Label("\\text{The panel at the bottom right plots }E_\\text{kin}, E_\\text{pot}, E_\\text{spann}\\text{ and the total }E_\\text{ges}\\text{ over time.}", 250),
            new Label("\\rightarrow\\text{Watch }E_\\text{kin}\\text{ and }E_\\text{pot}\\text{ trade places while }E_\\text{ges}\\text{ stays flat. Then turn on Drag.}", 250)
        ),
        // 9) Inspektor
        new Rows(
            new Label("\\underline{\\text{Inspector}}"),
            new Label("\\text{Click a body: edit }m\\text{ and }r\\text{, read the period }T\\text{ and see energy and velocity graphs.}", 250),
            new Label("\\text{Click a spring: }k, l_0, \\Delta l, E_\\text{spann}\\text{. A thread only shows }l_0\\text{.}", 250),
            new Label("\\textbf{Esc}\\text{ closes the inspector.}"),
            new Label("\\rightarrow\\text{Change the mass. Does }T\\text{ change?}")
        ),
        // 10) Editor
        new Rows(
            new Label("\\underline{\\text{Editor}}"),
            new Label("\\textbf{Tab}\\text{ opens the editor. The simulation pauses and a grid appears.}", 250),
            new Label("\\text{Drag: move a body (snaps to the grid, Shift = free)}", 250),
            new Label("\\text{Alt + drag: move a pendulum along its circle and show }\\varphi", 250),
            new Label("\\text{Drag the tip of }\\vec v_0\\text{ to set a starting velocity.}", 250),
            new Label("\\textbf{Backspace}\\text{ deletes the selected body.}"),
            new Label("\\text{Closing the editor saves the layout for R.}", 250),
            new Label("\\rightarrow\\text{Set the pendulum to }10^\\circ\\text{ and measure }T\\text{.}")
        ),
        // 11) Ende
        new Rows(
            new Label("\\underline{\\text{All set}}"),
            new Label("\\text{Explore the other scenarios. Next closes the tutorial.}", 250)
        ),
    };

    int current = 0;
    ScreenSpaceElement panel = build(steps[current]);

    void drawToScreen(Camera camera, Rectangle bounds) {
        panel.drawToScreen(camera, bounds);
    }

    boolean handleMouse(PVector position, Rectangle bounds) {
        return panel.handleMouse(position, bounds);
    }

    PVector dimensions() {
        return panel.dimensions();
    }

    ScreenSpaceElement build(ScreenSpaceElement state) {
        return new Panel(new Rows(
            state,
            new Columns(prev, next, skip)
        ));
    }

    void next() {
        if (current + 1 >= steps.length) {   // letzter Schritt: Tutorial beenden
            close();
            return;
        }
        current += 1;
        panel = build(steps[current]);
    }

    void prev() {
        if (current - 1 < 0) return;   // erster Schritt: es gibt nichts davor
        current -= 1;
        panel = build(steps[current]);
    }

    void close() {
        tutorialOverlay.active = false;
    }
}