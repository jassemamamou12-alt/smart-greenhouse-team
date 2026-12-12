#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <Wire.h>
#include <BH1750.h>
#include <DHT.h>
#include <ESP32Servo.h>
#include <ArduinoJson.h>

// ==========================================
// 1. CONFIGURATION WIFI  ← MODIFIEZ ICI
// ==========================================

// NOMS DU RESEAU : l'ESP32 essaie chacune des variantes ci-dessous jusqu'a reussir
const char* WIFI_SSIDS[] = { "Nouri", "Nouri " };  // sans espace, puis avec espace final
const char* WIFI_PASSWORD = "anwer0090";      // ← MOT DE PASSE du réseau
const int NB_WIFI_SSIDS = 2;

// ==========================================
// 2. CONFIGURATION API RENDER
// ==========================================

const char* API_URL =
"https://smart-greenhouse-api-em2b.onrender.com/api/measurements";

const char* API_BASE =
"https://smart-greenhouse-api-em2b.onrender.com/api";

const char* DEVICE_TOKEN =
"seed-token-serre-nord-2026-smart-greenhouse-dev-0001";

const int DEVICE_ID = 1;   // serre-nord (doit correspondre au jeton)

// ==========================================
// 3. CONFIGURATION DES CAPTEURS
// ==========================================

// DHT22
#define DHTPIN 4
#define DHTTYPE DHT22

// Capteur humidite du sol
#define SOIL_PIN 34

// Calibration du capteur de sol
const int SOIL_DRY = 4095;
const int SOIL_WET = 1400;

// Objets capteurs
DHT dht(DHTPIN, DHTTYPE);
BH1750 lightMeter;

// ==========================================
// 4. CONFIGURATION DES ACTIONNEURS (NOUVEAU)
// ==========================================
//
//  SERVO-MOTEUR (robinet d'arrosage)  →  GPIO 13
//     - Fil SIGNAL (orange/jaune)  →  GPIO13
//     - Fil VCC   (rouge)          →  5V (alim externe conseillee)
//     - Fil GND   (marron/noir)    →  GND ESP32  (SOL COMMUN OBLIGATOIRE)
//     - Condensateur 470uF entre 5V et GND conseille (anti-bruit servo)
//
//  LED HORTICOLE  →  GPIO 26
//     - Petite LED (test)  : GPIO26 → resistance 220Ω → LED → GND
//     - LED puissante/bandeau 12V : MOSFET IRLZ44N (ou module relais 5V)
//         Gate ← GPIO26 (+ resistance 100Ω, + pull-down 10k Gate→GND)
//         Drain → LED-   Source → GND commun   LED+ → +12V
//
// ==========================================

#define SERVO_PIN 13        // Broche signal du servo-moteur
#define LED_PIN 26          // Broche de commande de l'eclairage horticole

const int SERVO_FERME = 0;      // Position "robinet ferme"
const int SERVO_OUVERT = 180;   // Position "robinet ouvert" (le servo tourne pour ouvrir)

Servo servoRobinet;
bool arrosageEnCours = false;
unsigned long finArrosage = 0;  // timestamp fermeture auto (0 = aucune limite)

// ==========================================
// 5. INTERVALLES D'ENVOI / DE POLLING
// ==========================================

unsigned long lastSend = 0;

const unsigned long INTERVAL_MS = 12000;

unsigned long lastCommande = 0;

const unsigned long INTERVAL_COMMANDES_MS = 5000;  // interrogation des commandes toutes les 5 s

// ==========================================
// 6. CONNEXION WIFI
// ==========================================

