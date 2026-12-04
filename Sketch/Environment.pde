//Beschreibt die Umgebung des Objektes und die damit einhergehenden eigenschaften

class Environment {
  float gravity;       //Schwerkraft wird definiert
  ArrayList<Body> bodies;
  ArrayList<Spring> springs;
  
  Environment(float gravity) {
    this.gravity = gravity;
    this.bodies = new ArrayList();
    this.springs = new ArrayList();
  }
  
  //Gesamte Potenziale Energie im System
  float potentialEnergy() {
    float total = 0.0;
    for (Body body : this.bodies) {
      total += body.potentialEnergy(this.gravity);
    }
    return total;
  }

  //Gesamte Kinetische Energie im System
  float kineticEnergy() {
    float total = 0.0;
    for (Body body : this.bodies) {
      total += body.kineticEnergy();
    }
    return total;
  }

  //Gesamte Spannenergie im System
  float elasticEnergy() {
    float total = 0.0;
    for (Spring spring : this.springs) {
      total += spring.elasticEnergy();
    }
    return total;
  }

  //Gesamte Energie im System
  float totalEnergy() {
    return potentialEnergy() + elasticEnergy() + kineticEnergy();
  }

  //Festlegen von g (Ortsfaktor) auf 9,81
  Environment() {
    this(9.81);
  }
  
  //Bodies und Springs im Environment Speichern
  int addBody(Body body) {
    this.bodies.add(body);
    return this.bodies.size() - 1; 
  }

  int addSpring(Spring spring) {
    this.springs.add(spring);
    return this.springs.size() - 1;
  }
  
  Body getBody(int index) {
    return this.bodies.get(index);
  }
  
  //Die Bodies und Springs im Environment auslesen
  ArrayList<Body> getBodies() {
    return this.bodies;
  }

  ArrayList<Spring> getSprings() {
    return this.springs;
  }

  // Kopie des gesamten Environments. Die Federn der Kopie hängen an
  // den *kopierten* Körpern; die Zuordnung läuft über den Index in `bodies`
  //Wird benötigt um das Environment und die Bodies zu speichern wenn z.b. der Editor geöffnet wird und danach auf reset gedrückt wird
  Environment copy() {
    Environment copy = new Environment(gravity);

    for (Body body : bodies) {
      copy.addBody(body.copy());
    }

    for (Spring spring : springs) {
      Body a = copy.getBody(bodies.indexOf(spring.a));
      Body b = copy.getBody(bodies.indexOf(spring.b));
      copy.addSpring(spring.copy(a, b));
    }

    return copy;
  }
}