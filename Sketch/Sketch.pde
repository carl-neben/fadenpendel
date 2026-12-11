//Sketch File des Projektes und damit der Initiator
//Hier wird alles Initialisiert

//Festlegen der Statischen Variablen die sich im Programm nicht mehr verändern
final float STEP = 1.0 / (1000.0);
final float FORCE_SCALE = 0.075;
final float ACCELERATION_SCALE = 0.1;
float accumulator = 0.0;
float speed = 1.0;

final float HAND_FREQUENCY        = 4;    // Hz – wie schnell der Körper der Maus folgt
final float HAND_DAMPING          = 0.8;  // ζ – < 1 leicht federnd, 1 = kein Überschwingen
final float HAND_MAX_ACCELERATION = 50;   // m/s² – Obergrenze, ca. 5 g

//Initialisierung der Umgebungs Objekte
Environment initial = new Environment();
Environment env = new SimplePendulum();
Camera cam = new Camera();
Display display = new Display();

//Initialisierung der UI
ScreenSpaceOverlay overlay = new ScreenSpaceOverlay();
WorldSpaceOverlay inspectorArrowOverlay = new WorldSpaceOverlay();

InspectorHost inspectors = new InspectorHost();

Toggle btnForce = new Toggle();
Toggle btnVelocity = new Toggle();
Toggle btnAcceleration = new Toggle();
Toggle btnEnergy = new Toggle(true);

Toggle btnEditor = new Toggle();

Toggle btnDrag = new Toggle(true);
Toggle btnGravity = new Toggle(true);
NumberField inpGravity = new NumberField(9.81);

ScreenSpaceElement controls = new Panel(new Rows(
  new Columns(btnForce, new Label("\\text{Force}")),
  new Columns(btnVelocity, new Label("\\text{Velocity}")),
  new Columns(btnAcceleration, new Label("\\text{Acceleration}")),
  new Columns(btnEnergy, new Label("\\text{Energy}"))
));

ScreenSpaceElement constants = new Panel(new Rows(
  new Columns(btnDrag, new Label("\\text{Drag}")),
  new Columns(btnGravity, new Label("\\text{Gravity}"), inpGravity)
));

ScreenSpaceElement editor = new Panel(new Rows(
  new Columns(btnEditor, new Label("\\text{Editor}"))
));

Diagram energy = new Diagram(new PVector(300, 150));
ScreenSpaceElement energyPanel = new Panel(energy);

ScreenSpaceElement menu = new Rows(controls, constants);

WorldSpaceOverlay forceOverlay = new WorldSpaceOverlay();
WorldSpaceOverlay velocityOverlay = new WorldSpaceOverlay();
WorldSpaceOverlay accelerationOverlay = new WorldSpaceOverlay();

//Initialisierung weiterer Variablen
Selectable selected = null;
Selectable pselected = null;

Spring guideHolder = null;
Body guideBody = null;

Body grabbed = null;

PVector mouseWorld = new PVector();   // Mausposition in Weltkoordinaten (m)
PVector mouseVelocity = new PVector(); // Mausgeschwindigkeit in Weltkoordinaten (m/s)

//Variablen für die Zeitkontrolle und nachvollziehbarkeit
float simTime = 0.0;                  // vergangene Simulationszeit (s)
final float CONTACT_LIFETIME = 0.3;   // Sichtbarkeit eines Kontakts nach der letzten Berührung (s)

float last;

boolean running = false;
boolean doStep = false;
boolean didStep = false;

ScreenSpaceElement focused = null;
WorldSpaceElement captured = null;

ScreenSpaceOverlay tutorialOverlay = new ScreenSpaceOverlay();
TutorialPanel tutorialPanel = new TutorialPanel();

boolean tutorial = true;    // Startet standardmäßig das Tutorial bei jedem Programmstart