void connectWiFi() {

  if (WiFi.status() == WL_CONNECTED) {
    return;
  }

  WiFi.mode(WIFI_STA);

  // Scan initial : quels reseaux voit l'ESP32 ?
  int n = WiFi.scanNetworks();
  Serial.println();
  Serial.print("[SCAN] ");
  Serial.print(n);
  Serial.println(" reseau(x) visible(s) par l'ESP32 :");
  for (int i = 0; i < n && i < 15; i++) {
    Serial.print("   SSID=[");
    Serial.print(WiFi.SSID(i));
    Serial.print("] RSSI=");
    Serial.print(WiFi.RSSI(i));
    Serial.print(" sec=");
    Serial.println(WiFi.encryptionType(i));
    // sec: 0=OPEN 1=WEP 2=TKIP(WPA) 3=CCMP(WPA2) 4=WEP 5=TKIP 6=CCMP 7=WPA2+SAE
  }
  WiFi.scanDelete();

  // Essai de chaque variante de SSID (20 s max par variante)
  for (int v = 0; v < NB_WIFI_SSIDS; v++) {

    Serial.print("[WIFI] Tentative SSID variante ");
    Serial.print(v + 1);
    Serial.print(" : [");
    Serial.print(WIFI_SSIDS[v]);
    Serial.println("]");

    WiFi.begin(WIFI_SSIDS[v], WIFI_PASSWORD);

    unsigned long debut = millis();
    while (WiFi.status() != WL_CONNECTED && millis() - debut < 20000) {
      delay(500);
      Serial.print(".");
    }

    if (WiFi.status() == WL_CONNECTED) {
      Serial.println();
      Serial.println("[OK] Wi-Fi connecte !");
      Serial.print("[WIFI] Adresse IP : ");
      Serial.println(WiFi.localIP());
      return;
    }

    Serial.println();
    Serial.print("[ERR] Echec variante, WiFi.status() = ");
    Serial.println(WiFi.status());
    // 0=IDLE 1=NO_SSID_AVAIL 2=SCAN_DONE 3=CONNECTED
    // 4=CONNECT_FAILED (mdp/securite) 5=CONNECTION_LOST 6=DISCONNECTED
    WiFi.disconnect(true);
    delay(500);
  }

  Serial.println("[ERR] Toutes les variantes ont echoue.");
}

// ==========================================
// 7. INITIALISATION
// ==========================================

void setup() {

  Serial.begin(115200);

  delay(1000);

  Serial.println();
  Serial.println("================================");
  Serial.println("     SMART GREENHOUSE ESP32");
  Serial.println("================================");

  // Initialisation DHT22
  dht.begin();

  Serial.println("[OK] DHT22 initialise.");

  // Initialisation I2C
  Wire.begin(21, 22);

  // Initialisation BH1750
  if (lightMeter.begin(BH1750::CONTINUOUS_HIGH_RES_MODE)) {

    Serial.println("[OK] BH1750 initialise.");

  } else {

    Serial.println("[ERR] BH1750 non detecte !");
  }

  // Resolution ADC 12 bits
  analogReadResolution(12);

  // --- ACTIONNEURS (NOUVEAU) ---
  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, LOW);              // LED eteinte au demarrage

  servoRobinet.attach(SERVO_PIN, 500, 2400);  // impulsion 500-2400 us (SG90/MG996R)
  servoRobinet.write(SERVO_FERME);            // robinet ferme au demarrage

  Serial.println("[OK] Servo (GPIO13) + LED horticole (GPIO26) initialises.");

  // Connexion Wi-Fi
  connectWiFi();

  Serial.println();
  Serial.println("[SYSTEME] Initialisation terminee.");
}

// ==========================================
// 8. LECTURE DES CAPTEURS
// ==========================================

void readSensors(
  float &temperature,
  float &airHumidity,
  float &lux,
  float &lightPct,
  float &soilMoisture
) {

  // Lecture temperature
  temperature = dht.readTemperature();

  // Lecture humidite air
  airHumidity = dht.readHumidity();

  // Lecture luminosite
  lux = lightMeter.readLightLevel();

  // Conversion luminosite en pourcentage
  lightPct = constrain(
    (lux / 1000.0) * 100.0,
    0.0,
    100.0
  );

  // Lecture humidite sol
  int rawSoil = analogRead(SOIL_PIN);

  soilMoisture = map(
    rawSoil,
    SOIL_DRY,
    SOIL_WET,
    0,
    100
  );

  soilMoisture = constrain(
    soilMoisture,
    0.0,
    100.0
  );
}

// ==========================================
// 9. AFFICHAGE MONITEUR SERIE
// ==========================================

