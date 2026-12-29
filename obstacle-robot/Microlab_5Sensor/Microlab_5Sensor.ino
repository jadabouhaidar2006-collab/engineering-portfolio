// CPEN305 Competition Firmware - 5-Sensor + Servo (Shortened Detection Range)
// Hardware Pinout (Arduino Uno / ATmega328P):
//   L298N Left Motors:   ENA = D5 (PWM), IN1 = D7, IN2 = D8
//   L298N Right Motors:  ENB = D6 (PWM), IN3 = D9, IN4 = D10 (D4 left untouched for H-bridge)
//   Top Center HC-SR04:  TRIG = D12, ECHO = D11 | SG90 Servo: D3
//   Low Front HC-SR04:   TRIG = A0,  ECHO = A1
//   Front-Left HC-SR04:  TRIG = D2,  ECHO = A3  (veer-only right; never triggers stop/scan)
//   Front-Right HC-SR04: TRIG = D13, ECHO = A2  (veer-only left; never triggers stop/scan)
//   Rear HC-SR04:        TRIG = A4,  ECHO = A5  (checked before and during reversing)

#include <Servo.h>

// -------------------- PINS --------------------
const int ENA = 5, IN1 = 7, IN2 = 8;
const int ENB = 6, IN3 = 9, IN4 = 10;
const int TRIG = 12, ECHO = 11;
const int SERVO_PIN = 3;
const int LOW_TRIG = A0, LOW_ECHO = A1;
const int FL_TRIG = 2,   FL_ECHO = A3;   // Front-Left corner sensor (veer-only)
const int FR_TRIG = 13,  FR_ECHO = A2;   // Front-Right corner sensor (veer-only)
const int REAR_TRIG = A4, REAR_ECHO = A5;

// -------------------- TUNING --------------------
const int CRUISE_SPEED = 145;
const int SLOW_SPEED   = 95;
const int TURN_SPEED   = 185;
const int KICK_PWM     = 225;
const int BRAKE_PWM    = 130;
const int LEFT_TRIM    = 0;
const int RIGHT_TRIM   = 0;

// Shortened detection distances for tighter maneuvering
const int SLOW_CM         = 38;
const int STOP_CM         = 22;
const int SIDE_STOP_CM    = 20;
const int VEER_CM         = 28;
const int LOW_STOP_CM     = 19;
const int CORNER_VEER_CM  = 22;  // Front-Left / Front-Right veer threshold (no stop)
const int VEER_MS         = 120;
const int REAR_CLEAR_CM   = 20;  // rear clearance required before reversing
const int REAR_STOP_CM    = 15;  // early emergency stop while reversing
const float MS_PER_DEG    = 4.5;
const int TURN_180_EXTRA  = 110;
const int STOP_PAUSE_MS   = 200;
const int BACK_MS         = 200;

const int N_GLANCE = 4;
const int GLANCE_ANGLES[N_GLANCE] = {90, 75, 90, 105};

const int N_SCAN = 5;
const int SCAN_ANGLES[N_SCAN] = {15, 50, 90, 130, 165};

const int TRAP_COUNT = 3;
const unsigned long TRAP_WINDOW_MS = 8500;

Servo neck;
int currentSpeed = 0;
int glanceIndex = 0;
unsigned long avoidTimes[TRAP_COUNT] = {0};
int avoidSlot = 0;
unsigned long lastAvoidTime = 0;
int lastTurnSign = 0;
bool stoppedByLow = false;

// -------------------- MOTORS --------------------
void setLeft(int speed, bool forward) {
  digitalWrite(IN1, forward ? LOW : HIGH);
  digitalWrite(IN2, forward ? HIGH : LOW);
  analogWrite(ENA, constrain(speed + LEFT_TRIM, 0, 255));
}

void setRight(int speed, bool forward) {
  digitalWrite(IN3, forward ? LOW : HIGH);
  digitalWrite(IN4, forward ? HIGH : LOW);
  analogWrite(ENB, constrain(speed + RIGHT_TRIM, 0, 255));
}

