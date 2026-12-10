// Jedes Szenario ist eine Unterklasse von Environment
// und baut im Konstruktor seine Körper und Federn auf.
//
// Wichtig: Federn bestimmen ihre Ruhelänge aus den Positionen beim Erzeugen.
// Soll ein Körper ausgelenkt starten, wird er also entweder schon ausgelenkt
// erzeugt (Faden bleibt so lang wie gewollt) oder erst *nach* dem Erzeugen
// der Feder verschoben (Feder ist dann gespannt).
//
// Koordinaten: Ursprung in der Bildmitte, y zeigt nach oben, 1 = 1 m.
// Sichtbar sind ungefähr x ∈ [-12.8, 12.8] und y ∈ [-8, 8].

class Scenario extends Environment {
  int anchors = 0;

  // Fester Aufhängepunkt
  Body anchor(float x, float y) {
    Body a = new Circle("a_" + anchors++, 1.0, 0.25, true);
    a.setPosition(new PVector(x, y));
    addBody(a);
    return a;
  }

  // Beweglicher Körper
  Body mass(String name, float m, float r, PVector position) {
    Body b = new Circle(name, m, r, false);
    b.setPosition(position);
    addBody(b);
    return b;
  }

  // Punkt im Abstand `length` unter `origin`, um `angle` Grad aus der
  // Senkrechten ausgelenkt (positiv = nach rechts).
  PVector hanging(Body origin, float length, float angle) {
    float t = radians(angle);
    return new PVector(
      origin.position.x + length * sin(t),
      origin.position.y - length * cos(t)
    );
  }

  // Feste Halbebene durch `point`; `normal` zeigt in den freien Raum
  Body plane(String name, PVector point, PVector normal) {
    Body p = new HalfPlane(name, point, normal);
    addBody(p);
    return p;
  }

  Spring thread(Body a, Body b) {
    Spring s = new Spring(THREAD_STIFFNESS, a, b);
    addSpring(s);
    return s;
  }

  Spring spring(float stiffness, Body a, Body b) {
    Spring s = new Spring(stiffness, a, b);
    addSpring(s);
    return s;
  }
}

class NewtonPendulum extends Environment {
  NewtonPendulum() {
    super();
    for (int i = 0; i < 5; i++) {
      Body nAnchor = new Circle("a_" + i, 1.0, 0.25, true);
      nAnchor.setPosition(new PVector(0.5 * i, 2.5));
      addBody(nAnchor);

      Body nBody = new Circle("m_" + i, 1.0, 0.25, false);
      nBody.setPosition(new PVector(0.5 * i, 0));
      addBody(nBody);

      Spring nSpring = new Spring(THREAD_STIFFNESS, nAnchor, nBody);
      addSpring(nSpring);
    }

    Body anchor = new Circle("a_5", 1.0, 0.25, true);
    anchor.setPosition(new PVector(0.5 * 5, 2.5));
    addBody(anchor);

    Body body = new Circle("m_5", 1.0, 0.25, false);
    body.setPosition(new PVector(0.5 * 5 + 2.5, 2.5));
    addBody(body);

    System.out.println(THREAD_STIFFNESS);
    Spring spring = new Spring(THREAD_STIFFNESS, anchor, body);
    addSpring(spring);
  }
}

// 1) Einfaches Fadenpendel, um 30° ausgelenkt.
class SimplePendulum extends Scenario {
  SimplePendulum() {
    Body a = anchor(0, 3);
    Body m = mass("m", 1.0, 0.25, hanging(a, 4, 30));
    thread(a, m);
  }
}

// 2) Doppelpendel: zwei Fäden hintereinander, chaotische Bewegung.
class DoublePendulum extends Scenario {
  DoublePendulum() {
    Body a = anchor(0, 2);
    Body m1 = mass("m_1", 1.0, 0.2, hanging(a, 2.5, 120));
    Body m2 = mass("m_2", 1.0, 0.2, hanging(m1, 2.5, 160));
    thread(a, m1);
    thread(m1, m2);
  }
}

// 3) Elastisches Pendel: Masse an einer weichen Feder statt an einem Faden.
//    Pendel- und Federschwingung tauschen Energie aus.
class ElasticPendulum extends Scenario {
  ElasticPendulum() {
    Body a = anchor(0, 4);
    Body m = mass("m", 1.0, 0.25, hanging(a, 3, 50));
    spring(25, a, m);
  }
}

// 4) Gekoppelte Pendel: zwei gleiche Fadenpendel, deren Massen über eine
//    weiche Feder verbunden sind. Die Energie wandert hin und her (Schwebung).
class CoupledPendulums extends Scenario {
  CoupledPendulums() {
    Body a1 = anchor(-1.5, 3);
    Body a2 = anchor(1.5, 3);
    Body m1 = mass("m_1", 1.0, 0.25, hanging(a1, 4, 0));
    Body m2 = mass("m_2", 1.0, 0.25, hanging(a2, 4, 0));
    thread(a1, m1);
    thread(a2, m2);
    spring(1, m1, m2); // Ruhelänge = Abstand in der Ruhelage

    // Erst jetzt auslenken, damit die Kopplungsfeder ihre Ruhelänge
    // aus der Ruhelage bekommt. Die Fadenlänge bleibt dabei gleich.
    m1.setPosition(hanging(a1, 4, -20));
  }
}

// 5) Vertikaler Federschwinger: Masse an einer Feder, startet entspannt
//    und schwingt um die durch die Gewichtskraft gedehnte Lage.
class SpringOscillator extends Scenario {
  SpringOscillator() {
    Body a = anchor(0, 4);
    Body m = mass("m", 1.0, 0.25, hanging(a, 2, 0));
    spring(2, a, m);
  }
}

