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

// 11) Dreifachpendel: drei Fäden hintereinander, eine Stufe über dem
//     Doppelpendel. Chaotisch: schon winzige Unterschiede im Startwinkel
//     führen nach wenigen Sekunden zu völlig anderen Bahnen.
//
//     Die Fadenlängen sind absichtlich verschieden gewählt (3,6 / 1,8 / 1,2 m):
//     So können die Kugeln nie aneinander oder an die Aufhängung stoßen,
//     denn die Mindestabstände (m_3 – Aufhängung: 3,6 − 1,8 − 1,2 = 0,6 m,
//     m_1 – m_3: 1,8 − 1,2 = 0,6 m) sind größer als die Summe der Radien.
//     Ein Stoß zwischen zwei Körpern, die über steife Fäden verbunden sind,
//     würde sonst durch die Fadendämpfung Energie "verschlucken".
class TriplePendulum extends Scenario {
  TriplePendulum() {
    float r = 0.15;

    Body a = anchor(0, 1);
    Body m1 = mass("m_1", 1.0, r, hanging(a, 3.6, 60));
    Body m2 = mass("m_2", 1.0, r, hanging(m1, 1.8, 90));
    Body m3 = mass("m_3", 1.0, r, hanging(m2, 1.2, 120));
    thread(a, m1);
    thread(m1, m2);
    thread(m2, m3);
  }
}

// 12) Pendelwelle: 14 ungekoppelte Fadenpendel mit unterschiedlicher Länge.
//     Pendel i macht in `cycle` Sekunden genau (firstSwings + i) Schwingungen,
//     also T_i = cycle / (firstSwings + i) und damit l_i = g * (T_i / 2π)².
//     Alle starten in Phase, laufen dann auseinander und bilden Wellen,
//     Schlangen und scheinbares Chaos – nach `cycle` Sekunden sind alle
//     wieder gleichzeitig am Startpunkt.
//
//     - Kleiner Startwinkel (10°), damit die Periode kaum vom Winkel abhängt
//       (T = 2π·√(l/g) gilt nur für kleine Winkel).
//     - Wo sich benachbarte Pendel überkreuzen (lange Pendel), sind ihre
//       Fadenlängen so verschieden, dass die Kugeln einander nicht berühren.
class PendulumWave extends Scenario {
  PendulumWave() {
    int n = 14;            // Anzahl Pendel
    int firstSwings = 8;   // Schwingungen des längsten Pendels pro Zyklus
    float cycle = 30;      // Zyklusdauer in s
    float spacing = 0.9;   // Abstand der Aufhängungen
    float angle = 10;      // Startauslenkung in Grad

    for (int i = 0; i < n; i++) {
      float period = cycle / (firstSwings + i);
      float l = gravity * sq(period / TWO_PI);
      float x = (i - (n - 1) / 2.0) * spacing;

      Body a = anchor(x, 2);
      Body m = mass("m_" + (i + 1), 1.0, 0.15, hanging(a, l, angle));
      thread(a, m);
    }
  }
}

// 13) Pendelkette: acht gleiche Fadenpendel nebeneinander, benachbarte Massen
//     sind durch weiche Federn gekoppelt (wie CoupledPendulums, nur mit
//     mehr Gliedern). Das erste Pendel wird angestoßen, die Auslenkung
//     läuft als Welle durch die Kette, wird am freien Ende reflektiert
//     und kommt zurück.
//     Die Welle ist dispersiv, ω hängt von der Wellenlänge ab:
//         ω² = g/l + 2·D/m · (1 − cos(q · Abstand))
//     Die Welle zerfließt deshalb beim Laufen und die Energie verteilt sich
//     nach und nach auf alle Pendel.
class PendulumChain extends Scenario {
  PendulumChain() {
    int n = 8;
    float spacing = 1.5;
    float l = 3;

    Body[] pendulum = new Body[n];
    Body firstAnchor = null;

    for (int i = 0; i < n; i++) {
      float x = (i - (n - 1) / 2.0) * spacing;
      Body a = anchor(x, 3);
      if (i == 0) firstAnchor = a;

      pendulum[i] = mass("m_" + (i + 1), 1.0, 0.2, hanging(a, l, 0));
      thread(a, pendulum[i]);
      if (i > 0) spring(4, pendulum[i - 1], pendulum[i]);   // Ruhelänge = Abstand in der Ruhelage
    }

    // Erst jetzt das erste Pendel anstoßen, damit die Federn ihre Ruhelänge
    // aus der Ruhelage bekommen.
    pendulum[0].setPosition(hanging(firstAnchor, l, -18));
  }
}

