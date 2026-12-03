final float STEP = 1.0 / (1000.0);
final float FORCE_SCALE = 0.075;
final float ACCELERATION_SCALE = 0.1;
float accumulator = 0.0;
float speed = 1.0;

final float HAND_FREQUENCY        = 4;    // Hz – wie schnell der Körper der Maus folgt
final float HAND_DAMPING          = 0.8;  // ζ – < 1 leicht federnd, 1 = kein Überschwingen
final float HAND_MAX_ACCELERATION = 50;   // m/s² – Obergrenze, ca. 5 g

Environment initial = new Environment();
Environment env = new NewtonPendulum();
Camera cam = new Camera();
Display display = new Display();

ScreenSpaceOverlay overlay = new ScreenSpaceOverlay();
ScreenSpaceOverlay inspectorOverlay = new ScreenSpaceOverlay();
WorldSpaceOverlay inspectorArrowOverlay = new WorldSpaceOverlay();

ScreenSpaceElement inspector = null;
ScreenSpaceOverlay.Entry inspectorEntry = null;
Diagram inspectorEnergy = new Diagram(new PVector(150, 100));
ScreenSpaceElement inspectorEnergyPanel = new Panel(inspectorEnergy);

Toggle btnForce = new Toggle();
Toggle btnVelocity = new Toggle();
Toggle btnAcceleration = new Toggle();
Toggle btnEnergy = new Toggle(true);

Toggle btnEditor = new Toggle();

Toggle btnDrag = new Toggle();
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

Selectable selected = null;
Selectable pselected = null;

Spring guideHolder = null;
Body guideBody = null;

Body grabbed = null;

PVector mouseWorld = new PVector();   // Mausposition in Weltkoordinaten (m)
PVector mouseVelocity = new PVector(); // Mausgeschwindigkeit in Weltkoordinaten (m/s)

float simTime = 0.0;                  // vergangene Simulationszeit (s)
final float CONTACT_LIFETIME = 0.3;   // Sichtbarkeit eines Kontakts nach der letzten Berührung (s)

float last;

boolean running = false;
boolean doStep = false;
boolean didStep = false;

ScreenSpaceElement focused = null;
WorldSpaceElement captured = null;

