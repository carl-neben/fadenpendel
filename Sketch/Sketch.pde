final float STEP = 1.0 / (1000.0);
final float FORCE_SCALE = 0.075;
final float ACCELERATION_SCALE = 0.1;
float accumulator = 0.0;
float speed = 1.0;

Environment initial = new Environment();
Environment env = new NewtonPendulum();
Camera cam = new Camera();
Display display = new Display();

ScreenSpaceOverlay overlay = new ScreenSpaceOverlay();
ScreenSpaceOverlay inspectorOverlay = new ScreenSpaceOverlay();

ScreenSpaceElement inspector = null;
ScreenSpaceOverlay.Entry inspectorEntry = null;

Toggle btnForce = new Toggle();
Toggle btnVelocity = new Toggle();
Toggle btnAcceleration = new Toggle();

Toggle btnDrag = new Toggle(true);
Toggle btnGravity = new Toggle(true);
NumberField inpGravity = new NumberField(9.81);

ScreenSpaceElement controls = new Panel(new Rows(
  new Columns(btnForce, new Label("\\text{Force}")),
  new Columns(btnVelocity, new Label("\\text{Velocity}")),
  new Columns(btnAcceleration, new Label("\\text{Acceleration}"))
));

ScreenSpaceElement constants = new Panel(new Rows(
  new Columns(btnDrag, new Label("\\text{Drag}")),
  new Columns(btnGravity, new Label("\\text{Gravity}"), inpGravity)
));

ScreenSpaceElement menu = new Rows(controls, constants);

WorldSpaceOverlay forceOverlay = new WorldSpaceOverlay();
WorldSpaceOverlay velocityOverlay = new WorldSpaceOverlay();
WorldSpaceOverlay accelerationOverlay = new WorldSpaceOverlay();

Selectable selected = null;
Selectable pselected = null;

float simTime = 0.0;                  // vergangene Simulationszeit (s)
final float CONTACT_LIFETIME = 0.3;   // Sichtbarkeit eines Kontakts nach der letzten Berührung (s)

float last;

boolean running = false;
boolean doStep = false;

ScreenSpaceElement focused = null;

void setup() {
  inpGravity.onValue = value -> {
    env.gravity = value;
  };

  size(1280, 800);
  pixelDensity(2);
  
  initial = env.copy();

  // Initialisiert die UI

  overlay.add(menu, TOP_LEFT, new PVector(50, 50));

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
  
  // 240 Steps pro Sekunde. Pro Frame werden alle Steps "aufgeholt", die während Δd hätten
  // passieren müssen.
  accumulator += speed * dt;
  while (accumulator >= STEP) {
    tick(STEP); // (siehe Sketch/Simulation.pde)
    accumulator -= STEP;
  }

  background(THEME_BACKGROUND);

  display.draw(cam); // Welt ganz unten...
  
  if (btnForce.state) forceOverlay.draw(cam); // ...dann Welt-Overlays
  if (btnVelocity.state) velocityOverlay.draw(cam);
  if (btnAcceleration.state) accelerationOverlay.draw(cam);

  if (inspectorEntry != null && selected != null) inspectorEntry.offset = PVector.add(cam.worldToScreen(selected.attach()), new PVector(20, 0));

  overlay.drawToScreen(cam); // ...dann UI
  inspectorOverlay.drawToScreen(cam);

  pselected = selected;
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
  if (inspectorOverlay.handleMouse(mouseScreen)) return;
  if (overlay.handleMouse(mouseScreen)) return;
  inspectorOverlay.remove(inspector);
  PVector mouseWorld = cam.screenToWorld(mouseScreen);
  selected = getBodyAt(mouseWorld);
  if (selected != null) {
    Body body = (Body) selected;
    NumberField mass = new NumberField(body.mass, value -> value > 0);
    mass.onValue = value -> { body.mass = value; };
    NumberField radius = new NumberField(body.radius, value -> value > 0);
    radius.onValue = value -> { body.radius = value; };
    inspector = new Panel(new Rows(
      new Columns(new Label("m="), mass, new Label("\\mathrm{kg}")),
      new Columns(new Label("r="), radius, new Label("\\mathrm{m}"))
    ));
    inspectorEntry = inspectorOverlay.add(inspector, TOP_LEFT, CENTRE_LEFT, PVector.add(cam.worldToScreen(selected.attach()), new PVector(20, 0)));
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
      inspector = new Panel(new Rows(
        new Columns(new Label("k="), stiffness, new Label("\\mathrm{N}/\\mathrm{m}")),
        new Columns(new Label("l_0="), length, new Label("\\mathrm{m}")),
        new Columns(new Label("\\Delta l="), deltaLength, new Label("\\mathrm{m}"))
      ));
    }
    inspectorEntry = inspectorOverlay.add(inspector, TOP_LEFT, CENTRE_LEFT, PVector.add(cam.worldToScreen(selected.attach()), new PVector(20, 0)));    
    return;
  }

  inspector = null;
  inspectorEntry = null;
}

void mouseDragged() {
  cam.handleDrag();
}

// Lädt ein Environment und gleicht die UI daran an.
void loadEnvironment(Environment environment) {
  focus(null);                         // halb getippte Eingaben verwerfen
  env = environment;
  running = false;
  selected = null;
  inspectorOverlay.remove(inspector);
  inspector = null;
  inspectorEntry = null;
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
  if (focused != null) {
    focused.handleKey(key, keyCode);
    key = '0';
    return;
  }

  if (keyCode == ESC && inspector != null && inspectorEntry != null && selected != null) {
    inspectorOverlay.remove(inspector);
    selected = null;
    inspector = null;
    inspectorEntry = null;
    key = '0';
  }
 
  if (key == ' ') {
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
}