// 6) Kette: mehrere Massen, verbunden durch Fäden, waagerecht an einem
//    Punkt aufgehängt. Fällt herunter und schwingt wie ein Seil.
//    Massen unter ca. 0,75 kg machen die steifen Fäden bei STEP = 1 ms
//    instabil, deshalb 1 kg pro Glied.
class Chain extends Scenario {
  Chain() {
    Body previous = anchor(-4, 3);
    for (int i = 1; i <= 8; i++) {
      Body m = mass("m_" + i, 1.0, 0.15, new PVector(-4 + i * 0.8, 3));
      if (i == 4 || i == 5) {
        m.velocity = new PVector(0, 2.0);
      }
      thread(previous, m);
      previous = m;
    }
  }
}

// 7) Stoß ungleicher Massen: eine schwere Kugel trifft eine leichte,
//    die in Ruhe direkt daneben hängt.
class UnequalCollision extends Scenario {
  UnequalCollision() {
    float r1 = 0.4;
    float r2 = 0.25;
    float gap = 0.01; // kleiner Abstand, damit die Kugeln sich am Start nicht berühren

    Body a1 = anchor(0, 3);
    Body a2 = anchor(r1 + r2 + gap, 3);
    Body heavy = mass("m_1", 3.0, r1, hanging(a1, 4, -40));
    Body light = mass("m_2", 1.0, r2, hanging(a2, 4, 0));
    thread(a1, heavy);
    thread(a2, light);
  }
}

class TripleSpring extends Scenario {
  TripleSpring() {
    float r = 0.25;

    Body a = anchor(0, 3);
    Body b1 = mass("m_1", 1.0, r, hanging(a, 4, 0));
    Body b2 = mass("m_2", 1.0, r, hanging(b1, 4, 0));
    Body b3 = mass("m_3", 1.0, r, hanging(b2, 4, 0));
    spring(25, a, b1);
    spring(25, b1, b2);
    spring(25, b2, b3);
  }
}

// 9) Trampolin: waagerechte, vorgespannte Perlenkette zwischen zwei Ankern,
//    auf die ein Ball fällt.
//
//    - Ruhelänge < Punktenabstand  ->  Kette steht von Anfang an unter Zug
//      (Spannkraft = D * (Abstand - Ruhelänge)); ohne Vorspannung würde sie
//      wie ein loses Seil durchhängen und nichts abfedern.
//    - D = 600 liegt unter THREAD_STIFFNESS (kein kritisch gedämpfter Faden),
//      aber über 500, wird also als Linie statt als Zickzack-Feder gezeichnet.
//    - Die Dämpfung wird von Hand gesetzt (Spring-Konstruktor setzt sie nur
//      für steife Fäden), damit das Netz nach dem Aufprall zur Ruhe kommt.
//    - Gesamtbreite 12,8 m, passt ins Bild (sichtbar: x in [-12.8, 12.8]).

//Gerade nicht auswählbar da schon alle Tasten mit anderen Szenarios belegt sind
class Trampolin extends Scenario {
  void tie(Body a, Body b, float stiffness, float restLength, float zeta) {
    Spring s = spring(stiffness, a, b);
    s.length = restLength;                       // Vorspannung
    float mu = a.fixed ? b.mass : (b.fixed ? a.mass : (a.mass * b.mass) / (a.mass + b.mass));
    s.damping = 2 * zeta * sqrt(stiffness * mu); // c = 2 * zeta * sqrt(D * mu)
  }

  Trampolin() {
    int n = 100;                    // Anzahl Punkte
    float half = 6.4;              // halbe Breite
    float gap = 2 * half / (n + 1);   // Perlenabstand = 0,8 m
    float stiffness = 1000 * 2;
    float restLength = 0.8 * gap;  // 20 % kürzer als der Abstand -> ca. 96 N Vorspannung
    float zeta = 0.5;

    Body previous = anchor(-half, 0);
    for (int i = 1; i <= n; i++) {
      Body bead = mass("m_" + i, 0.01, 0.01, new PVector(-half + i * gap, 0));
      tie(previous, bead, stiffness, restLength, zeta);
      previous = bead;
    }
    Body right = anchor(half, 0);
    tie(previous, right, stiffness, restLength, zeta);   // Verbindung zum rechten Anker nach der Schleife

    mass("m", 5.0, 0.4, new PVector(0, 4));   // Fallender Ball
  }
}

// 10) Boden und schräge Wand: eine Kugel fällt auf den Boden, eine zweite
//     springt die Schräge hinunter.
//     Stoßzahl e = 1, die Kugeln springen also ungedämpft weiter.
class Ground extends Scenario {
  Ground() {
    plane("floor", new PVector(0, -4), new PVector(0, 1));
    plane("slope", new PVector(-8, -4), new PVector(1, 1));   // 45°, links ansteigend

    mass("m_1", 1.0, 0.3, new PVector(0, 2));
    mass("m_2", 1.0, 0.3, new PVector(-7, 2));
  }
}

// Erzeugt das Szenario mit der Nummer `index` (Tasten 0–9).
Environment createScenario(int index) {
  switch (index) {
    case 1: return new SimplePendulum();
    case 2: return new SpringOscillator();
    case 3: return new TripleSpring();
    case 4: return new ElasticPendulum();
    case 5: return new DoublePendulum();
    case 6: return new NewtonPendulum();
    case 7: return new Chain();
    case 8: return new UnequalCollision();
    case 9: return new CoupledPendulums();
    case 0: return new Ground();
    default: return null;
  }
}