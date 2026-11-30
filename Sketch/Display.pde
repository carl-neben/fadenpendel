final float BOUNDING_BOX_GAP = 4.0;

class Display {
    int strokeBody = color(0);
    int fillBody = color(0.9 * 255);
    int strokeSpring = color(0);
    int fillSpring = color(255);

    void draw(Camera cam) {
        cam.enter();

        for (Spring s : env.getSprings()) {
            s.draw(cam);
        }

        forceOverlay.elements.clear();
        velocityOverlay.elements.clear();
        inspectorArrowOverlay.elements.clear();
        accelerationOverlay.elements.clear();

        for (Body b : env.getBodies()) {
            fill(fillBody);
            stroke(strokeBody);
            cam.strokeWeight(1);
            b.draw(cam);

            if (b.fixed) continue;
            PVector resulting = new PVector(0, 0);
            for (Force f : b.lastForces) {
                forceOverlay.elements.add(new Arrow(b.position, PVector.mult(f.vector, FORCE_SCALE), f.stroke, f.label));
                resulting.add(f.vector);
            }
            if ((b == selected || b.velocity.mag() >= 1e-2) && btnEditor.state) {
                Arrow arrow = new Arrow(b.position, b.velocity, THEME_VELOCITY, "\\vec v_0");
                arrow.onChange = updated -> {
                    if (updated.mag() <= b.radius) {
                        b.velocity = new PVector(0, 0);
                    } else {
                        b.velocity = PVector.sub(
                            cam.closestGridPoint(PVector.add(b.position, updated)),
                            b.position
                        );
                    }
                };
                inspectorArrowOverlay.elements.add(arrow);
            } else if (round(b.velocity.mag() * 10) / 10.0 != 0.0) {
                Arrow arrow = new Arrow(b.position, b.velocity, THEME_VELOCITY, "\\vec v");
                velocityOverlay.elements.add(arrow);
            }
            PVector acceleration = PVector.div(resulting, b.mass);
            if (round(acceleration.mag() * 10) / 10.0 != 0.0) accelerationOverlay.elements.add(new Arrow(b.position, PVector.mult(acceleration, ACCELERATION_SCALE), THEME_ACCELERATION, "\\vec a"));
        }

        if (selected != null) selected.drawBounding(cam, cam.screenToWorld(BOUNDING_BOX_GAP));
        
        cam.leave();

        fill(0, 0, 0);
        textSize(12.5);
        textAlign(LEFT, BASELINE);
        text("[Space] to pause", 30, height - 30);
        text("[Enter] to step", 30, height - 45);
        text("[1-9] scenario", 30, height - 60);

        textAlign(LEFT, BASELINE);
        ArrayList<Body> bodies = env.getBodies();
        int k = 1;
        for (int i = 0; i < bodies.size(); i++) {
            Body b1 = bodies.get(i);
        
            if (b1.fixed == false){
                text("Ekin Body " + k + "= " + round(b1.ekin * 100.0)/100.0 + "J", width - 120, height - (15 + i*15));
                text("Epot Body " + k + "= " + round(b1.epot * 100.0)/100.0 + "J", width - 240, height - (15 + i*15));
                text("Espan Body " + k + "= " + round(b1.espann * 100.0)/100.0 + "J", width - 360, height - (15 + i*15));
                text("Eges Body " + k + "= " + round((b1.ekin + b1.epot + b1.espann) * 100.0)/100.0 + "J", width - 480, height - (15 + i*15));
                
                k++;
                //System.out.println(b1.ekin + b1.epot+ b1.espann);
           }
        }
    }
}