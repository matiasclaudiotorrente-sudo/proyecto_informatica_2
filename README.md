#include <LiquidCrystal.h>


const bool BUZZER_PASIVO = true;

// Frecuencias musicales (Hz)
const int NOTA_C4  = 262;
const int NOTA_D4  = 294;
const int NOTA_E4  = 330;
const int NOTA_F4  = 349;
const int NOTA_G4  = 392;
const int NOTA_A4  = 440;
const int NOTA_B4  = 494;
const int NOTA_C5  = 523;
const int NOTA_D5  = 587;
const int NOTA_E5  = 659;
const int NOTA_F5  = 698;
const int NOTA_G5  = 784;

const int PIN_BOTON_0 = 2;
const int PIN_BOTON_1 = 3;
const int PIN_BOTON_2 = 4;
const int PIN_BOTON_3 = 5;
const int PIN_LED_GOLPE = 8;
const int PIN_BUZZER = 9;

// Melodia de "Feliz Cumpleanos"
const int melodiaCumple[] = {
  NOTA_G4, NOTA_G4, NOTA_A4, NOTA_G4, NOTA_C5, NOTA_B4,
  NOTA_G4, NOTA_G4, NOTA_A4, NOTA_G4, NOTA_D5, NOTA_C5,
  NOTA_G4, NOTA_G4, NOTA_G5, NOTA_E5, NOTA_C5, NOTA_B4, NOTA_A4,
  NOTA_F5, NOTA_F5, NOTA_E5, NOTA_C5, NOTA_D5, NOTA_C5
};

const int duracionCumple[] = {
  200, 200, 350, 350, 350, 500,
  200, 200, 350, 350, 350, 500,
  200, 200, 350, 350, 350, 350, 500,
  200, 200, 350, 350, 350, 500
};

const int TOTAL_NOTAS = sizeof(melodiaCumple) / sizeof(melodiaCumple[0]);

class Sensor {
public:
    float valor;
    String magnitud;

    Sensor(String mag) {
        magnitud = mag;
        valor = 0.0;
    }

    float leerMedicion() {
        return valor;
    }
};

class SensorPulsador : public Sensor {
public:
    uint8_t pinFisico;
    bool estadoAnterior;
    unsigned long ultimoCambio;
    const unsigned long tiempoRebote = 50;

    SensorPulsador(uint8_t pin) : Sensor("Estado") {
        pinFisico = pin;
        estadoAnterior = HIGH;
        ultimoCambio = 0;
    }

    void inicializar() {
        pinMode(pinFisico, INPUT_PULLUP);
    }

    bool fuePresionado() {
        bool lecturaActual = digitalRead(pinFisico);
        bool disparo = false;

        if (lecturaActual != estadoAnterior) {
            if (millis() - ultimoCambio >= tiempoRebote) {
                ultimoCambio = millis();

                if (lecturaActual == LOW) {
                    disparo = true;
                }

                estadoAnterior = lecturaActual;
            }
        }

        valor = lecturaActual;
        return disparo;
    }
};

class Led {
public:
    uint8_t pin;

    Led(uint8_t pinLed) {
        pin = pinLed;
    }

    void inicializar() {
        pinMode(pin, OUTPUT);
        apagar();
    }

    void encender() {
        digitalWrite(pin, HIGH);
    }

    void apagar() {
        digitalWrite(pin, LOW);
    }
};

// Metodo numerico: Regresion lineal por minimos cuadrados sobre intervalos (ms)
class AnalizadorRitmo {
private:
    static const int MAX_MUESTRAS = 12;
    float intervalos[MAX_MUESTRAS];
    int cantidad;
    unsigned long ultimaPulsacionMs;
    bool tieneReferenciaTiempo;

public:
    float pendiente;
    float interseccion;
    float prediccionNext;

    AnalizadorRitmo() {
        reiniciar();
    }

