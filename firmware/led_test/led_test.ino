void setup() {
  pinMode(LED_BUILTIN, OUTPUT);
  digitalWrite(LED_BUILTIN, HIGH); // 消灯
}

void loop() {
  digitalWrite(LED_BUILTIN, LOW);  // 点灯（active LOW）
  delay(1000);
  digitalWrite(LED_BUILTIN, HIGH); // 消灯
  delay(1000);
}
