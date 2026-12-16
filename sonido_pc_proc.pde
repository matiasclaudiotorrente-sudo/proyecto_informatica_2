import processing.serial.*;
import processing.sound.*;

final int INDICE_PUERTO = 1;      
final String ARCHIVO = "ranking.csv";
final int MAX_RANKING = 10;        
final int MIN_ACIERTOS = 5;       

final int INICIO = 0;
final int JUGANDO = 1;
final int NOMBRE = 2;
final int FIN = 3;
int estado = INICIO;

SinOsc oscilador;
Env envolvente;

float[] melodia = {
  392.00, 392.00, 440.00, 392.00, 523.25, 493.88,
  392.00, 392.00, 440.00, 392.00, 587.33, 523.25,
  392.00, 392.00, 783.99, 659.25, 523.25, 493.88, 440.00,
  698.46, 698.46, 659.25, 523.25, 587.33, 523.25
};
int indiceNota = 0;

class Registro {
  String nombre;
  float media;
  int mejor;
  int aciertos;
  String fecha;

  Registro(String n, float m, int mj, int a, String f) {
    nombre = n;
    media = m;
    mejor = mj;
    aciertos = a;
    fecha = f;
  }
}

class Nodo {
  Registro dato;
  Nodo siguiente;

  Nodo(Registro r) {
    dato = r;
    siguiente = null;
  }
}

class ListaRanking {
  Nodo cabeza = null;
  int tamano = 0;

  void insertarOrdenado(Registro r) {
    Nodo nuevo = new Nodo(r);

    if (cabeza == null || r.media < cabeza.dato.media) {
      nuevo.siguiente = cabeza;
      cabeza = nuevo;
    } else {
      Nodo actual = cabeza;
      while (actual.siguiente != null && actual.siguiente.dato.media <= r.media) {
        actual = actual.siguiente;
      }
      nuevo.siguiente = actual.siguiente;
      actual.siguiente = nuevo;
    }

    tamano++;
    if (tamano > MAX_RANKING) {
      quitarUltimo();
    }
  }

  void quitarUltimo() {
    if (cabeza == null) return;
    if (cabeza.siguiente == null) {
      cabeza = null;
      tamano = 0;
      return;
    }
    Nodo actual = cabeza;
    while (actual.siguiente.siguiente != null) {
      actual = actual.siguiente;
    }
    actual.siguiente = null;
    tamano--;
  }

  boolean clasifica(float media) {
    if (tamano < MAX_RANKING) return true;
    Nodo actual = cabeza;
    while (actual.siguiente != null) {
      actual = actual.siguiente;
    }
    return media < actual.dato.media;
  }

  int posicionDe(Registro r) {
    int pos = 1;
    Nodo actual = cabeza;
    while (actual != null) {
      if (actual.dato == r) return pos;
      actual = actual.siguiente;
      pos++;
    }
    return -1;
  }

  void guardar() {
    String[] lineas = new String[tamano];
    Nodo actual = cabeza;
    int i = 0;
    while (actual != null) {
      Registro r = actual.dato;
      lineas[i] = r.nombre + ";" + r.media + ";" + r.mejor + ";" + r.aciertos + ";" + r.fecha;
      i++;
      actual = actual.siguiente;
    }
    saveStrings(sketchPath(ARCHIVO), lineas);
  }

  void cargar() {
    File f = new File(sketchPath(ARCHIVO));
    if (!f.exists()) return;

    String[] lineas = loadStrings(sketchPath(ARCHIVO));
    if (lineas == null) return;

    for (String l : lineas) {
      String[] p = split(l, ';');
      if (p.length == 5) {
        insertarOrdenado(new Registro(p[0], float(p[1]), int(p[2]), int(p[3]), p[4]));
      }
    }
  }
}

ListaRanking ranking = new ListaRanking();

Serial miPuerto;

int numCarriles = 4;
float anchoCarril;

ArrayList<Ficha> fichas = new ArrayList<Ficha>();

float velocidadBase = 5.0;
int puntaje = 0;

String[] nombresPines = {"IZQ", "IZQ MED", "DER MED", "DER"};

boolean[] pulsado = new boolean[4];
int[] momentoPulsado = new int[4];

int ultimaReaccion = 0;
long sumaReacciones = 0;
int nReacciones = 0;
int mejorReaccion = 0;
int peorReaccion = 0;

float desvArduino = 0;
float tendArduino = 0;
boolean tieneResumen = false;

String nombreActual = "";
Registro ultimoRegistro = null;
int posicionNueva = -1;

void setup() {
  size(400, 600);
  anchoCarril = width / (float)numCarriles;

  oscilador = new SinOsc(this);
  envolvente = new Env(this);

  ranking.cargar();

  printArray(Serial.list());
  String nombrePuerto = Serial.list()[INDICE_PUERTO];
  miPuerto = new Serial(this, nombrePuerto, 9600);
  miPuerto.bufferUntil('\n');

  iniciarJuego();
}

