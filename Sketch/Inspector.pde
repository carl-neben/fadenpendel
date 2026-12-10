//Die Inspektor Klasse Beschreibt die Objekte die Erschaffen werden,
//wenn auf ein Body oder eine Feder geklickt wird
//Aufgeteilt wird daher auch in BodyInspector und SpringInspector

abstract class Inspector {
    ScreenSpaceElement element;
    
    abstract PVector anchor();
    void step(float t, Environment environment) {}   // wird 1x pro Simulations-Schritt aufgerufen
}

interface Inspectable {
    Inspector createInspector();
}

//Klasse des Host Inspectors, welcher für die anderen Inspector benötigt wird
class InspectorHost {
    final PVector OFFSET = new PVector(20, 0);

    ScreenSpaceOverlay overlay = new ScreenSpaceOverlay();
    Inspector current = null;
    ScreenSpaceOverlay.Entry entry = null;

    //Erschaffen eines Objektspezifischen Inspectors
    void open(Inspectable target) {
        close();
        if (target == null) return;
        current = target.createInspector();
        entry = overlay.add(current.element, TOP_LEFT, CENTRE_LEFT, new PVector(0, 0));
    }

    //Löschen des Hosts um nurnoch den Objekt Spezifischen Inspector zu haben
    void close() {
        if (current == null) return;
        overlay.remove(current.element);
        current = null;
        entry = null;
    }

    boolean isOpen() {
        return current != null;
    }

    void step(float t, Environment environment) {
        if (current == null) return;
        current.step(t, environment);
    }

    void draw(Camera camera) {
        if (current == null) return;
        entry.offset = PVector.add(camera.worldToScreen(current.anchor()), OFFSET);
        overlay.drawToScreen(camera);
    }

    boolean handleMouse(PVector screen) { 
        return overlay.handleMouse(screen);
    }
}

//Definition der Reihen im Inspector
Columns row(String symbol, ScreenSpaceElement value, String unit) {
  return new Columns(new Label(symbol), value, new Label(unit));
}

//Definition der Zahlenfelder
NumberField positiveField(float value, Consumer<Float> onValue) {
  NumberField field = new NumberField(value, v -> v > 0);
  field.onValue = onValue;
  return field;
}

//Klasse des Inspectors welcher objektspezifisch für die Bodies ist
class BodyInspector extends Inspector {
    Body body;
    Diagram energy = new Diagram(new PVector(150, 100));
    Diagram velocity = new Diagram(new PVector(150, 100));

    BodyInspector(Body body) {
        this.body = body;

        //Hinzufügen der Daten für die Diagramme
        energy.addData("kinetic", "E_\\text{kin}", color(THEME_VELOCITY, 150), 1.2);
        energy.addData("potential", "E_\\text{pot}", color(THEME_FORCE_GRAVITY, 150), 1.2);

        velocity.addData("vx", "vx", color(THEME_VELOCITY, 150), 1.2);
        velocity.addData("vy", "vy", color(THEME_FORCE_DRAG, 150), 1.2);
        velocity.addData("total", "v", color(THEME_ACCELERATION, 150), 1.2);
        
        //Hinzufügen der Reihen Masse und Periodendauer
        Rows fields = new Rows(
            row("m=", positiveField(body.mass, v -> { body.mass = v; }), "\\mathrm{kg}")
        );

        if (body.SimT != 0.0) {
            fields.elements.add(row("T=", new Label(() -> "" + round(body.SimT * 10) / 10.0), "\\mathrm{s}"));
            fields.elements.add(row("f=", new Label(() -> "" + round((1.0 / body.SimT) * 100) / 100.0), "\\mathrm{Hz}"));
        }

        body.addInspectorRows(fields);

        element = new Columns(new Panel(fields),new Rows(new Panel(energy), new Panel(velocity)));
    }

    PVector anchor() {
        return this.body.attach();
    }

    //Änderung der Werte in den Steps
    void step(float t, Environment environment) {
        energy.add("kinetic", new PVector(t, body.kineticEnergy()));
        energy.add("potential", new PVector(t, body.potentialEnergy(environment.gravity)));
        velocity.add("vx", new PVector(t, body.velocity.x));
        velocity.add("vy", new PVector(t, body.velocity.y));
        velocity.add("total", new PVector (t, body.velocity.mag()));
        
    }
}

//Klasse der Inspetoren für die Federn
class SpringInspector extends Inspector {
    Spring spring;
    Diagram energy = null;

    SpringInspector(Spring spring) {
        this.spring = spring;

        //HInzufügen des Feldes für die Federlänge
        Columns length = row("l_0=", positiveField(spring.length, v -> { spring.length = v; }), "\\mathrm{m}");
        if (spring.stiffness >= THREAD_STIFFNESS) {
            element = new Panel(new Rows(length));
            return;
        };

        //Hinzufügen des Energie Diagramms
        energy = new Diagram(new PVector(150, 100));
        energy.addData("elastic", "E_\\text{spann}", color(THEME_FORCE_SPRING, 150), 1.2);

        //Hinzufügen der Felder für die Federkonstante und die Auslenkung
        element = new Columns(new Panel(new Rows(
            row("k=", positiveField(spring.stiffness, v -> { spring.stiffness = v; }), "\\mathrm{N}/\\mathrm{m}"),
            row("\\Delta l=", new Label(() -> "" + round(spring.extension() * 10) / 10.0), "\\mathrm{m}")
        )), new Panel(energy));
    }

    PVector anchor() {
        return spring.attach();
    }

    //Aktualisierung der Daten in den Steps
    void step(float t, Environment environment) {
        if (energy == null) return;
        energy.add("elastic", new PVector(t, spring.elasticEnergy()));
    }
}