void drive(int speed, bool forward) {
  setLeft(speed, forward);
  setRight(speed, forward);
  currentSpeed = speed;
}

void rampForward(int target) {
  if (target <= currentSpeed) {
    drive(target, true);
    return;
  }
  for (int s = currentSpeed; s < target; s += 15) {
    drive(s, true);
    delay(4);
  }
  drive(target, true);
}

void brake() {
  digitalWrite(IN1, HIGH); digitalWrite(IN2, HIGH);
  digitalWrite(IN3, HIGH); digitalWrite(IN4, HIGH);
  analogWrite(ENA, BRAKE_PWM); analogWrite(ENB, BRAKE_PWM);
  delay(130);
  analogWrite(ENA, 0); analogWrite(ENB, 0);
  digitalWrite(IN1, LOW); digitalWrite(IN2, LOW);
  digitalWrite(IN3, LOW); digitalWrite(IN4, LOW);
  currentSpeed = 0;
}

// -------------------- SENSORS --------------------
long pingOnceCm(int trig, int echo) {
  // Wait up to 3 ms for any lingering acoustic echo to finish before declaring stuck HIGH
  unsigned long waitStart = micros();
  while (digitalRead(echo) == HIGH) {
    if (micros() - waitStart > 3000) {
      return 0;
    }
  }

  digitalWrite(trig, LOW);
  delayMicroseconds(2);
  digitalWrite(trig, HIGH);
  delayMicroseconds(10);
  digitalWrite(trig, LOW);

  long us = pulseIn(echo, HIGH, 12000);
  if (us == 0) return 400; // no echo received within timeout window

  long cm = us / 58;
  // Treat ultra-short (<58 us) echo pulses conservatively as 0 cm (obstacle)
  if (cm == 0) return 0;
  return cm;
}

long median3(long a, long b, long c) {
  if ((a <= b && b <= c) || (c <= b && b <= a)) return b;
  if ((b <= a && a <= c) || (c <= a && a <= b)) return a;
  return c;
}

long readDistanceCm() {
  long a = pingOnceCm(TRIG, ECHO);
  delay(25);
  long b = pingOnceCm(TRIG, ECHO);
  delay(25);
  long c = pingOnceCm(TRIG, ECHO);
  return median3(a, b, c);
}

long lookAt(int angle) {
  neck.write(angle);
  delay(230);
  return readDistanceCm();
}

int findBestDirection(bool lowTriggered) {
  long dist[N_SCAN];
  for (int i = 0; i < N_SCAN; i++) {
    dist[i] = lookAt(SCAN_ANGLES[i]);
  }
  neck.write(90);
  delay(180);

  if (dist[1] < 26 && dist[2] < 26 && dist[3] < 26) {
    return 999;
  }

  long bestScore = -1;
  int bestAngle = 90;
  bool recentStop = (lastAvoidTime != 0) && ((millis() - lastAvoidTime) < 3500);

  for (int i = 0; i < N_SCAN; i++) {
    if (dist[i] < STOP_CM) continue;
    if (i == 0 && dist[1] < STOP_CM) continue;
    if (i == 4 && dist[3] < STOP_CM) continue;

    long leftNeighbor  = (i < N_SCAN - 1) ? min(dist[i + 1], 120L) : min(dist[i], 120L);
    long rightNeighbor = (i > 0)          ? min(dist[i - 1], 120L) : min(dist[i], 120L);
    long score = min(dist[i], 150L) * 2 + (leftNeighbor + rightNeighbor) / 2;

    if (SCAN_ANGLES[i] == 50 || SCAN_ANGLES[i] == 130) score += 20;

    int turnDir = (SCAN_ANGLES[i] > 90) ? 1 : ((SCAN_ANGLES[i] < 90) ? -1 : 0);
    if (recentStop && lastTurnSign != 0 && turnDir == -lastTurnSign) {
      score -= 70;
    }

    if (score > bestScore) {
      bestScore = score;
      bestAngle = SCAN_ANGLES[i];
    }
  }

  if (bestScore < 0) return 999;

  if (lowTriggered && bestAngle == 90) {
    if (recentStop && lastTurnSign != 0) return lastTurnSign * 65;
    return (dist[3] >= dist[1]) ? 65 : -65;
  }

  return bestAngle - 90;
}

