//Klasse zum Malen der Kontakte zwischen zwei Bodies

class Contact {
  PVector normal;   //Einheits Vektor von a nach b
  float depth;      //Überhang
  PVector point;    //Weltposition des Kontaktes

  Contact(PVector normal, float depth, PVector point) {
    this.normal = normal;
    this.depth = depth;
    this.point = point;
  }
}