void setup() {
  //Festlegen der Gravitation die im Environment gegeben ist
  inpGravity.onValue = value -> {
    env.gravity = value;
  };

  //Initialisierung des Fensters
  size(1280, 800);
  pixelDensity(2);
  
  initial = env.copy();

  // Initialisiert die UI

  btnEditor.onChange = status -> {
    if (status) {
      running = false;
      return;
    }
    initial = env.copy();
  };

  overlay.add(menu, TOP_LEFT, new PVector(50, 50));
  overlay.add(editor, TOP_RIGHT, new PVector(-50, 50));
  tutorialOverlay.add(tutorialPanel, TOP_CENTRE, new PVector(0, 50));   // oben mittig, damit es das Menü links nicht verdeckt
  ScreenSpaceOverlay.Entry  energyEntry = overlay.add(energyPanel, BOTTOM_RIGHT, new PVector(-50, -50));

  btnEnergy.onChange = on -> {
    if (on) overlay.entries.add(energyEntry);
    else overlay.remove(energyPanel);
  };

  // Linien des Energiediagramms: Farben wie die zugehörigen Pfeile,
  // Gesamtenergie dunkel und dicker (die eigentliche Aussage), zuletzt = obenauf.
  energy.addData("kinetic",   "E_\\text{kin}",   color(THEME_VELOCITY, 150),      1.2);
  energy.addData("potential", "E_\\text{pot}",   color(THEME_FORCE_GRAVITY, 150), 1.2);
  energy.addData("elastic",   "E_\\text{spann}", color(THEME_FORCE_SPRING, 150),  1.2);
  energy.addData("total",     "E_\\text{ges}",   color(30),                       2.2);

  // Um dt (Δd; delta time), also die Zeitdifferenz der letzten Frames
  // zu berrechnen (wodurch die Simulation konstant und unabhängig von 
  // der Bildrate/FPS sein kann), muss der Zeitpunkt des letzten Frames 
  // gespeichert werden. `setup()` wird als "erster Frame" gewertet, damit
  // `last` nicht 0 ist, also `dt` nicht unrealistisch groß.
  last = millis();
}

//Draw Funktion des Programmes
void draw() {
  //Zeitbestimmung
  float now = millis();
  float dt = (now - last) / 1000.0;  // Δd/Zeitdifferenz der letzten Frames
  last = now;

  // Δd wird auf maximal 100 ms beschränkt, damit sehr großes "Stottern" der Bildrate
  // oder eine extrem niedrige Bildrate nicht zu einem unaufholbaren Vorsprung kommt.
  dt = min(dt, 0.1); 
  
  PVector mouseNow = cam.screenToWorld(new PVector(mouseX, mouseY));
  mouseVelocity = PVector.sub(mouseNow, mouseWorld).div(max(dt, 1e-3));
  mouseWorld = mouseNow;

  if (running || doStep || simTime == 0.0) didStep = true;

  // 240 Steps pro Sekunde. Pro Frame werden alle Steps "aufgeholt", die während Δd hätten
  // passieren müssen.
  accumulator += speed * dt;
  while (accumulator >= STEP) {
    tick(STEP); // (siehe Sketch/Simulation.pde)
    accumulator -= STEP;
  }

  //Aktualisieren der Daten
  if (didStep) energy.add("total", new PVector(simTime, env.totalEnergy()));
  if (didStep) energy.add("kinetic", new PVector(simTime, env.kineticEnergy()));
  if (didStep) energy.add("potential", new PVector(simTime, env.potentialEnergy()));
  if (didStep) energy.add("elastic", new PVector(simTime, env.elasticEnergy()));
  if (didStep) inspectors.step(simTime, env);

  //Hintergrundfarbe
  background(THEME_BACKGROUND);

  if (btnEditor.state) cam.drawGrid();
  if (btnEditor.state && guideHolder != null) if (guideHolder != null) drawThreadGuide(cam, guideHolder, guideBody);
  display.draw(cam); // Welt ganz unten...
  
  if (btnForce.state) forceOverlay.draw(cam); // ...dann Welt-Overlays...
  if (btnVelocity.state) velocityOverlay.draw(cam);
  if (btnAcceleration.state) accelerationOverlay.draw(cam);

  overlay.drawToScreen(cam); // ...dann UI
  tutorialOverlay.drawToScreen(cam);
  inspectors.draw(cam);
  inspectorArrowOverlay.draw(cam);

  pselected = selected;
  didStep = false;
}