// -------------------- REAR SENSOR & MOVEMENT --------------------
bool rearIsClear() {
  delay(25);
  long r1 = pingOnceCm(REAR_TRIG, REAR_ECHO);
  delay(25);
  long r2 = pingOnceCm(REAR_TRIG, REAR_ECHO);
  delay(25);
  long r3 = pingOnceCm(REAR_TRIG, REAR_ECHO);

  // Conservative fail-closed check: all 3 pings must exceed REAR_CLEAR_CM (20 cm)
  if (r1 < REAR_CLEAR_CM || r2 < REAR_CLEAR_CM || r3 < REAR_CLEAR_CM) {
    return false;
  }

  return true;
}

bool reverseShort() {
  if (!rearIsClear()) return false;

  drive(CRUISE_SPEED, false);
  unsigned long start = millis();
  bool completed = true;

  while (millis() - start < BACK_MS) {
    long r = pingOnceCm(REAR_TRIG, REAR_ECHO);
    if (r < REAR_STOP_CM) {
      completed = false;
      break;
    }
    delay(15);
  }

  brake();
  return completed;
}

void spin(int angle) {
  if (angle == 0) return;
  bool left = angle > 0;
  int mag = abs(angle);
  if (mag < 160) lastTurnSign = left ? 1 : -1;

  setLeft(KICK_PWM, !left);
  setRight(KICK_PWM, left);
  delay(35);

  setLeft(TURN_SPEED, !left);
  setRight(TURN_SPEED, left);
  unsigned long totalMs = (unsigned long)(mag * MS_PER_DEG);
  if (mag >= 160) totalMs += TURN_180_EXTRA;
  if (totalMs > 35) delay(totalMs - 35);
  brake();
}

// -------------------- BEHAVIOUR --------------------
bool inCornerTrap() {
  unsigned long now = millis();
  avoidTimes[avoidSlot] = now;
  avoidSlot = (avoidSlot + 1) % TRAP_COUNT;
  for (int i = 0; i < TRAP_COUNT; i++) {
    if (avoidTimes[i] == 0 || now - avoidTimes[i] > TRAP_WINDOW_MS) return false;
  }
  return true;
}

void veerAway(int glanceAngle) {
  // glanceAngle < 90 -> obstacle on RIGHT -> pivot LEFT
  // glanceAngle > 90 -> obstacle on LEFT  -> pivot RIGHT
  bool obstacleOnRight = glanceAngle < 90;
  int outer = SLOW_SPEED + 25;
  int inner = 0;
  setLeft(obstacleOnRight ? inner : outer, true);
  setRight(obstacleOnRight ? outer : inner, true);
  currentSpeed = outer;
  delay(VEER_MS);
}

void stopCar() {
  brake();
  delay(STOP_PAUSE_MS);
}

