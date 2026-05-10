const int MOTOR_PIN = D2;

void setup() {
  pinMode(LED_BUILTIN, OUTPUT);
  pinMode(MOTOR_PIN, OUTPUT);
  analogWrite(MOTOR_PIN, 0);
  digitalWrite(LED_BUILTIN, LED_BUILTIN_INACTIVE);
}

void loop() {
  analogWrite(MOTOR_PIN, 255);
  digitalWrite(LED_BUILTIN, LED_BUILTIN_ACTIVE);
  delay(2000);

  analogWrite(MOTOR_PIN, 0);
  digitalWrite(LED_BUILTIN, LED_BUILTIN_INACTIVE);
  delay(1000);
}
