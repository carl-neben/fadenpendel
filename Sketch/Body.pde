//Die Body Klasse dient als Vorlage für alle Bodies im Programm,
//Generell giebt es 3 Arten: Hanging, Anchor, und Fixed
//Hanging sind die "normalen" Physikalisch Beeinflussten Körper
//Anchor sind die Anker Punkte in der Simulation an denen die Pendel hängen
//Hanging sind Bodies welche statisch sind und sich nicht bewegen

abstract class Body implements Selectable, Inspectable {
  //Atribute der Bodies Definieren
  String identifier;
  float mass;
  PVector position;
  PVector velocity;
  PVector prevVelocity = new PVector (0,0);
  Float Wendepunkt1;
  float SimT;
  ArrayList<Force> forces;
  ArrayList<Force> lastForces;
  public boolean fixed;

  //Konstruktor der Bodies
  Body(String identifier, float mass, boolean fixed) {
    this.identifier = identifier;

    this.mass = mass;
    
    this.forces = new ArrayList();
    this.lastForces = new ArrayList();
    this.velocity = new PVector(0, 0);
    this.position = new PVector(0, 0);

    this.fixed = fixed;
  }
  
  abstract Body copy();
  abstract Rectangle aabb();

  void drawBounding(Camera camera, float gap) {
    Rectangle bounds = this.aabb();

    fill(color(THEME_SELECTION, 100));
    stroke(color(THEME_SELECTION));
    camera.strokeWeight(1.5);
    rect(bounds.position.x - gap, bounds.position.y - gap, bounds.size.x + 2 * gap, bounds.size.y + 2 * gap);
  }

  //Positions Update
  void setPosition(PVector updated) {
    this.position = updated;
  }

  //Geschwindigkeits Update
  void setVelocity(PVector updated) {
    this.velocity = updated;
  }
  
  //Positions Update
  void move(PVector delta) {
    this.position = this.position.add(delta);
  }
  
  //Kraft Update
  void applyForce(Force force) {
    this.forces.add(force);
  }

  //Positions Abfrage
  PVector position() {
    return position;
  }

  //Die aktuellen Kräfte in den Vergangenen speichern und dann die aktuellen Kräfte löschen für nächsten Tick
  void clearForces() {
    lastForces = new ArrayList<Force>(forces);
    forces.clear();
  }

  abstract void draw(Camera camera);

  PVector attach() {
    return this.position;
  }

  //Berechnung Kinetischer Energie
  float kineticEnergy() {
    if (this.fixed) return 0.0;
    return 0.5 * this.mass * this.velocity.mag() * this.velocity.mag();
  }

  //Berechnung Potenzielle Energie
  float potentialEnergy(float g) {
    if (this.fixed) return 0.0;
    return this.mass * g * this.position.y; // => y = 0 ist der Nullpunkt
  }

  abstract boolean contains(PVector absolute, float margin);
  boolean contains(PVector absolute) { return this.contains(absolute, 0.0); }

  //Erschaffen des Inspektors (beim klicken auf den Bodie abgerufen)
  Inspector createInspector() {
    return new BodyInspector(this);
  }

  void addInspectorRows(Rows rows) {}

  abstract Contact contact(Body other);
  abstract float dragArea();
}

//Circle Klasse für die "standart" Bodies welche ja Kreise sind
class Circle extends Body {
  //Radius als neue Variable
  float radius;

  //Kontruktor der Kreise
  Circle(String identifier, float mass, float radius, boolean fixed) {
    super(identifier, mass, fixed);
    this.radius = radius;
  }

  //Funktion zum Kopieren von Kreisen
  Circle copy() {
    Circle circle = new Circle(this.identifier, this.mass, this.radius, this.fixed);
    circle.velocity = this.velocity.copy();
    circle.position = this.position.copy();
    circle.forces = new ArrayList(this.forces);
    circle.lastForces = new ArrayList(this.lastForces);
    return circle;
  }

  //Kontakt abfrage für Bodies
  Contact contact(Body other) {
    if (other instanceof HalfPlane) {
      Contact c = ((HalfPlane) other).contact(this);
      if (c == null) return null;
      return new Contact(PVector.mult(c.normal, -1), c.depth, c.point);   // Normale zeigt von a nach b
    }
    if (!(other instanceof Circle)) return null;   // andere Formen, für evnt spätere Erweiterung
    Circle c = (Circle) other;
    PVector delta = PVector.sub(c.position, position);
    float distance = delta.mag();
    float depth = radius + c.radius - distance;
    if (depth < 0 || distance < 1e-9) return null;
    PVector normal = delta.div(distance);
    return new Contact(normal, depth, PVector.add(position, PVector.mult(normal, radius - depth / 2)));
  }

  //Dynamische Berechnung der Fläche auf die der Luftwiedertand wirkt
  float dragArea() { return 0.4 * PI * radius * radius; }   // Kreis: c_w ≈ 0.4

  //Malen eines Rechteckes
  Rectangle aabb() {
    return new Rectangle(
      new PVector(position.x - radius, position.y - radius),
      new PVector(2 * radius, 2 * radius)
    );
  }

  boolean contains(PVector absolute, float margin) {
    float dist = PVector.dist(absolute, this.position);
    return dist <= (this.radius + margin);
  }