    void reiniciar() {
        cantidad = 0;
        ultimaPulsacionMs = 0;
        tieneReferenciaTiempo = false;
        pendiente = 0.0;
        interseccion = 0.0;
        prediccionNext = 0.0;
    }

    void registrarPulsacion(unsigned long ahoraMs) {
        if (!tieneReferenciaTiempo) {
            ultimaPulsacionMs = ahoraMs;
            tieneReferenciaTiempo = true;
            return;
        }

        unsigned long delta = ahoraMs - ultimaPulsacionMs;
        ultimaPulsacionMs = ahoraMs;

        if (delta == 0 || delta > 10000) {
            return;
        }

        float valorY = (float)delta;

        if (cantidad < MAX_MUESTRAS) {
            intervalos[cantidad] = valorY;
            cantidad++;
        } else {
            for (int i = 0; i < MAX_MUESTRAS - 1; i++) {
                intervalos[i] = intervalos[i + 1];
            }
            intervalos[MAX_MUESTRAS - 1] = valorY;
        }

        calcularRegresionLineal();
    }

    void calcularRegresionLineal() {
        if (cantidad < 2) {
            pendiente = 0.0;
            interseccion = (cantidad == 1) ? intervalos[0] : 0.0;
            prediccionNext = interseccion;
            return;
        }

        float sumX = 0.0;
        float sumY = 0.0;
        float sumXY = 0.0;
        float sumX2 = 0.0;

        for (int i = 0; i < cantidad; i++) {
            float x = (float)(i + 1);
            float y = intervalos[i];
            sumX += x;
            sumY += y;
            sumXY += x * y;
            sumX2 += x * x;
        }

        float n = (float)cantidad;
        float denominador = (n * sumX2) - (sumX * sumX);

        if (denominador != 0.0) {
            pendiente = ((n * sumXY) - (sumX * sumY)) / denominador;
            interseccion = (sumY - pendiente * sumX) / n;
            float siguienteX = n + 1.0;
            prediccionNext = pendiente * siguienteX + interseccion;
            if (prediccionNext < 50.0) {
                prediccionNext = 50.0;
            }
        }
    }
};

LiquidCrystal lcd(12, 11, 6, 7, 10, 13);

SensorPulsador botones[4] = {
    SensorPulsador(PIN_BOTON_0),
    SensorPulsador(PIN_BOTON_1),
    SensorPulsador(PIN_BOTON_2),
    SensorPulsador(PIN_BOTON_3)
};

Led ledGolpe(PIN_LED_GOLPE);
AnalizadorRitmo analizador;
int contadorGolpes = 0;
int indiceNotaCancion = 0;

// Solo se usa con buzzer pasivo. No bloquea: tone() con duracion
void tocarNotaFelizCumpleanos() {
    tone(PIN_BUZZER, melodiaCumple[indiceNotaCancion], duracionCumple[indiceNotaCancion]);
    indiceNotaCancion = (indiceNotaCancion + 1) % TOTAL_NOTAS;
}

void actualizarLCD() {
    lcd.setCursor(0, 1);
    lcd.print("G:");
    lcd.print(contadorGolpes);
    lcd.print(" m:");
    lcd.print(analizador.pendiente, 1);
    lcd.print("    ");
}

void setup() {
    Serial.begin(9600);
    ledGolpe.inicializar();

    pinMode(PIN_BUZZER, OUTPUT);

    for (int i = 0; i < 4; i++) {
        botones[i].inicializar();
    }

    lcd.begin(16, 2);
    lcd.clear();
    lcd.setCursor(0, 0);
    lcd.print("PIANO TILES UTN");
    actualizarLCD();
}