//Finden der Bodies
Body getBodyAt(PVector world) {
  for (Body b : env.bodies) {
    if (b.contains(world)) {
      return b;
    }
  }
  return null;
}

//Finden der Federn
Spring getSpringAt(PVector world) {
  for (Spring s : env.springs) {
    PVector a = s.a.position;
    PVector b = s.b.position;

    PVector directionSpring = PVector.sub(b, a);
    directionSpring.normalize();

    PVector directionMouse = PVector.sub(world, a);
    float t = PVector.dot(directionSpring, directionMouse);
    
    PVector point = PVector.add(a, PVector.mult(directionSpring, t));
    float dist = PVector.dist(point, world);

    float gap = 0.4;
    if (dist < gap && t > -gap && t < s.length() + gap) {
      return s;
    }
  }
  return null;
}

//Auf Mausklicks reagieren je nach position der Maus
void mousePressed() {
  focus(null);
  PVector mouseScreen = new PVector(mouseX, mouseY);
  PVector mouseWorld = cam.screenToWorld(mouseScreen);
  if (inspectors.handleMouse(mouseScreen)) return;
  if (tutorialOverlay.handleMouse(mouseScreen)) return;
  if (overlay.handleMouse(mouseScreen)) return;
  if (inspectorArrowOverlay.handleMouse(mouseWorld, cam)) return;

  selected = getBodyAt(mouseWorld);                    // Körper vor Federn
  if (selected == null) selected = getSpringAt(mouseWorld);

  if (selected instanceof Inspectable) inspectors.open((Inspectable) selected);
  else inspectors.close();
}

//Malen der Verbidungen
void drawThreadGuide(Camera cam, Spring holder, Body body) {
  PVector centre = holder.a.position;
  float r = holder.length;
  float angle = atan2(body.position.y - centre.y, body.position.x - centre.x);
  float span = radians(40);                       // ±40° um die aktuelle Lage

  cam.enter();
  push();
  noFill();
  stroke(THEME_SELECTION, 120);
  cam.strokeWeight(1);
  arc(centre.x, centre.y, 2 * r, 2 * r, angle - span, angle + span);
  

  float phi = phi(centre, body.position);
  float down = -HALF_PI;                             // Richtung "nach unten" in Welt-Winkeln
  float toBody = down + radians(phi);
  float rArc = min(r * 0.3, cam.screenToWorld(40)); // kleiner Winkelbogen, höchstens 40 px

  // Senkrechte als Bezug
  stroke(THEME_SELECTION, 80);
  line(centre.x, centre.y, centre.x, centre.y - r);

  // Winkelbogen zwischen Senkrechter und Faden (arc braucht start < stop)
  arc(centre.x, centre.y, 2 * rArc, 2 * rArc, min(down, toBody), max(down, toBody));

  // Beschriftung auf der Winkelhalbierenden, etwas außerhalb des Bogens
  float mid = (down + toBody) / 2;
  PVector at = new PVector(centre.x + cos(mid) * rArc * 1.6, centre.y + sin(mid) * rArc * 1.6);
  WorldLabel label = new WorldLabel("\\varphi = " + round(abs(phi)) + "^\\circ", at);
  label.draw(cam);
  pop();

  cam.leave();
}

//Reaktion aufs Loslassen der Maus
void mouseReleased() {
  if (captured != null) {
    captured.onRelease();
    captured = null;
  }
  guideBody = null;
  guideHolder = null;
  grabbed = null;
}

