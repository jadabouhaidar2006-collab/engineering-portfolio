// Rotary encoder pins
const int encoderCLK = 2;
const int encoderDT  = 3;

// Actuator A (Motor A) pins
const int in1 = 22;
const int in2 = 23;

// Actuator B (Motor B) pins
const int in3 = 24;
const int in4 = 25;

// Track direction: 1 = extend, -1 = retract, 0 = stop
volatile int direction = 0;
volatile int lastCLK;

void setup() {
  // Encoder setup
  pinMode(encoderCLK, INPUT);
  pinMode(encoderDT, INPUT);
  lastCLK = digitalRead(encoderCLK);
  attachInterrupt(digitalPinToInterrupt(encoderCLK), updateEncoder, CHANGE);

  // Motor output pins
  pinMode(in1, OUTPUT);
  pinMode(in2, OUTPUT);
  pinMode(in3, OUTPUT);
  pinMode(in4, OUTPUT);
}

void loop() {
  if (direction == 1) {
    // Extend both actuators
    digitalWrite(in1, HIGH);
    digitalWrite(in2, LOW);
    digitalWrite(in3, LOW);
    digitalWrite(in4, HIGH);
  }
  else if (direction == -1) {
    // Retract both actuators
    digitalWrite(in1, LOW);
    digitalWrite(in2, HIGH);
    digitalWrite(in3, HIGH);
    digitalWrite(in4, LOW);
  }
  else {
    // Stop both actuators
    digitalWrite(in1, LOW);
    digitalWrite(in2, LOW);
    digitalWrite(in3, LOW);
    digitalWrite(in4, LOW);
  }

  delay(10);  // Prevent rapid switching
}

void updateEncoder() {
  int currentCLK = digitalRead(encoderCLK);
  int currentDT = digitalRead(encoderDT);

  if (currentCLK != lastCLK) {
    if (currentDT != currentCLK) {
      direction = 1;   // Clockwise: Extend
    } else {
      direction = -1;  // Counter-clockwise: Retract
    }
  }

  lastCLK = currentCLK;
}