void displayMeasurements(
  float temperature,
  float airHumidity,
  float lux,
  float lightPct,
  float soilMoisture
) {

  Serial.println();
  Serial.println("========== MESURES ==========");

  Serial.print("Temperature : ");
  Serial.print(temperature);
  Serial.println(" C");

  Serial.print("Humidite air : ");
  Serial.print(airHumidity);
  Serial.println(" %");

  Serial.print("Luminosite : ");
  Serial.print(lux);
  Serial.println(" lux");

  Serial.print("Luminosite (%) : ");
  Serial.print(lightPct);
  Serial.println(" %");

  Serial.print("Humidite sol : ");
  Serial.print(soilMoisture);
  Serial.println(" %");

  Serial.println("=============================");
}

// ==========================================
// 10. CONSTRUCTION JSON
// ==========================================

String createJSON(
  float temperature,
  float airHumidity,
  float lightPct,
  float soilMoisture
) {

  String payload = "{\"readings\":[";

  payload += "{\"sensor\":\"temperature\",\"value\":";
  payload += String(temperature, 1);
  payload += "},";

  payload += "{\"sensor\":\"air_humidity\",\"value\":";
  payload += String(airHumidity, 1);
  payload += "},";

  payload += "{\"sensor\":\"light\",\"value\":";
  payload += String(lightPct, 1);
  payload += "},";

  payload += "{\"sensor\":\"soil_moisture\",\"value\":";
  payload += String(soilMoisture, 1);
  payload += "}";

  payload += "]}";

  return payload;
}

// ==========================================
// 11. ENVOI DES DONNEES VERS API
// ==========================================

void sendMeasurements(String payload) {

  if (WiFi.status() != WL_CONNECTED) {

    Serial.println("[ERR] Wi-Fi deconnecte !");
    return;
  }

  WiFiClientSecure client;

  // Prototype uniquement : desactive la verification SSL
  client.setInsecure();

  HTTPClient http;

  http.setTimeout(15000);

  Serial.println();
  Serial.println("[API] Connexion a Render...");

  if (!http.begin(client, API_URL)) {

    Serial.println("[ERR] Impossible de demarrer HTTPS.");
    return;
  }

  // Headers HTTP
  http.addHeader(
    "Content-Type",
    "application/json"
  );

  http.addHeader(
    "X-Device-Token",
    DEVICE_TOKEN
  );

  // Envoi POST
  Serial.println("[API] Envoi des mesures...");

  int httpCode = http.POST(payload);

  // Lecture reponse serveur
  String response = http.getString();

  Serial.print("[HTTP] Code : ");
  Serial.println(httpCode);

  Serial.print("[HTTP] Reponse : ");
  Serial.println(response);

  if (httpCode >= 200 && httpCode < 300) {

    Serial.println("[OK] Mesures envoyees avec succes !");

  } else {

    Serial.println("[ERR] Echec de l'envoi des mesures.");
  }

  http.end();
}

// ==========================================
// 12. ACTIONNEURS : SERVO + LED  (NOUVEAU)
// ==========================================

void fermerRobinet() {

  servoRobinet.write(SERVO_FERME);
  arrosageEnCours = false;
  finArrosage = 0;
}

// Accuse d'execution a l'API : PATCH /api/commands/{id}
void envoyerStatut(long id, const char* statut) {

  if (WiFi.status() != WL_CONNECTED) return;

  WiFiClientSecure client;
  client.setInsecure();

  HTTPClient http;
  http.setTimeout(10000);

  String url = String(API_BASE) + "/commands/" + String(id);

  if (!http.begin(client, url)) return;

  // API Platform exige application/merge-patch+json pour PATCH (sinon HTTP 415)
  http.addHeader("Content-Type", "application/merge-patch+json");
  http.addHeader("X-Device-Token", DEVICE_TOKEN);

  String corps = String("{\"status\":\"") + statut + "\"}";

  int code = http.PATCH(corps);

  Serial.print("[API] Accuse commande #");
  Serial.print(id);
  Serial.print(" -> HTTP ");
  Serial.println(code);

  http.end();
}