void avoidObstacle() {
  stopCar();

  // Capture and immediately reset the low-sensor trigger flag
  bool lowTriggered = stoppedByLow;
  stoppedByLow = false;

  if (inCornerTrap()) {
    int dir180 = (lastTurnSign >= 0) ? 1 : -1;
    reverseShort();
    spin(dir180 * 180);
    for (int i = 0; i < TRAP_COUNT; i++) avoidTimes[i] = 0;
    lastAvoidTime = millis();
    lastTurnSign = 0;
    neck.write(90);
    delay(150);
    return;
  }

  int turn = findBestDirection(lowTriggered);
  reverseShort();
  int recoveryDir = (lastTurnSign >= 0) ? 1 : -1;

  if (turn == 999) {
    spin(recoveryDir * 180);
    lastTurnSign = 0;
  } else {
    // Prevent a 0-deg no-op stall after stopping; force at least 50 deg away
    if (turn == 0) {
      turn = recoveryDir * 50;
    }
    recoveryDir = (turn >= 0) ? 1 : -1;
    spin(turn);
  }

  // Post-turn check on front sensors before moving forward
  neck.write(90);
  delay(150);
  long frontNow = pingOnceCm(TRIG, ECHO);
  delay(25);
  long lowNow = pingOnceCm(LOW_TRIG, LOW_ECHO);
  if (frontNow < STOP_CM || lowNow < LOW_STOP_CM) {
    spin(recoveryDir * 55);
    neck.write(90);
    delay(120);
  }

  lastAvoidTime = millis();
}

// -------------------- SETUP & LOOP --------------------
void setup() {
  pinMode(ENA, OUTPUT); pinMode(IN1, OUTPUT); pinMode(IN2, OUTPUT);
  pinMode(ENB, OUTPUT); pinMode(IN3, OUTPUT); pinMode(IN4, OUTPUT);

  pinMode(TRIG, OUTPUT);      pinMode(ECHO, INPUT);
  pinMode(LOW_TRIG, OUTPUT);  pinMode(LOW_ECHO, INPUT);
  pinMode(FL_TRIG, OUTPUT);   pinMode(FL_ECHO, INPUT);
  pinMode(FR_TRIG, OUTPUT);   pinMode(FR_ECHO, INPUT);
  pinMode(REAR_TRIG, OUTPUT); pinMode(REAR_ECHO, INPUT);

  neck.attach(SERVO_PIN);
  neck.write(90);

  Serial.begin(115200);
  drive(0, true);
  delay(1500);
}

void loop() {
  int angle = GLANCE_ANGLES[glanceIndex];

  // Sequential polling with 25 ms spacing to prevent acoustic crosstalk
  long d = pingOnceCm(TRIG, ECHO);
  delay(25);
  long low = pingOnceCm(LOW_TRIG, LOW_ECHO);
  delay(25);
  long fl = pingOnceCm(FL_TRIG, FL_ECHO);
  delay(25);
  long fr = pingOnceCm(FR_TRIG, FR_ECHO);

  bool straight = (angle == 90);
  int stopAt = straight ? STOP_CM : SIDE_STOP_CM;

  // 1. Emergency stop & scan ONLY from Top Center or Low Front sensors
  if (d < stopAt || low < LOW_STOP_CM) {
    stoppedByLow = (low < LOW_STOP_CM && d >= stopAt);
    avoidObstacle();
    glanceIndex = 0;
    neck.write(90);
    delay(80);
    return;
  }

  // 2. Veer-only reaction from Front-Left & Front-Right corner sensors (no stop/scan)
  if (fl < CORNER_VEER_CM && fr >= CORNER_VEER_CM) {
    veerAway(120); // obstacle on Front-Left -> veer Right
    glanceIndex = 0;
    neck.write(90);
    delay(65);
    return;
  } else if (fr < CORNER_VEER_CM && fl >= CORNER_VEER_CM) {
    veerAway(60);  // obstacle on Front-Right -> veer Left
    glanceIndex = 0;
    neck.write(90);
    delay(65);
    return;
  } else if (!straight && d < VEER_CM) {
    veerAway(angle);
    glanceIndex = 0;
    neck.write(90);
    delay(65);
    return;
  }

  // 3. Speed modulation from Top Center & Low Front sensors
  if (d < SLOW_CM || low < SLOW_CM) {
    rampForward(SLOW_SPEED);
  } else {
    rampForward(CRUISE_SPEED);
  }

  glanceIndex = (glanceIndex + 1) % N_GLANCE;
  neck.write(GLANCE_ANGLES[glanceIndex]);
  delay(65);
}