void draw() {
  for (int c = 0; c < numCarriles; c++) {
    if (pulsado[c]) {
      pulsado[c] = false;
      procesarPulsacion(c, momentoPulsado[c]);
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

  if (estado == INICIO) {
    pantallaInicio();
    return;
  }
  if (estado == NOMBRE) {
    pantallaNombre();
    return;
  }
  if (estado == FIN) {
    pantallaFin();
    return;
  }

  for (int i = fichas.size() - 1; i >= 0; i--) {
    Ficha f = fichas.get(i);
    f.actualizar(velocidadBase + (puntaje / 10.0));
    f.dibujar();

    if (f.y > height - 40 && !f.tocada) {
      terminarJuego();
      return;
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
  textSize(16);
  text("Reacción: " + ultimaReaccion + " ms", 15, 50);
}

void sonarNotaAcierto() {
  oscilador.freq(melodia[indiceNota]);
  oscilador.play();
  envolvente.play(oscilador, 0.01, 0.12, 0.5, 0.20);
  indiceNota = (indiceNota + 1) % melodia.length;
}

void sonarError() {
  oscilador.freq(130.81);
  oscilador.play();
  envolvente.play(oscilador, 0.01, 0.25, 0.5, 0.35);
}

void pantallaInicio() {
  fill(0, 200);
  rect(0, 0, width, height);
  fill(255);
  textAlign(CENTER, CENTER);
  textSize(26);
  text("PIANO TILES", width/2, 50);
  textSize(14);
  text("Presioná ESPACIO o cualquier BOTÓN para empezar", width/2, 90);
  textSize(18);
  text("RANKING (tiempo de respuesta)", width/2, 140);
  dibujarRanking(175, 5, -1);
}

void pantallaNombre() {
  fill(0, 200);
  rect(0, 0, width, height);
  fill(255);
  textAlign(CENTER, CENTER);
  textSize(28);
  text("¡GAME OVER!", width/2, 70);
  textSize(16);
  text("Aciertos: " + nReacciones + "   Promedio: " + round(promedio()) + " ms", width/2, 120);
  text("Mejor: " + mejorReaccion + " ms   Peor: " + peorReaccion + " ms", width/2, 148);
  textoDatosArduino(176);
  textSize(18);
  text("¡Entraste al ranking!", width/2, 230);
  text("Escribí tu nombre y apretá Enter:", width/2, 265);
  textSize(24);
  text(nombreActual + ((frameCount / 30) % 2 == 0 ? "_" : ""), width/2, 310);
}

void pantallaFin() {
  fill(0, 200);
  rect(0, 0, width, height);
  fill(255);
  textAlign(CENTER, CENTER);
  textSize(28);
  text("¡GAME OVER!", width/2, 45);
  textSize(15);
  text("Aciertos: " + nReacciones + "   Promedio: " + round(promedio()) + " ms", width/2, 85);
  textoDatosArduino(108);

  if (ultimoRegistro == null) {
    if (nReacciones < MIN_ACIERTOS) {
      text("Necesitás al menos " + MIN_ACIERTOS + " aciertos para entrar al ranking", width/2, 135);
    } else {
      text("No alcanzó para entrar al ranking", width/2, 135);
    }
  }

  textSize(18);
  fill(255);
  textAlign(CENTER, CENTER);
  text("RANKING", width/2, 165);
  dibujarRanking(195, MAX_RANKING, posicionNueva);

  textSize(14);
  fill(255);
  textAlign(CENTER, CENTER);
  text("Presioná R para reiniciar", width/2, height - 30);
}

void dibujarRanking(float yInicio, int filas, int resaltar) {
  textSize(15);

  if (ranking.cabeza == null) {
    textAlign(CENTER, CENTER);
    fill(200);
    text("Todavía no hay registros", width/2, yInicio + 10);
    return;
  }

  Nodo actual = ranking.cabeza;
  int pos = 1;
  while (actual != null && pos <= filas) {
    Registro r = actual.dato;
    float y = yInicio + (pos - 1) * 26;

    if (pos == resaltar) {
      fill(255, 215, 0);
    } else {
      fill(255);
    }

    textAlign(LEFT, CENTER);
    text(pos + ". " + r.nombre, 50, y);
    textAlign(RIGHT, CENTER);
    text(round(r.media) + " ms  (" + r.aciertos + ")", width - 50, y);

    actual = actual.siguiente;
    pos++;
  }
}

void textoDatosArduino(float y) {
  if (tieneResumen) {
    textSize(14);
    textAlign(CENTER, CENTER);
    text("Desv: " + round(desvArduino) + " ms   Tend: " + (round(tendArduino * 10) / 10.0f) + " ms/golpe", width/2, y);
  }
}

void serialEvent(Serial p) {
  String lectura = p.readStringUntil('\n');

  if (lectura == null) {
    return;
  }

  lectura = trim(lectura);

  if (lectura.equals("0") || lectura.equals("1") || lectura.equals("2") || lectura.equals("3")) {
    int carril = Integer.parseInt(lectura);
    momentoPulsado[carril] = millis(); 
    pulsado[carril] = true;
  } else if (lectura.startsWith("RESUMEN:")) {
    leerResumen(lectura);
    println(lectura);
  } else if (lectura.length() > 0) {
    println(lectura);
  }
}

void leerResumen(String linea) {
  String[] partes = split(linea.substring(8), '|');
  for (String p : partes) {
    String[] kv = split(trim(p), '=');
    if (kv.length == 2) {
      if (kv[0].equals("desv")) desvArduino = float(kv[1]);
      if (kv[0].equals("tend")) tendArduino = float(kv[1]);
    }
  }
  tieneResumen = true;
}

float promedio() {
  if (nReacciones == 0) return 0;
  return (float)sumaReacciones / nReacciones;
}

void registrarReaccion(int ms) {
  ultimaReaccion = ms;
  sumaReacciones += ms;
  nReacciones++;
  if (nReacciones == 1 || ms < mejorReaccion) mejorReaccion = ms;
  if (nReacciones == 1 || ms > peorReaccion) peorReaccion = ms;
  miPuerto.write("T" + ms + "\n");
}

void reiniciarEstadisticas() {
  puntaje = 0;
  indiceNota = 0;
  ultimaReaccion = 0;
  sumaReacciones = 0;
  nReacciones = 0;
  mejorReaccion = 0;
  peorReaccion = 0;
  desvArduino = 0;
  tendArduino = 0;
  tieneResumen = false;
  ultimoRegistro = null;
  posicionNueva = -1;
}

void comenzarPartida() {
  reiniciarEstadisticas();
  estado = JUGANDO;
  miPuerto.write("R\n");
}

void procesarPulsacion(int carril, int momento) {
  if (estado == INICIO) {
    comenzarPartida();
    return;
  }

  if (estado != JUGANDO) {
    return;
  }

  boolean acierto = false;

  for (Ficha f : fichas) {
    if (f.carril == carril && !f.tocada) {
      if (f.y + f.alto > height - 250 && f.y < height - 20) {
        f.tocada = true;
        puntaje++;
        acierto = true;

        if (f.entradaZona < 0) f.entradaZona = momento;
        registrarReaccion(max(1, momento - f.entradaZona));

        sonarNotaAcierto();
        miPuerto.write("A\n");
        break;
      }
    }
  }

  if (!acierto) {
    terminarJuego();
  }
}

void terminarJuego() {
  if (estado != JUGANDO) return;

  sonarError();
  miPuerto.write("G\n");

  if (nReacciones >= MIN_ACIERTOS && ranking.clasifica(promedio())) {
    nombreActual = "";
    estado = NOMBRE;
  } else {
    estado = FIN;
  }
}

void confirmarNombre() {
  String nombre = trim(nombreActual);
  if (nombre.length() == 0) nombre = "ANONIMO";

  ultimoRegistro = new Registro(nombre, promedio(), mejorReaccion, nReacciones, fechaHoy());
  ranking.insertarOrdenado(ultimoRegistro);
  posicionNueva = ranking.posicionDe(ultimoRegistro);
  ranking.guardar();

  estado = FIN;
}

String fechaHoy() {
  return nf(day(), 2) + "/" + nf(month(), 2) + "/" + year();
}

void keyPressed() {
  if (estado == NOMBRE) {
    manejarNombre();
    return;
  }

  if (key == ' ' && estado == INICIO) {
    comenzarPartida();
  }

  if ((key == 'r' || key == 'R') && estado == FIN) {
    iniciarJuego();
    miPuerto.write("R\n");
  }
}

void manejarNombre() {
  if (key == CODED) return;

  if (key == ENTER || key == RETURN) {
    confirmarNombre();
  } else if (key == BACKSPACE) {
    if (nombreActual.length() > 0) {
      nombreActual = nombreActual.substring(0, nombreActual.length() - 1);
    }
  } else if (key >= 32 && key < 127 && key != ';' && key != ',' && nombreActual.length() < 12) {
    nombreActual += key;
  }
}

void iniciarJuego() {
  fichas.clear();
  reiniciarEstadisticas();
  estado = INICIO;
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
  int entradaZona = -1;

  Ficha(int c) {
    carril = c;
    y = -alto;
  }

  void actualizar(float velocidad) {
    y += velocidad;
    if (entradaZona < 0 && y + alto > height - 250) {
      entradaZona = millis();
    }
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
