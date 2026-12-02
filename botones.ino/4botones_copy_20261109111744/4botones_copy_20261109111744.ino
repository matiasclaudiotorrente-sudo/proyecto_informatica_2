const int NOTA_G4 = 392;
const int NOTA_A4 = 440;
const int NOTA_B4 = 494;
const int NOTA_C5 = 523;
const int NOTA_D5 = 587;
const int NOTA_E5 = 659;
const int NOTA_F5 = 698;
const int NOTA_G5 = 784;

const int PIN_BOTON_0 = 2;
const int PIN_BOTON_1 = 3;
const int PIN_BOTON_2 = 4;
const int PIN_BOTON_3 = 5;
const int PIN_BUZZER = 9;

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


class AnalizadorReaccion {
private:
    static const int MAX_MUESTRAS = 20;
    float ventana[MAX_MUESTRAS];
    int cantidadVentana;
    long n;
    float m2;

public:
    float ultimo;
    float media;
    float desviacion;
    float mejor;
    float peor;
    float tendencia;

    AnalizadorReaccion() {
        reiniciar();
    }

    void reiniciar() {
        cantidadVentana = 0;
        n = 0;
        m2 = 0.0;
        ultimo = 0.0;
        media = 0.0;
        desviacion = 0.0;
        mejor = 0.0;
        peor = 0.0;
        tendencia = 0.0;
    }

    long cantidad() {
        return n;
    }

    void agregar(float ms) {
        n++;
        ultimo = ms;

        float delta = ms - media;
        media += delta / (float)n;
        m2 += delta * (ms - media);
        desviacion = (n > 1) ? sqrt(m2 / (float)(n - 1)) : 0.0;

        if (n == 1 || ms < mejor) mejor = ms;
        if (n == 1 || ms > peor) peor = ms;

        if (cantidadVentana < MAX_MUESTRAS) {
            ventana[cantidadVentana] = ms;
            cantidadVentana++;
        } else {
            for (int i = 0; i < MAX_MUESTRAS - 1; i++) {
                ventana[i] = ventana[i + 1];
            }
            ventana[MAX_MUESTRAS - 1] = ms;
        }

        calcularTendencia();
    }

    void calcularTendencia() {
        if (cantidadVentana < 3) {
            tendencia = 0.0;
            return;
        }

        float sumX = 0.0;
        float sumY = 0.0;
        float sumXY = 0.0;
        float sumX2 = 0.0;

        for (int i = 0; i < cantidadVentana; i++) {
            float x = (float)(i + 1);
            float y = ventana[i];
            sumX += x;
            sumY += y;
            sumXY += x * y;
            sumX2 += x * x;
        }

        float m = (float)cantidadVentana;
        float denominador = (m * sumX2) - (sumX * sumX);

        if (denominador != 0.0) {
            tendencia = ((m * sumXY) - (sumX * sumY)) / denominador;
        }
    }
};

SensorPulsador botones[4] = {
    SensorPulsador(PIN_BOTON_0),
    SensorPulsador(PIN_BOTON_1),
    SensorPulsador(PIN_BOTON_2),
    SensorPulsador(PIN_BOTON_3)
};

AnalizadorRitmo analizador;
AnalizadorReaccion reaccion;
int indiceNotaCancion = 0;


char bufferSerie[16];
byte posBuffer = 0;


void tocarNotaFelizCumpleanos() {
    tone(PIN_BUZZER, melodiaCumple[indiceNotaCancion], duracionCumple[indiceNotaCancion]);
    indiceNotaCancion = (indiceNotaCancion + 1) % TOTAL_NOTAS;
}

void enviarResumen() {
    Serial.print("RESUMEN: n=");
    Serial.print(reaccion.cantidad());
    Serial.print(" | media=");
    Serial.print(reaccion.media, 1);
    Serial.print(" | desv=");
    Serial.print(reaccion.desviacion, 1);
    Serial.print(" | mejor=");
    Serial.print(reaccion.mejor, 0);
    Serial.print(" | peor=");
    Serial.print(reaccion.peor, 0);
    Serial.print(" | tend=");
    Serial.print(reaccion.tendencia, 2);
    Serial.print(" | ritmo=");
    Serial.println(analizador.pendiente, 2);
}

void procesarLinea() {
    char cmd = bufferSerie[0];

    if (cmd == 'T') {
       
        long ms = atol(bufferSerie + 1);
        if (ms > 0 && ms < 5000) {
            reaccion.agregar((float)ms);
        }
    } else if (cmd == 'A') {
        tocarNotaFelizCumpleanos();
    } else if (cmd == 'G') {
        tone(PIN_BUZZER, 220, 400);
        enviarResumen();
    } else if (cmd == 'R') {
        noTone(PIN_BUZZER);
        indiceNotaCancion = 0;
        analizador.reiniciar();
        reaccion.reiniciar();
    }
}

void setup() {
    Serial.begin(9600);
    pinMode(PIN_BUZZER, OUTPUT);

    for (int i = 0; i < 4; i++) {
        botones[i].inicializar();
    }
}

void loop() {
    
    while (Serial.available() > 0) {
        char c = Serial.read();
        if (c == '\n') {
            bufferSerie[posBuffer] = '\0';
            if (posBuffer > 0) {
                procesarLinea();
            }
            posBuffer = 0;
        } else if (c != '\r' && posBuffer < sizeof(bufferSerie) - 1) {
            bufferSerie[posBuffer++] = c;
        }
    }

    for (int i = 0; i < 4; i++) {
        if (botones[i].fuePresionado()) {
            Serial.println(i);

            analizador.registrarPulsacion(millis());

            Serial.print("RITMO: m=");
            Serial.print(analizador.pendiente, 2);
            Serial.print(" | prox_ms=");
            Serial.println(analizador.prediccionNext, 1);
        }
    }
}
