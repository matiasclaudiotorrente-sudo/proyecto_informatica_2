 Piano Tiles con Arduino y Processing
 Las fichas caen en una ventana hecha con Processing, se tocan con cuatro pulsadores conectados a un Arduino y cada acierto hace sonar una nota de "Feliz Cumpleaños" en un buzzer. Además, el juego mide cuánto tardás en reaccionar a cada ficha y guarda un ranking en un archivo.

¿Cómo se juega?
- Hay 4 carriles, uno por botón. De izquierda a derecha: IZQ, IZQ MED, DER MED y DER.
- Las fichas negras caen por los carriles. Cuando una entra en la zona de acierto (la parte baja de la pantalla) hay que apretar el botón de su carril.
- Cada acierto suma un punto y hace sonar una nota de la canción. La melodía avanza una nota por acierto y, cuando termina, vuelve a empezar.
- El juego se va acelerando: la velocidad de caída es `5 + puntos / 10` píxeles por cuadro.
- Se pierde si una ficha llega abajo sin haberla tocado, o si apretás un botón y en ese carril no hay ninguna ficha en la zona .
Al perder, si hiciste al menos 5 aciertos y tu tiempo promedio alcanza para entrar al top 10, el juego te pide el nombre por teclado y te guarda en el ranking. Gana el que tiene el menor tiempo de respuesta promedio.

¿Cómo funciona?
El proyecto tiene dos programas que se hablan por el puerto serie 
Arduino: lee los botones , avisa a la PC cuál se apretó, toca las notas en el buzzer y hace los cálculos numéricos.
Processing: dibuja el juego, decide si cada pulsación fue acierto o error, mide el tiempo de respuesta y maneja el ranking.

¿Cómo se mide el tiempo de respuesta?
El que sabe donde está cada ficha es Processing, el es el que lo mide. Cuando el borde inferior de una ficha entra en la zona de acierto, guarda el instante . Cuando llega el pulso del botón, toma el instante de llegada y resta. Esa diferencia es el tiempo de respuesta en milisegundos, y se le manda al Arduino .

 Ranking:
Cada partida que califica se guarda en una lista enlazada que se mantiene ordenada por tiempo promedio, de menor a mayor. La lista nunca pasa de 10 elementos,  al insertar el número 11, se descarta el último. Si hay empate, queda más arriba el que llegó primero.

 Temas de la materia que se usaron:
Programación orientada a objetos: Hay clases en los dos programas. En el Arduino, SensorPulsador hereda de Sensor, y AnalizadorRitmo  y  AnalizadorReaccion  contienen sus datos .En Processing están Ficha, Registro, Nodo y  ListaRanking.

Estructuras: Registro agrupa los datos de una partida ( nombre, promedio, mejor tiempo, aciertos y fecha). Processing no tiene estructuras, así que lo resolvimos con una clase que solo guarda datos.

Listas enlazadas: Nodo y ListaRanking forman una lista simple con inserción ordenada, borrado del último elemento, búsqueda de la posición de un registro y recorrido completo, que se usa tanto para dibujar el ranking como para guardarlo en el archivo.

Memoria dinámica: Cada nuevo nodo reserva un nodo en tiempo de ejecución, así que la lista crece y se achica según las partidas. Las fichas también viven en un arreglo que crece y se vacía. En Processing  la memoria no se libera a mano, lo hace el recolector de basura. En el Arduino no hay malloc, usamos arreglos de tamaño fijo.

Archivos: El ranking se escribe con saveStrings y se lee con loadStrings.

Entorno gráfico: La ventana  se dibuja en el ciclo draw() de Processing: carriles, fichas cayendo, puntaje, tiempo de reacción y cuatro pantallas distintas (inicio, jugando, ingreso del nombre y fin) manejadas con una variable de estado. El nombre se escribe con el teclado y el ranking se dibuja recorriendo la lista.

Hardware: Arduino Uno, 4 pulsadores,  1  buzzer pasivo.