// 14) Federkette ohne Schwerkraft: drei gleiche Massen zwischen zwei Wänden,
//     verbunden durch vier gleiche Federn. Nur die linke Masse wird
//     ausgelenkt und regt dadurch alle drei Eigenschwingungen gleichzeitig an:
//         ω_j = 2·√(D/m) · sin(j·π / 8)   mit j = 1, 2, 3   (T ≈ 1,84 s / 0,99 s / 0,76 s)
//         j = 1: alle schwingen gleichphasig,
//         j = 2: die mittlere steht still, die äußeren gegenphasig,
//         j = 3: benachbarte Massen schwingen gegenphasig.
//     Da die drei Frequenzen in keinem rationalen Verhältnis stehen
//     (z. B. ω_2 / ω_1 = 2·cos(π/8) ≈ 1,85), wiederholt sich die Bewegung
//     nie genau (quasiperiodisch).
class SpringChain extends Scenario {
  SpringChain() {
    gravity = 0;          // sonst hängt die Kette durch

    int n = 3;
    float gap = 3;        // Ruhelänge aller Federn
    float k = 20;
    float half = (n + 1) * gap / 2;

    Body[] m = new Body[n];
    Body previous = anchor(-half, 0);
    for (int i = 0; i < n; i++) {
      m[i] = mass("m_" + (i + 1), 1.0, 0.3, new PVector(-half + (i + 1) * gap, 0));
      spring(k, previous, m[i]);
      previous = m[i];
    }
    Body right = anchor(half, 0);
    spring(k, previous, right);

    // Erst nach dem Erzeugen der Federn auslenken (Ruhelänge bleibt gap)
    m[0].setPosition(new PVector(m[0].position.x + 1.0, 0));
  }
}

// 15) Federnetz: 3 × 3 Massen, jeweils mit ihren Nachbarn durch Federn
//     verbunden, der Rand ist an festen Ankern befestigt (zweidimensionale
//     "Trommel"). Ohne Schwerkraft. Die Federn sind vorgespannt
//     (Ruhelänge < Abstand), nur dann gibt es auch eine rücktreibende
//     Kraft quer zur Feder – sonst würden x- und y-Schwingung fast
//     unabhängig laufen. Eine einzelne ausgelenkte Masse regt viele
//     Eigenschwingungen des Netzes an, die Bahnen werden Lissajous-ähnliche
//     Figuren.
class SpringNet extends Scenario {
  SpringNet() {
    gravity = 0;

    int n = 3;               // n × n bewegliche Massen
    float gap = 2.2;         // Gitterabstand
    float k = 15;
    float rest = 0.6 * gap;  // Ruhelänge der Federn -> Vorspannung

    // (n + 2) × (n + 2) Gitter: der äußere Ring sind Anker, innen die Massen.
    // Die Ecken des Rings werden nicht gebraucht.
    int size = n + 2;
    Body[][] grid = new Body[size][size];
    for (int i = 0; i < size; i++) {
      for (int j = 0; j < size; j++) {
        boolean edgeI = (i == 0 || i == size - 1);
        boolean edgeJ = (j == 0 || j == size - 1);
        if (edgeI && edgeJ) continue;

        float x = (i - (size - 1) / 2.0) * gap;
        float y = (j - (size - 1) / 2.0) * gap;
        if (edgeI || edgeJ) {
          grid[i][j] = anchor(x, y);
        } else {
          grid[i][j] = mass("m_" + i + "_" + j, 1.0, 0.25, new PVector(x, y));
        }
      }
    }

    // Federn zwischen waagerechten und senkrechten Nachbarn
    // (zwei Anker werden nie miteinander verbunden)
    for (int i = 0; i < size; i++) {
      for (int j = 0; j < size; j++) {
        if (grid[i][j] == null) continue;
        if (i + 1 < size && grid[i + 1][j] != null && !(grid[i][j].fixed && grid[i + 1][j].fixed)) {
          spring(k, grid[i][j], grid[i + 1][j]).length = rest;
        }
        if (j + 1 < size && grid[i][j + 1] != null && !(grid[i][j].fixed && grid[i][j + 1].fixed)) {
          spring(k, grid[i][j], grid[i][j + 1]).length = rest;
        }
      }
    }

    // Anstoßen: eine Masse seitlich versetzt loslassen
    Body start = grid[1][3];
    start.setPosition(new PVector(start.position.x + 0.8, start.position.y - 0.5));
  }
}

// 16) Federpendel mit Fadenpendel (Resonanz): oben eine schwere Masse an einer
//     Feder, an ihr hängt an einem Faden eine leichte Kugel. Die Feder ist so
//     abgestimmt, dass die Auf-und-ab-Schwingung doppelt so schnell ist wie
//     die langsame Pendel-Eigenschwingung:
//         ω_Feder = √(D / (m_1 + m_2)) ≈ 3,2 s⁻¹  ≈  2 · ω_Pendel (≈ 1,6 s⁻¹)
//     Bei diesem 2:1-Verhältnis gibt es eine "parametrische Resonanz": Das
//     Pendel schwingt anfangs nur um 3° aus, schaukelt sich aber auf (bis
//     fast 3 m zur Seite), während die Feder fast zur Ruhe kommt – und danach
//     wandert die Energie wieder zurück in die Federschwingung.
//     Ein Zyklus dauert etwa 30 s.
class ResonancePendulum extends Scenario {
  ResonancePendulum() {
    float m1 = 5.0;    // obere Masse (an der Feder)
    float m2 = 1.0;    // untere Kugel (am Faden)
    float k = 61;      // Federkonstante, passend zu den Massen und Längen

    Body a = anchor(0, 5.5);
    Body upper = mass("m_1", m1, 0.35, hanging(a, 2, 0));
    Body lower = mass("m_2", m2, 0.2, hanging(upper, 2.5, 3));
    spring(k, a, upper);
    thread(upper, lower);

    // Erst jetzt beide Massen gemeinsam nach unten ziehen: die Feder wird
    // gespannt, der Faden behält seine Länge. Statische Dehnung durch die
    // Gewichtskraft: (m_1 + m_2) · g / k, dazu 0,8 m Schwingungsamplitude.
    float shift = (m1 + m2) * gravity / k + 0.8;
    upper.setPosition(new PVector(upper.position.x, upper.position.y - shift));
    lower.setPosition(new PVector(lower.position.x, lower.position.y - shift));
  }
}

