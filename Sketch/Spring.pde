//Klasse für die Federn

final float THREAD_STIFFNESS = 1e5;

class Spring implements Selectable, Inspectable {
    //Anzahl der Zacken pro Länge definieren
    public static final int PEAKS_PER_DISTANCE = 2;

    float stiffness;
    float length;
    float damping;

    Body a, b;

    //Konstruktor der Federn
    Spring(float stiffness, Body a, Body b) {
        this.a = a;
        this.b = b;

        this.setStiffness(stiffness);
        this.length = length();
    }

    //Festlegen der Federkonstante
    public void setStiffness(float k) {
        this.stiffness = k;

        float zeta;
        if (stiffness >= THREAD_STIFFNESS) zeta = 1.0;
        else zeta = 0.0;

        float mu;
        if (a.fixed) mu = b.mass;
        else if (b.fixed) mu = a.mass;
        else mu = (a.mass * b.mass) / (a.mass + b.mass);

        float damping = 2 * zeta * sqrt(stiffness * mu);
        
        this.damping = damping;
    }
    
    //Berechnung der Spannenergie
    float elasticEnergy() {
        if (this.stiffness >= THREAD_STIFFNESS) return 0;
        return 0.5 * this.stiffness * sq(this.extension());
    }

    // Kopie, die zwischen den Körpern `a` und `b` (aus dem kopierten
    // Environment) hängt. Steifigkeit, Dämpfung und Ruhelänge werden
    // übernommen statt neu berechnet, weil der Konstruktor die Ruhelänge
    // aus den *aktuellen* Positionen bestimmt.
    Spring copy(Body a, Body b) {
        Spring copy = new Spring(stiffness, a, b);
        copy.damping = damping;
        copy.length = length;
        return copy;
    }

    //Kräfte Berechnung
    Force[] forces(String label) {
        PVector a = this.a.position();
        PVector b = this.b.position();

        float distance = PVector.dist(a, b);
        float error = distance - length;

        PVector normal = PVector.sub(b, a);
        normal.normalize();

        PVector vRel = PVector.sub(this.b.velocity, this.a.velocity);
        float vAlong = vRel.dot(normal);

        float f = error * -(stiffness) - damping * vAlong;

        PVector force = PVector.mult(normal, f);

        // [1]: Kraft auf b, [2]: Kraft auf a;
        return new Force[] {
            new Force(b, force, label, THEME_FORCE_SPRING),
            new Force(a, PVector.mult(force, -1), label, THEME_FORCE_SPRING)
        };
    }

    //Entscheidung ob die Feder als Linie oder als Feder gemahlt werden soll
    public void draw(Camera cam) {
        stroke(0);
        if (this.stiffness >= THREAD_STIFFNESS) {
            draw_as_line(cam);
            return;
        }
        draw_as_spring(cam);
    }

    final float SPRING_AMPLITUDE = 0.2;

    //Malen der Feder wenn diese eine Feder ist
    private void draw_as_spring(Camera cam) {
        cam.strokeWeight(1);

        int steps = int(5 * length);
        float amplitude = SPRING_AMPLITUDE;

        PVector delta = PVector.sub(b.position, a.position);
        float len = PVector.dist(b.position, a.position);

        float nx = -delta.y / len;
        float ny = delta.x / len;

        fill(255);
        beginShape();
        vertex(a.position.x, a.position.y);

        for (int i = 0; i < steps; i++) {
            float t = i / float(steps);
            float bx = lerp(a.position.x, b.position.x, t);
            float by = lerp(a.position.y, b.position.y, t);

            float side = (i % 2 == 1) ? 1 : -1;
            float vx, vy;

            if (i < 2 || i >= (steps - 2)) {
                vx = bx;
                vy = by;
            } else {
                vx = bx + nx * amplitude * side;
                vy = by + ny * amplitude * side;
            }

            vertex(vx, vy);
        }

        vertex(b.position.x, b.position.y);
        endShape();
    }

    //Malen der Feder wenn diese als Faden gilt
    private void draw_as_line(Camera cam) {
        cam.strokeWeight(1);
        line(a.position.x, a.position.y, b.position.x, b.position.y);
    }
    
    //Lengenberechnung der Feder
    float length(){
        float s1 = b.position.x - a.position.x;
        float s2 = b.position.y - a.position.y;

        float length = sqrt(s1*s1+s2*s2);

        return length;
    }

    //Lokalisierung des Mittelpunktes der Feder
    PVector midpoint() {
        return PVector.lerp(this.a.position, this.b.position, 0.5);
    }


    //Malen einer Begrenzung der Feder
    void drawBounding(Camera camera, float gap) {
        float rad = PVector.sub(b.position, a.position).heading();
        float width =  (this.stiffness >= THREAD_STIFFNESS) ? 0.5 : (2 * SPRING_AMPLITUDE);
        PVector midpoint = PVector.lerp(a.position, b.position, 0.5);
        pushMatrix();
        translate(midpoint.x, midpoint.y);
        rotate(rad);
        fill(color(THEME_SELECTION, 100));
        stroke(color(THEME_SELECTION));
        rectMode(CENTER);
        rect(0, 0, length(), width + 2 * gap);
        rectMode(CORNER);
        popMatrix();
    }

    PVector attach() {
        return this.midpoint();
    }

    //Auslenkung der Feder bestimmen
    float extension() {
        return length() - length;
    }

    //Erschaffen des Inspektors für die Feder
    Inspector createInspector() {
        return new SpringInspector(this);
    }
}