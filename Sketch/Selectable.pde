// Differenziert zwischen auswähllbaren und nicht auswählbaren Klassen
// z.b sind Body und Spring auswählbar, das UI aber nicht

interface Selectable {
    void drawBounding(Camera camera, float gap);
    PVector attach();
}