void loop() {
    // Ordenes que manda Processing
    while (Serial.available() > 0) {
        char cmd = Serial.read();
        if (cmd == 'A') {
            // Acierto: solo suena la nota si el buzzer es pasivo
            if (BUZZER_PASIVO) {
                tocarNotaFelizCumpleanos();
            }
        } else if (cmd == 'G') {
            noTone(PIN_BUZZER);
            tone(PIN_BUZZER, 220);
            delay(180);
            noTone(PIN_BUZZER);
        } else if (cmd == 'R') {
            noTone(PIN_BUZZER);
            contadorGolpes = 0;
            indiceNotaCancion = 0;
            analizador.reiniciar();
            actualizarLCD();
        }
    }

    bool algunBotonPresionado = false;

    for (int i = 0; i < 4; i++) {
        if (botones[i].fuePresionado()) {
            unsigned long ahora = millis();

            Serial.println(i);

            contadorGolpes++;
            analizador.registrarPulsacion(ahora);
            actualizarLCD();

            Serial.print("RITMO: m=");
            Serial.print(analizador.pendiente, 2);
            Serial.print(" | prox_ms=");
            Serial.println(analizador.prediccionNext, 1);
        }

        if (botones[i].leerMedicion() == LOW) {
            algunBotonPresionado = true;
        }
    }

    if (algunBotonPresionado) {
        ledGolpe.encender();
    } else {
        ledGolpe.apagar();
    }
} 


import processing.serial.*;
import processing.sound.*;

Serial miPuerto;
SinOsc onda;

int numCarriles = 4;
float anchoCarril;

ArrayList<Ficha> fichas = new ArrayList<Ficha>();

float velocidadBase = 5.0;
int puntaje = 0;
boolean gameOver = false;
boolean juegoIniciado = false;

String[] nombresPines = {"IZQ", "IZQ MED", "DER MED", "DER"};

// true = la canción suena en la compu (para buzzer activo)
boolean cancionEnPC = true;

// Feliz cumpleaños
int[] melodia = {
  392, 392, 440, 392, 523, 494,
  392, 392, 440, 392, 587, 523,
  392, 392, 784, 659, 523, 494, 440,
  698, 698, 659, 523, 587, 523
};
int indiceNota = 0;
int duracionNota = 350;
int finNota = 0;
boolean sonando = false;

boolean[] pulsado = new boolean[4];

void setup() {
  size(400, 600);
  anchoCarril = width / (float)numCarriles;

  printArray(Serial.list());

  String nombrePuerto = Serial.list()[1];
  miPuerto = new Serial(this, nombrePuerto, 9600);
  miPuerto.bufferUntil('\n');

  // Oscilador siempre encendido y en silencio; solo cambiamos volumen y frecuencia
  onda = new SinOsc(this);
  onda.amp(0);
  onda.play();

  iniciarJuego();
}

void draw() {
  // Apagar la nota cuando termina su duración
  if (sonando && millis() > finNota) {
    onda.amp(0);
    sonando = false;
  }

  // Procesar los botones recibidos por el puerto serie
  for (int c = 0; c < numCarriles; c++) {
    if (pulsado[c]) {
      pulsado[c] = false;
      procesarPulsacion(c);
    }
  }

  background(240);

  stroke(200);
  strokeWeight(2);
  for (int i = 1; i < numCarriles; i++) {
    line(i * anchoCarril, 0, i * anchoCarril, height);
  }

  for (int i = 0; i < numCarriles; i++) {
    fill(220);
    rect(i * anchoCarril, height - 40, anchoCarril, 40);
    fill(50);
    textSize(12);
    textAlign(CENTER, CENTER);
    text(nombresPines[i], i * anchoCarril + anchoCarril/2, height - 20);
  }

  if (!juegoIniciado) {
    fill(0, 180);
    rect(0, 0, width, height);
    fill(255);
    textSize(22);
    textAlign(CENTER, CENTER);
    text("PIANO TILES\n\nPresiona ESPACIO en el teclado\no cualquier BOTÓN para empezar",
         width/2, height/2);
    return;
  }

  if (gameOver) {
    fill(200, 0, 0, 200);
    rect(0, 0, width, height);
    fill(255);
    textSize(28);
    textAlign(CENTER, CENTER);
    text("¡GAME OVER!", width/2, height/2 - 40);
    textSize(20);
    text("Puntaje final: " + puntaje, width/2, height/2 + 10);
    textSize(14);
    text("Presiona R para reiniciar", width/2, height/2 + 60);
    return;
  }

  for (int i = fichas.size() - 1; i >= 0; i--) {
    Ficha f = fichas.get(i);
    f.actualizar(velocidadBase + (puntaje / 10.0));
    f.dibujar();

    if (f.y > height - 40 && !f.tocada) {
      terminarJuego();
    }

    if (f.y > height) {
      fichas.remove(i);
    }
  }

  if (fichas.isEmpty() || fichas.get(fichas.size() - 1).y > 150) {
    crearNuevaFicha();
  }

  fill(0);
  textSize(24);
  textAlign(LEFT, TOP);
  text("Puntos: " + puntaje, 15, 15);
}