//Reaktion auf bewegung der Maus
void mouseDragged(MouseEvent e) {
  PVector mouseScreen = new PVector(mouseX, mouseY);
  PVector mouseWorld = cam.screenToWorld(mouseScreen);
  if (captured != null) {
    captured.handleDrag(mouseWorld, e, cam);
    return;
  }

  guideBody = null;
  guideHolder = null;

  if (!btnEditor.state && selected != null && selected instanceof Body) {
    Body body = (Body) selected;
    grabbed = body;

    return;
  }

  if (btnEditor.state && selected != null && selected instanceof Body) {
    Body body = (Body) selected;
    PVector mouse = cam.screenToWorld(new PVector(mouseX, mouseY));
    PVector updated = e.isShiftDown() ? mouse : cam.closestGridPoint(mouse);

    Spring defining = null;
    ArrayList<Spring> adapting = new ArrayList();
    for (Spring s : env.springs) {
      if (s.b == body && s.stiffness >= THREAD_STIFFNESS && e.isAltDown()) defining = s;
      else if (s.a == body || s.b == body) adapting.add(s);
    }

    if (defining != null) {
      guideBody = body;
      guideHolder = defining;
      PVector centre = defining.a.position;
      PVector dir = PVector.sub(mouse, centre);
      if (dir.mag() > 1e-6) {
        updated = PVector.add(centre, dir.setMag(defining.length));
      }
    }

    for (Spring s : adapting) {
      s.length = s.length();
    }

    body.setPosition(updated);

    return;
  }
  cam.handleDrag();
}

// Lädt ein Environment und gleicht die UI daran an.
void loadEnvironment(Environment environment) {
  focus(null);                         // halb getippte Eingaben verwerfen
  captured = null;
  env = environment;
  running = false;
  selected = null;
  inspectors.close();
  energy.clear();
  simTime = 0;
  inpGravity.setValue(env.gravity);    // Feld zeigt, was wirklich gilt
}

//Zoom mit dem Mausrad beeinflussen
void mouseWheel(MouseEvent e) {
  float c = e.getCount();
  cam.zoom *= pow(1.05, -c);
}


void focus(ScreenSpaceElement element) {
  if (focused == element) return;
  if (focused != null) focused.onBlur();
  focused = element;
}

//Abfrage von Tastendruck
void keyPressed() {
  //Löschen von Objekten
  if (selected != null && btnEditor.state && keyCode == BACKSPACE && focused == null) {
    env.bodies.remove(selected);
    env.springs.removeIf(s -> s.a == selected || s.b == selected);
    inspectors.close();
    selected = null;
  }

  if (focused != null) {
    focused.handleKey(key, keyCode);
    key = 0;
    return;
  }

  if (keyCode == ESC && inspectors.isOpen()) {
    inspectors.close();
    selected = null;
    key = 0;
  }

  // Esc bricht das Tutorial ab (key = 0, sonst beendet Processing den Sketch)
  if (keyCode == ESC && tutorialOverlay.active) {
    tutorialPanel.close();
    key = 0;
  }
 
  //Pausieren des Programmes
  if (key == ' ' && !btnEditor.state) {
    running = !running;
  }

  //Zurücksetzen des Programmes
  if (key == 'r') loadEnvironment(initial.copy());

  //Szenario wechseln (siehe Sketch/Scenarios.pde)
  Environment scenario = createScenario(key);
  if (scenario != null) {
    loadEnvironment(scenario);
    initial = env.copy();
  }

  //Einzelne Zeitschritte machen
  if (!running && keyCode == ENTER) {
    doStep = true;
  }

  //in den Editor modus gehen
  if (keyCode == TAB) {
    btnEditor.set(!btnEditor.state);
  }
}

//Phi als Auslenkungswinkel
static float phi(PVector centre, PVector body) {
  float dx = body.x - centre.x;
  float dy = body.y - centre.y;      // Welt: y zeigt nach oben, beim Hängen also negativ
  return degrees(atan2(dx, -dy));
}