// Execution d'une commande recue de l'application
void executerCommande(long id, const char* actuator, const char* action, int duree) {

  bool on = (strcmp(action, "on") == 0);
  bool geree = true;

  if (strcmp(actuator, "pump") == 0 || strcmp(actuator, "servo") == 0) {

    if (on) {

      servoRobinet.write(SERVO_OUVERT);
      arrosageEnCours = true;
      finArrosage = (duree > 0) ? millis() + (unsigned long)duree * 1000UL : 0;

      Serial.print("[SERVO] Robinet OUVERT (GPIO13)");
      if (duree > 0) {
        Serial.print(" - fermeture auto dans ");
        Serial.print(duree);
        Serial.print(" s");
      }
      Serial.println();

    } else {

      fermerRobinet();
      Serial.println("[SERVO] Robinet FERME (GPIO13) - arrosage stoppe");
    }

  } else if (strcmp(actuator, "led") == 0) {

    digitalWrite(LED_PIN, on ? HIGH : LOW);
    Serial.println(on ? "[LED] Eclairage horticole ON (GPIO26)"
                      : "[LED] Eclairage horticole OFF (GPIO26)");

  } else {

    geree = false;
    Serial.print("[WARN] Actuator non gere : ");
    Serial.println(actuator);
  }

  envoyerStatut(id, geree ? "executed" : "failed");
}

// Interrogation de l'API : GET /api/devices/{id}/commands?status=pending
void verifierCommandes() {

  if (WiFi.status() != WL_CONNECTED) return;
  if (millis() - lastCommande < INTERVAL_COMMANDES_MS) return;

  lastCommande = millis();

  WiFiClientSecure client;
  client.setInsecure();

  HTTPClient http;
  http.setTimeout(10000);

  String url = String(API_BASE) + "/devices/" + String(DEVICE_ID)
             + "/commands?status=pending";

  if (!http.begin(client, url)) return;

  http.addHeader("X-Device-Token", DEVICE_TOKEN);

  int code = http.GET();

  if (code == 200) {

    String corps = http.getString();

    JsonDocument doc;
    DeserializationError err = deserializeJson(doc, corps);

    if (!err) {

      for (JsonObject cmd : doc.as<JsonArray>()) {

        long id = cmd["id"] | 0L;
        const char* actuator = cmd["actuator"] | "";
        const char* action = cmd["action"] | "";
        int duree = cmd["durationSeconds"] | 0;

        if (id > 0) {

          Serial.print("[CMD] Recue #");
          Serial.print(id);
          Serial.print(" : ");
          Serial.print(actuator);
          Serial.print(" ");
          Serial.print(action);
          if (duree > 0) {
            Serial.print(" (");
            Serial.print(duree);
            Serial.print(" s)");
          }
          Serial.println();

          executerCommande(id, actuator, action, duree);
        }
      }

    } else {

      Serial.println("[ERR] JSON des commandes invalide.");
    }

  } else if (code > 0) {

    Serial.print("[API] GET commandes -> HTTP ");
    Serial.println(code);
  }

  http.end();
}

// ==========================================
// 13. BOUCLE PRINCIPALE
// ==========================================

void loop() {

  connectWiFi();

  // Fermeture automatique si la duree d'arrosage est ecoulee
  if (arrosageEnCours && finArrosage > 0 && millis() >= finArrosage) {

    fermerRobinet();
    Serial.println("[SERVO] Duree ecoulee -> robinet FERME (auto)");
  }

  // Nouveau : recuperation des commandes envoyees par l'application
  verifierCommandes();

  if (millis() - lastSend >= INTERVAL_MS) {

    lastSend = millis();

    float temperature;
    float airHumidity;
    float lux;
    float lightPct;
    float soilMoisture;

    // Lecture capteurs
    readSensors(
      temperature,
      airHumidity,
      lux,
      lightPct,
      soilMoisture
    );

    // Verification DHT22
    if (isnan(temperature) || isnan(airHumidity)) {

      Serial.println("[ERR] Lecture DHT22 echouee.");

      return;
    }

    // Verification BH1750
    if (lux < 0) {

      Serial.println("[ERR] Lecture BH1750 echouee.");

      return;
    }

    // Affichage des mesures
    displayMeasurements(
      temperature,
      airHumidity,
      lux,
      lightPct,
      soilMoisture
    );

    // Construction JSON
    String payload = createJSON(
      temperature,
      airHumidity,
      lightPct,
      soilMoisture
    );

    Serial.println("[JSON] Donnees preparees :");
    Serial.println(payload);

    // Envoi vers Render
    sendMeasurements(payload);

    Serial.println();
    Serial.println("[SYSTEME] Prochaine lecture dans 12 secondes.");
  }
}
