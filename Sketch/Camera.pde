// Die Camera Klasse ist im generellen dafür zuständig, 
// das man im Programm sich umgucken und Zoomen kann, während sich das UI nicht verändert.

import org.scilab.forge.jlatexmath.*; // Latex Libary für Mathematische Zeichen Laden
import java.util.HashMap;

static HashMap<String, TeXIcon> cache = new HashMap<String, TeXIcon>();

static TeXIcon latexIcon(String tex, float size) { // Funktion um dem Text die benötigten Mathematischen Zeichen hinzuzufügen
  String key = size + "|" + tex;
  TeXIcon icon = cache.get(key);
  if (icon == null) {
    icon = new TeXFormula(tex).new TeXIconBuilder()
      .setStyle(TeXConstants.STYLE_DISPLAY)
      .setSize(size)
      .build();
    icon.setForeground(java.awt.Color.BLACK);
    cache.put(key, icon);
  }
  return icon;
}

static TeXIcon latexIcon(String tex, float size, float maxWidth) {
  String key = maxWidth + "|" + size + "|" + tex;
  TeXIcon icon = cache.get(key);
  if (icon == null) {
    icon = new TeXFormula(tex).new TeXIconBuilder()
      .setStyle(TeXConstants.STYLE_DISPLAY)
      .setSize(size)
      .setWidth(TeXConstants.UNIT_PIXEL, maxWidth, TeXConstants.ALIGN_LEFT)
      .setInterLineSpacing(TeXConstants.UNIT_EX, 0.5f)
      .build();
    icon.setForeground(java.awt.Color.BLACK);
    cache.put(key, icon);
  }
  return icon;
}

class Camera { //Erstellen der Camera Klasse
  static final float SCALE = 50; //float für die Skala des gemalten Scenarios
  
  float x, y; //x und y position der "Camera"
  float zoom; //float für den zoom Faktor

  boolean active = false; //Camera an und ausschaltbar

  void drawLabel(String text, PVector attachment) { //void fürs malen von Labels
    latex(text, attachment.x, attachment.y);
  }

  void latex(String tex, float x, float y) {
    latex(tex, x, y, 16);
  }

  void latex(TeXIcon icon, float x, float y) {
    pushMatrix();
    translate(x, y);
    scale(1 / zoom, -1 / zoom);  // zurück auf Pixel und y-Spiegelung aufheben
    latexScreen(icon, 0, 0);
    popMatrix();
  }

  // Zeichnet eine Formel an einer Position in Welt-Koordinaten
  void latex(String tex, float x, float y, float size) {
    pushMatrix();
    translate(x, y);
    scale(1 / zoom, -1 / zoom);  // zurück auf Pixel und y-Spiegelung aufheben
    latexScreen(tex, 0, 0, size);
    popMatrix();
  }

  // Zeichnet eine Formel an einer Position in Bildschirm-Pixeln
  // (außerhalb von cam.enter()/cam.leave(), z. B. für UI wie Buttons).
  // Die Formel wird links-unten an (x, y) ausgerichtet.
  void latexScreen(String tex, float x, float y, float size) {
    TeXIcon icon = latexIcon(tex, size);
    latexScreen(icon, x, y);
  }

  void latexScreen(TeXIcon icon, float x, float y) {
    int h = icon.getIconHeight();

    java.awt.Graphics2D g2 = ((processing.awt.PGraphicsJava2D) g).g2;
    pushMatrix();
    translate(x, y);
    icon.paintIcon(null, g2, 0, -h);
    popMatrix();
  }

  Camera() { //Erstellen eines Camera Objektes mit den zu sehenden eigenschaften
    this.x = 0;
    this.y = 0;
    this.zoom = 50;
  }

  PVector screenToWorld(PVector screen) {
    return new PVector((screen.x - width / 2) / zoom + x, -(screen.y - height / 2) / zoom + y);
  }

  PVector worldToScreen(PVector world) {
    return new PVector(((world.x - x) * zoom) + width / 2, (-(world.y - y) * zoom) + height / 2);
  }

  float screenToWorld(float length) {
    return length / zoom;
  }

  float log10 (float x) {
    return (log(x) / log(10));
  }

  // Abstand zwischen zwei Grid-Linien in Welt-Koordinaten (Zweierpotenz).
  float gridStep() {
    float target = 50 / zoom; // Grid Linien sollten ca. 50 px auseinander sein
    return pow(2, floor(log(target) / log(2)));
  }

  // Nächster Schnittpunkt des Grids zu einer Position in Welt-Koordinaten.
  PVector closestGridPoint(PVector position) {
    float step = gridStep();
    return new PVector(
      round(position.x / step) * step,
      round(position.y / step) * step
    );
  }

