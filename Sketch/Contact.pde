class Contact {
  PVector normal;   // unit vector from a to b
  float depth;      // overlap (m)
  PVector point;    // world position of the contact

  Contact(PVector normal, float depth, PVector point) {
    this.normal = normal;
    this.depth = depth;
    this.point = point;
  }
}