//Definition von Kräften im Programm und wie diese zu malen sind

class Force {
    PVector origin; //Ursprungsort der Kraft, meist body.position
    PVector vector; //Richtung  und Stärke der Kraft
    String label;   //Name der Kraft
    int stroke;     //Farbe des Kraftpfeils

    //Definition zum Aufbau einer Kraft im Programm
    Force(PVector origin, PVector vector, String label, int stroke) {
        this.origin = origin;
        this.vector = vector;
        this.label  = label;
        this.stroke = stroke;
    }

    //Kräfte anhand eines Faktors Skalieren
    Force scaled(float scalar) {
        PVector updated = PVector.mult(this.vector, scalar);
        return new Force(origin, updated, label, stroke);
    }

    //den Vector ausgeben
    PVector getVector() {
        return vector;
    }
}