  void draw(Camera camera) {
    if (fixed) drawFixed(camera);
    else circle(position.x, position.y, radius * 2);
  }

  void drawFixed(Camera camera) {
    float width = 2 * radius;
    float h = 0.1;                 // Höhe der Schraffur und ungefährer Abstand
    int n = max(1, round(width / h));
    float gap = (width - h) / max(1, n - 1);

    camera.strokeWeight(1.5);
    line(position.x - radius, position.y, position.x + radius, position.y);
    
    camera.strokeWeight(0.75);
    for (int i = 0; i < n; i++) {
      float x = position.x - radius + i * gap;
      line(x, position.y, x + h, position.y + h);
    }
  }

  void addInspectorRows(Rows rows) {
    rows.elements.add(row("r=", positiveField(radius, v -> { radius = v; }), "\\mathrm{m}"));
  }
}

// Unbegrenzte Halbebene (z. B. Boden/Wand). `normal` zeigt aus dem Festkörper
// in den freien Raum; `position` ist ein beliebiger Punkt auf der Randgeraden,
// damit Verschieben/Ziehen wie bei allen anderen Körpern funktioniert.
class HalfPlane extends Body {
  static final float EXTENT = 1e4;   // "unendlich" für aabb()
  PVector normal;

  HalfPlane(String identifier, PVector point, PVector normal) {
    super(identifier, 0.0, true);
    this.normal = normal.copy().normalize();
    this.position = point.copy();
  }

  HalfPlane(String identifier, float distance, PVector normal) {
    this(identifier, PVector.mult(normal.copy().normalize(), distance), normal);
  }

  HalfPlane copy() {
    HalfPlane plane = new HalfPlane(this.identifier, this.position, this.normal);
    plane.velocity = this.velocity.copy();
    plane.forces = new ArrayList(this.forces);
    plane.lastForces = new ArrayList(this.lastForces);
    return plane;
  }

  // Abstand der Randgeraden vom Ursprung (entlang der Normalen)
  float distance() {
    return PVector.dot(this.normal, this.position);
  }

  // Richtungsvektor entlang der Randgeraden
  PVector tangent() {
    return new PVector(-normal.y, normal.x);
  }

  // > 0: im freien Raum, < 0: im Festkörper
  float signedDistance(PVector point) {
    return PVector.dot(this.normal, point) - this.distance();
  }

  boolean contains(PVector absolute, float margin) {
    return this.signedDistance(absolute) <= margin;
  }

  Contact contact(Body other) {
    if (!(other instanceof Circle)) return null;   // other shape pairs: later
    Circle c = (Circle) other;
    float depth = c.radius - this.signedDistance(c.position);
    if (depth < 0) return null;
    // Kontaktpunkt: Mitte des überlappenden Bereichs
    PVector point = PVector.sub(c.position, PVector.mult(normal, c.radius - depth / 2));
    return new Contact(normal.copy(), depth, point);
  }

  float dragArea() { return 0.0; }   // immer fixiert

  Rectangle aabb() {
    return new Rectangle(
      new PVector(position.x - EXTENT, position.y - EXTENT),
      new PVector(2 * EXTENT, 2 * EXTENT)
    );
  }

  // Sichtbares Stück der Randgeraden, als Parameter entlang tangent() ab position:
  // [0] = Mitte, [1] = halbe Länge (halbe Bildschirmdiagonale)
  float[] visibleSpan(Camera camera) {
    PVector view = camera.screenToWorld(new PVector(width / 2, height / 2));
    float half = camera.screenToWorld(dist(0, 0, width, height) / 2);
    return new float[] { PVector.dot(PVector.sub(view, position), tangent()), half };
  }

  //Malen der Bodies
  void draw(Camera camera) {
    float[] span = visibleSpan(camera);
    PVector t = tangent();
    float offset = span[0], half = span[1];

    camera.strokeWeight(1.5);
    PVector a = PVector.add(position, PVector.mult(t, offset - half));
    PVector b = PVector.add(position, PVector.mult(t, offset + half));
    line(a.x, a.y, b.x, b.y);

    // Schraffur auf der Festkörperseite, an der Geraden verankert,
    // damit sie beim Verschieben der Kamera nicht "mitwandert"
    float gap = max(0.1, camera.screenToWorld(8));
    PVector hatch = PVector.mult(PVector.sub(t, normal), gap);
    camera.strokeWeight(0.75);
    int first = floor((offset - half) / gap);
    int last = ceil((offset + half) / gap);
    for (int i = first; i <= last; i++) {
      PVector q = PVector.add(position, PVector.mult(t, i * gap));
      line(q.x, q.y, q.x + hatch.x, q.y + hatch.y);
    }
  }

  // aabb() ist unbegrenzt, daher statt Rechteck die Gerade hervorheben
  void drawBounding(Camera camera, float gap) {
    float[] span = visibleSpan(camera);
    PVector t = tangent();
    PVector a = PVector.add(position, PVector.mult(t, span[0] - span[1]));
    PVector b = PVector.add(position, PVector.mult(t, span[0] + span[1]));

    stroke(color(THEME_SELECTION));
    camera.strokeWeight(4);
    line(a.x, a.y, b.x, b.y);
  }
}