void serialEvent(Serial p) {
  String lectura = p.readStringUntil('\n');

  if (lectura == null) {
    return;
  }

  lectura = trim(lectura);

  if (lectura.equals("0") || lectura.equals("1") || lectura.equals("2") || lectura.equals("3")) {
    pulsado[Integer.parseInt(lectura)] = true;
  } else if (lectura.startsWith("RITMO:")) {
    println(lectura);
  } else if (lectura.length() > 0) {
    println("Dato recibido no válido: " + lectura);
  }
}

void tocarNota(float frecuencia) {
  onda.freq(frecuencia);
  onda.amp(0.5);
  finNota = millis() + duracionNota;
  sonando = true;
}

void comenzarPartida() {
  juegoIniciado = true;
  indiceNota = 0;
  miPuerto.write('R');
}

void procesarPulsacion(int carril) {
  if (!juegoIniciado) {
    comenzarPartida();
    return;
  }

  if (gameOver) {
    return;
  }

  boolean acierto = false;

  for (Ficha f : fichas) {
    if (f.carril == carril && !f.tocada) {
      if (f.y + f.alto > height - 250 && f.y < height - 20) {
        f.tocada = true;
        puntaje++;
        acierto = true;

        // Suena la siguiente nota de Feliz Cumpleaños
        if (cancionEnPC) {
          tocarNota(melodia[indiceNota]);
          indiceNota = (indiceNota + 1) % melodia.length;
        }

        // Aviso al Arduino (suena solo si el buzzer es pasivo)
        miPuerto.write('A');
        break;
      }
    }
  }

  if (!acierto) {
    terminarJuego();
  }
}

void terminarJuego() {
  if (!gameOver) {
    gameOver = true;
    if (cancionEnPC) {
      tocarNota(150);
    }
    miPuerto.write('G');
  }
}

void keyPressed() {
  if (key == ' ' && !juegoIniciado) {
    comenzarPartida();
  }

  if ((key == 'r' || key == 'R') && gameOver) {
    iniciarJuego();
    miPuerto.write('R');
  }
}

void iniciarJuego() {
  fichas.clear();
  puntaje = 0;
  indiceNota = 0;
  gameOver = false;
  juegoIniciado = false;
  crearNuevaFicha();
}

void crearNuevaFicha() {
  int carrilAleatorio = int(random(0, numCarriles));
  fichas.add(new Ficha(carrilAleatorio));
}

class Ficha {
  int carril;
  float y;
  float alto = 140;
  boolean tocada = false;

  Ficha(int c) {
    carril = c;
    y = -alto;
  }

  void actualizar(float velocidad) {
    y += velocidad;
  }

  void dibujar() {
    if (!tocada) {
      fill(30);
      rect(carril * anchoCarril, y, anchoCarril, alto, 5);
    } else {
      fill(180, 180, 180, 100);
      rect(carril * anchoCarril, y, anchoCarril, alto, 5);
    }
  }
}