// 17) Newton-Pendel mit abgestuften Massen: sechs Kugeln hängen nebeneinander
//     und berühren sich, von links nach rechts werden sie leichter
//     (Radius ∝ ∛m, die Dichte ist also gleich). Die schwerste Kugel
//     wird ausgelenkt und trifft die Kette. Bei elastischen Stößen wird
//     bei jedem Stoß ein Teil der Energie an die leichtere Kugel
//     weitergegeben: die letzte, leichteste Kugel fliegt etwa sechsmal so
//     hoch, wie die schwere Kugel gestartet ist.
//     Hinweis: Jeder Stoß kostet in der Simulation etwas Energie (Fäden-
//     dämpfung, Positionskorrektur), die Bewegung klingt daher nach
//     etwa einer Minute weitgehend ab.
class GradedCradle extends Scenario {
  GradedCradle() {
    float[] masses = { 6.0, 4.0, 2.7, 1.8, 1.2, 0.8 };
    float l = 4;

    // Radien aus den Massen, dann die Aufhängungen so legen, dass sich
    // benachbarte Kugeln gerade berühren
    int n = masses.length;
    float[] radius = new float[n];
    float[] x = new float[n];
    for (int i = 0; i < n; i++) {
      radius[i] = 0.2 * pow(masses[i], 1.0 / 3.0);
      if (i > 0) x[i] = x[i - 1] + radius[i - 1] + radius[i];
    }
    float offset = x[n - 1] / 2;   // Kette um die Bildmitte zentrieren

    Body firstAnchor = null;
    Body first = null;
    for (int i = 0; i < n; i++) {
      Body a = anchor(x[i] - offset, 3);
      Body m = mass("m_" + (i + 1), masses[i], radius[i], hanging(a, l, 0));
      thread(a, m);
      if (i == 0) {
        firstAnchor = a;
        first = m;
      }
    }

    // Schwere Kugel erst nach dem Faden auslenken (Fadenlänge bleibt l)
    first.setPosition(hanging(firstAnchor, l, -30));
  }
}

// 18) Federndes Doppelpendel: wie das Doppelpendel, nur hängen statt der
//     Fäden zwei weiche Federn hintereinander. Jede Masse kann jetzt
//     pendeln *und* auf und ab schwingen (vier statt zwei Freiheitsgrade).
//     Die Energie wandert ständig zwischen Lage-, Bewegungs- und
//     Spannenergie (siehe Energiediagramm), die Bahnen sind chaotisch.
//     Weiche Federn sind im Gegensatz zu Fäden ungedämpft, die Gesamtenergie
//     bleibt daher gut erhalten.
//     Beide Federn starten entspannt und werden von der Gewichtskraft
//     gleich zu Beginn gedehnt.
class ElasticDoublePendulum extends Scenario {
  ElasticDoublePendulum() {
    float l = 2.2;    // Ruhelänge beider Federn
    float k = 30;     // Federkonstante beider Federn

    Body a = anchor(0, 3);
    Body m1 = mass("m_1", 1.0, 0.25, hanging(a, l, 60));
    Body m2 = mass("m_2", 1.0, 0.25, hanging(m1, l, 100));
    spring(k, a, m1);
    spring(k, m1, m2);
  }
}

// Erzeugt das Szenario zur gedrückten Taste (Ziffern 0–9, Buchstaben a–k).
Environment createScenario(char key) {
  switch (key) {
    case '1': return new SimplePendulum();
    case '2': return new SpringOscillator();
    case '3': return new TripleSpring();
    case '4': return new ElasticPendulum();
    case '5': return new DoublePendulum();
    case '6': return new NewtonPendulum();
    case '7': return new Chain();
    case '8': return new UnequalCollision();
    case '9': return new CoupledPendulums();
    case '0': return new Ground();
    case 'a': return new TriplePendulum();
    case 's': return new PendulumWave();
    case 'd': return new PendulumChain();
    case 'f': return new SpringChain();
    case 'g': return new SpringNet();
    case 'h': return new ResonancePendulum();
    case 'j': return new GradedCradle();
    case 'k': return new ElasticDoublePendulum();
    case 'l': return new Trampolin();
    default: return null;
  }
}