void setup() {
  inpGravity.onValue = value -> {
    env.gravity = value;
  };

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

void draw() {
  float now = millis();
  float dt = (now - last) / 1000.0;  // Δd/Zeitdifferenz der letzten Frames
  last = now;

  // Δd wird auf maximal 100 ms beschränkt, damit sehr großes "Stottern" der Bildrate
  // oder eine extrem niedrige Bildrate nicht zu einem unaufholbaren Vorsprung kommt.
  dt = min(dt, 0.1); 
  
  PVector mouseNow = cam.screenToWorld(new PVector(mouseX, mouseY));
  mouseVelocity = PVector.sub(mouseNow, mouseWorld).div(max(dt, 1e-3));
  mouseWorld = mouseNow;

  if (running || doStep) didStep = true;

  // 240 Steps pro Sekunde. Pro Frame werden alle Steps "aufgeholt", die während Δd hätten
  // passieren müssen.
  accumulator += speed * dt;
  while (accumulator >= STEP) {
    tick(STEP); // (siehe Sketch/Simulation.pde)
    accumulator -= STEP;
  }

  if (didStep) energy.add("total", new PVector(simTime, env.totalEnergy()));
  if (didStep) energy.add("kinetic", new PVector(simTime, env.kineticEnergy()));
  if (didStep) energy.add("potential", new PVector(simTime, env.potentialEnergy()));
  if (didStep) energy.add("elastic", new PVector(simTime, env.elasticEnergy()));
  if (didStep && selected != null && selected instanceof Body) {
    Body body = (Body) selected;
    inspectorEnergy.add("kinetic", new PVector(simTime, body.kineticEnergy()));
    inspectorEnergy.add("potential", new PVector(simTime, body.potentialEnergy(env.gravity)));
  } else if (didStep && selected != null && selected instanceof Spring) {
    Spring spring = (Spring) selected;
    inspectorEnergy.add("elastic", new PVector(simTime, spring.elasticEnergy()));
  }

  background(THEME_BACKGROUND);

  if (btnEditor.state) cam.drawGrid();
  if (btnEditor.state && guideHolder != null) if (guideHolder != null) drawThreadGuide(cam, guideHolder, guideBody);
  display.draw(cam); // Welt ganz unten...
  
  if (btnForce.state) forceOverlay.draw(cam); // ...dann Welt-Overlays
  if (btnVelocity.state) velocityOverlay.draw(cam);
  if (btnAcceleration.state) accelerationOverlay.draw(cam);

  if (inspectorEntry != null && selected != null) inspectorEntry.offset = PVector.add(cam.worldToScreen(selected.attach()), new PVector(20, 0));

  overlay.drawToScreen(cam); // ...dann UI
  inspectorOverlay.drawToScreen(cam);
  inspectorArrowOverlay.draw(cam);

  pselected = selected;
  didStep = false;
}

Body getBodyAt(PVector world) {
  for (Body b : env.bodies) {
    float distance = PVector.dist(world, b.position());
    if (distance <= b.radius) {
      return b;
    }
  }
  return null;
}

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

void mousePressed() {
  focus(null);
  PVector mouseScreen = new PVector(mouseX, mouseY);
  PVector mouseWorld = cam.screenToWorld(mouseScreen);
  if (inspectorOverlay.handleMouse(mouseScreen)) return;
  if (overlay.handleMouse(mouseScreen)) return;
  if (inspectorArrowOverlay.handleMouse(mouseWorld, cam)) return;
  inspectorOverlay.remove(inspector);
  selected = getBodyAt(mouseWorld);
  if (selected != null) {
    Body body = (Body) selected;
    NumberField mass = new NumberField(body.mass, value -> value > 0);
    mass.onValue = value -> { body.mass = value; };
    NumberField radius = new NumberField(body.radius, value -> value > 0);
    radius.onValue = value -> { body.radius = value; };
    inspector = new Columns(new Panel(new Rows(
      new Columns(new Label("m="), mass, new Label("\\mathrm{kg}")),
      new Columns(new Label("r="), radius, new Label("\\mathrm{m}"))
    )), inspectorEnergyPanel);
    inspectorEntry = inspectorOverlay.add(inspector, TOP_LEFT, CENTRE_LEFT, PVector.add(cam.worldToScreen(selected.attach()), new PVector(20, 0)));
    inspectorEnergy.clear();
    return;
  }
  selected = getSpringAt(mouseWorld);
  if (selected != null) {
    Spring spring = (Spring) selected;
    NumberField stiffness = new NumberField(spring.stiffness, value -> value > 0);
    stiffness.onValue = value -> { spring.setStiffness(value); };
    NumberField length = new NumberField(spring.length, value -> value > 0);
    length.onValue = value -> { spring.length = value; };
    Label deltaLength = new Label(() -> "" + round(spring.extension() * 10) / 10.0);
    if (spring.stiffness >= THREAD_STIFFNESS) {
      inspector = new Panel(new Rows(
        new Columns(new Label("l_0="), length, new Label("\\mathrm{m}"))
      ));
    } else {
      inspector = new Columns(new Panel(new Rows(
        new Columns(new Label("k="), stiffness, new Label("\\mathrm{N}/\\mathrm{m}")),
        new Columns(new Label("l_0="), length, new Label("\\mathrm{m}")),
        new Columns(new Label("\\Delta l="), deltaLength, new Label("\\mathrm{m}"))
      )), inspectorEnergyPanel);
    }
    inspectorEntry = inspectorOverlay.add(inspector, TOP_LEFT, CENTRE_LEFT, PVector.add(cam.worldToScreen(selected.attach()), new PVector(20, 0)));    
    inspectorEnergy.clear();
    return;
  }

  inspector = null;
  inspectorEntry = null;
}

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

void mouseReleased() {
  if (captured != null) {
    captured.onRelease();
    captured = null;
  }
  guideBody = null;
  guideHolder = null;
  grabbed = null;
}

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
  inspectorOverlay.remove(inspector);
  inspector = null;
  inspectorEntry = null;
  energy.clear();
  simTime = 0;
  inpGravity.setValue(env.gravity);    // Feld zeigt, was wirklich gilt
}

void mouseWheel(MouseEvent e) {
  float c = e.getCount();
  cam.zoom *= pow(1.05, -c);
}

void focus(ScreenSpaceElement element) {
  if (focused == element) return;
  if (focused != null) focused.onBlur();
  focused = element;
}

void keyPressed() {
  if (selected != null && btnEditor.state && keyCode == BACKSPACE && focused == null) {
    env.bodies.remove(selected);
    env.springs.removeIf(s -> s.a == selected || s.b == selected);
    inspectorOverlay.remove(inspector);
    inspectorEntry = null;
    inspector = null;
    selected = null;
  }

  if (focused != null) {
    focused.handleKey(key, keyCode);
    key = 0;
    return;
  }

  if (keyCode == ESC && inspector != null && inspectorEntry != null && selected != null) {
    inspectorOverlay.remove(inspector);
    selected = null;
    inspector = null;
    inspectorEntry = null;
    key = 0;
  }
 
  if (key == ' ' && !btnEditor.state) {
    running = !running;
  }

  if (key == 'r') loadEnvironment(initial.copy());

  // Szenario wechseln (siehe Sketch/Scenarios.pde)
  if (key >= '1' && key <= '9') {
    Environment scenario = createScenario(key - '0');
    if (scenario != null) {
      loadEnvironment(scenario);
      initial = env.copy();
    }
  }

  if (!running && keyCode == ENTER) {
    doStep = true;
  }

  if (keyCode == TAB) {
    btnEditor.set(!btnEditor.state);
  }
}

static float phi(PVector centre, PVector body) {
  float dx = body.x - centre.x;
  float dy = body.y - centre.y;      // Welt: y zeigt nach oben, beim Hängen also negativ
  return degrees(atan2(dx, -dy));
}