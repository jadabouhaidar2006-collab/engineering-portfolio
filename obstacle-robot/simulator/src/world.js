// Test arenas (units: cm, y grows downward like the canvas).
// Obstacles: {t:'rect', x, y, w, h} axis-aligned, or {t:'circle', x, y, r}.

function walls(W, H, th = 4) {
  return [
    { t: 'rect', x: 0, y: 0, w: W, h: th },
    { t: 'rect', x: 0, y: H - th, w: W, h: th },
    { t: 'rect', x: 0, y: 0, w: th, h: H },
    { t: 'rect', x: W - th, y: 0, w: th, h: H },
  ];
}

function chairLegs(x, y, size = 40, r = 1.5) {
  return [
    { t: 'circle', x, y, r }, { t: 'circle', x: x + size, y, r },
    { t: 'circle', x, y: y + size, r }, { t: 'circle', x: x + size, y: y + size, r },
  ];
}

export const WORLDS = {
  room: {
    name: 'Room with furniture',
    W: 400, H: 300,
    start: { x: 60, y: 150, th: 0 },
    obstacles: [
      ...walls(400, 300),
      { t: 'rect', x: 170, y: 110, w: 60, h: 40 },     // box
      ...chairLegs(290, 60),                           // chair: 4 thin legs
      { t: 'rect', x: 270, y: 210, w: 80, h: 30 },     // low cabinet
      { t: 'circle', x: 120, y: 240, r: 12 },          // bin
    ],
  },
  corner: {
    name: 'Dead-end corner trap',
    W: 400, H: 300,
    start: { x: 60, y: 150, th: 0 },
    obstacles: [
      ...walls(400, 300),
      { t: 'rect', x: 200, y: 100, w: 120, h: 6 },     // U-shaped pocket opening toward the car
      { t: 'rect', x: 200, y: 194, w: 120, h: 6 },
      { t: 'rect', x: 314, y: 100, w: 6, h: 100 },
    ],
  },
  corridor: {
    name: 'Zig-zag corridor',
    W: 400, H: 300,
    start: { x: 40, y: 40, th: 0 },
    obstacles: [
      ...walls(400, 300),
      { t: 'rect', x: 0, y: 90, w: 300, h: 6 },
      { t: 'rect', x: 100, y: 190, w: 300, h: 6 },
    ],
  },
  legs: {
    name: 'Forest of chair legs',
    W: 400, H: 300,
    start: { x: 40, y: 150, th: 0 },
    obstacles: [
      ...walls(400, 300),
      ...chairLegs(110, 70), ...chairLegs(110, 190),
      ...chairLegs(200, 125), ...chairLegs(290, 60), ...chairLegs(300, 200),
    ],
  },
};