  void drawGrid() {           //Gitternetz malen, wenn der Editor Modus aktiv ist
    boolean before = this.active;
    enter();                  //In die Camera Matrix gehen

    float step = gridStep();  //Definition von abständen um Gitternetz

    int majorEvery = 10;      //Definition wie viele Dünne linien kommen bevor eine dicke kommt

    // Minimal und maximal sichtbare welt koordinaten
    float minX = -(width / zoom) + this.x;
    float maxX = (width / zoom) + this.x;
    float minY = -(height / zoom) + this.y;
    float maxY = (height / zoom) + this.y;

    int firstX = floor(minX / step);  //Erstes x bestimmen
    int lastX = ceil(maxX / step);    //Letztes x bestimmen

    for (int i = firstX; i <= lastX; i++) { // Vom ersten bis zum letzten x wert durchgehen
      float x = i * step;         //x Wert bestimmen
      if (i % majorEvery == 0) {  //Jede Große Linie dicker Zeichnen
        this.strokeWeight(1.5);
        stroke(50, 50, 50, 160);
      } else {                    //Die anderen Linien dünner zeichnen
        this.strokeWeight(0.5);
        stroke(50, 50, 50, 70);
      }
      line(x, minY, x, maxY);     //Linie am x wert vom minimalen bis zum maximalen y Wert malen
    }

    int firstY = floor(minY / step);  //Erstes y bestimmen
    int lastY = ceil(maxY / step);    //Letztes y bestimmen

    for (int i = firstY; i <= lastY; i++) { //Vom ersten bis zum letzten y wert durchgehen
      float y = i * step;           //y Wert bestimmen
      if (i % majorEvery == 0) {    //Jede Große Linie dicker zeichnen
        this.strokeWeight(1.5);
        stroke(50, 50, 50, 160);
      } else {                      //Die anderen Linien dünner zeichnen
        this.strokeWeight(0.5);
        stroke(50, 50, 50, 70);
      }
      line(minX, y, maxX, y);       //Linie am y wert vom minimalen bis zum maximalen x Wert malen
    }

    if (!before) leave();           //Wenn die Funktion fertig ist wird die Matrix wieder verlassen
  }

  void enter() { //Ändert das Koordinaten System zum Bezugssystem der Simulation
    if (active) return;
    pushMatrix();                      //Eine Camera Matrix wird gepusht dadurch speichert sich die Position
    translate(width / 2, height / 2);  // den Ursprung auf die Bildmitte setzen
    scale(zoom, -zoom);
    translate(-x, -y);
    this.active = true;                //Setzt den boolean zur bestimmung ob die Matrix aktiv ist auf wahr
  }
  
  void strokeWeight(float w) { //Anpassung der Linien Dicke je nach Zoomfaktor
    g.strokeWeight(w / zoom);
  }

  void leave() { //Verlässt das Bezugssystem der Simulation und man ist wieder beim Klassischen Koordinaten System
    if (!active) return;
    popMatrix();  //Zum gespeicherten Wert vor dem push Matrix zurück kehren
    this.active = false;
  }

  // Führt das `lambda` mit Kameratransformation aus. Anschließend wird der 
  // ursprüngliche Status wiederhergestellt.
  void entered(Runnable lambda) {
    boolean before = this.active;
    this.enter();
    try { lambda.run(); } // lambda.run() könnte eine Exception erzeugen. Try sorgt dafür, dass der Zustant immer zurückgesetzt wird.
    finally { if (!before) this.leave(); }
  }

  void text(String s, float x, float y) { //Definition fürs Texte Schreiben im Fenster
    pushMatrix();
    translate(x, y);
    scale(1, -1);                 // y-Spiegelung für den Text aufheben
    g.textSize(16 / zoom);        // 16 px auf dem Bildschirm
    g.fill(0);                    // Text Farbe auf Schwarz setzen
    g.textAlign(CENTER, BOTTOM);  // Position des Textes festlegen
    g.text(s, 0, 0);              // g.text statt text → keine Rekursion
    popMatrix();
  }

  public void pan(float dx, float dy) { //Funktion zum Camera bewegen
    this.x += dx;
    this.y += dy;
  }

  public void zoom(float d) {     //Eine Funktion um den Zoom zu beeinflussen
    this.zoom += d;
  }

  public void handleDrag() {      //Eine Funktion um das Fenster Bewegbar zu machen
    float dx = mouseX - pmouseX;
    float dy = mouseY - pmouseY;
    pan(-dx / zoom, dy / zoom);
  }

  PGraphics graphics() { return g; }
}
