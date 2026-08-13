# Reto de Microprocesadores – Juego de LEDs con STM32

## 1. Descripción del proyecto

Este proyecto corresponde al desarrollo de un reto para la asignatura de Microprocesadores, utilizando una tarjeta basada en un microcontrolador STM32.

El objetivo del reto es implementar un juego en el que un LED se desplaza por una matriz de ocho LEDs y el usuario debe presionar el pulsador K1 cuando el LED se encuentre en la posición objetivo.

El programa fue desarrollado en lenguaje ensamblador ARM y utiliza los periféricos GPIO y SysTick del microcontrolador.

---

## 2. Funcionamiento general

El programa funciona mediante un bucle principal (`main_loop`) que actualiza el tiempo, muestra el LED correspondiente a la posición actual, controla el movimiento y revisa el estado del pulsador K1.

La posición del LED se almacena en `R5` y la dirección del movimiento en `R6`. El LED se desplaza cada 100 ms y, al llegar a uno de los extremos, se invierte la dirección.

Cuando se detecta una pulsación de K1, se aplica un antirrebote de 30 ms y se comprueba nuevamente el estado del pulsador.

La posición objetivo es:

```text
TARGET_LED = 3
```

Si la posición actual coincide con el objetivo, se ejecuta la secuencia de victoria. Si no coincide, se ejecuta la secuencia de derrota.

El flujo general es:

```text
                    ┌────────────────┐
                    │  MAIN LOOP     │
                    └───────┬────────┘
                            ↓
                    Actualizar tiempo
                            ↓
                    Mostrar LED actual
                            ↓
                 Controlar movimiento
                     cada 100 ms
                            ↓
                    Revisar pulsador K1
                            ↓
                     ¿K1 presionado?
                       /          \
                     NO            SÍ
                     │              ↓
                     │         Esperar 30 ms
                     │              ↓
                     │       ¿Sigue presionado?
                     │              ↓
                     │       ¿R5 = TARGET_LED?
                     │           /       \
                     │         SÍ         NO
                     │         ↓           ↓
                     │        WIN         LOSE
                     │         \           /
                     │          \         /
                     └─────────── REINICIO
                                  ↓
                              MAIN LOOP
```

---

## 3. Temporización con SysTick

El proyecto utiliza SysTick como referencia temporal.

Se configura una base de tiempo de:

```text
1 ms = 1 tick
```

El valor de recarga utilizado es:

```text
LOAD = 15999 = 0x3E7F
```

La bandera `COUNTFLAG` se consulta mediante polling para determinar cuándo ha transcurrido un tick de 1 ms.

Esta referencia temporal se utiliza para implementar:

- Movimiento del LED cada 100 ms.
- Antirrebote del pulsador durante 30 ms.
- Parpadeo de victoria con intervalos de 200 ms.
- Tiempo de espera en derrota de 2000 ms.

---

## 4. Control de la matriz de LEDs

Los LEDs se controlan mediante GPIOD, utilizando los pines:

```text
PD0 → LED 0
PD1 → LED 1
PD2 → LED 2
PD3 → LED 3
PD4 → LED 4
PD5 → LED 5
PD6 → LED 6
PD7 → LED 7
```

La correspondencia entre la posición lógica y el pin físico se mantiene mediante la tabla:

```text
COL_MAP = 0, 1, 2, 3, 4, 5, 6, 7
```

La función `show_led` utiliza esta correspondencia para activar el LED asociado con la posición actual.

Los LEDs utilizan lógica activa en bajo, por lo que el programa maneja el registro `GPIOD_ODR` teniendo en cuenta esta característica.

---

## 5. Movimiento del LED

La posición actual se almacena en:

```text
R5 = posición
```

La dirección del movimiento se almacena en:

```text
R6 = dirección
```

El programa comprueba si han transcurrido 100 ms desde el último movimiento.

Cuando se cumple el intervalo:

```text
R5 = R5 + R6
```

Si la posición alcanza uno de los extremos de la matriz, la dirección se invierte.

La referencia del último movimiento se almacena en:

```text
R7 = tiempo del último movimiento
```

De esta manera se obtiene un movimiento periódico sin utilizar retardos bloqueantes para el desplazamiento normal del LED.

---

## 6. Pulsador K1 y antirrebote

El pulsador K1 se encuentra conectado a PE3 y utiliza una resistencia pull-up interna.

El programa realiza el siguiente procedimiento:

```text
K1 presionado
      ↓
esperar 30 ms
      ↓
volver a leer K1
      ↓
¿sigue presionado?
      ↓
pulsación válida
```

Este procedimiento evita interpretar las oscilaciones mecánicas del pulsador como múltiples pulsaciones.

---

## 7. Condiciones de WIN y LOSE

### WIN

La condición de victoria se produce cuando:

```text
R5 = TARGET_LED
TARGET_LED = 3
```

Cuando esto ocurre:

1. Se encienden todos los LEDs.
2. Se realiza un parpadeo tres veces.
3. Cada estado del parpadeo dura 200 ms.
4. Se espera la liberación del pulsador.
5. Se reinicia el juego.

### LOSE

Si el usuario presiona K1 cuando la posición actual no corresponde al LED objetivo:

1. Se mantiene encendido el LED seleccionado.
2. Se espera durante 2000 ms.
3. Se espera la liberación del pulsador.
4. Se reinicia el juego.

---

## 8. Estructura del código

El programa está organizado en las siguientes funciones principales:

### Inicialización

- `_start`

Configura RCC, GPIO, SysTick y las condiciones iniciales del juego.

### Bucle principal

- `loop`

Ejecuta continuamente la lógica del juego:
  - actualización del tiempo;
  - visualización del LED;
  - movimiento;
  - lectura de K1;
  - decisión de WIN o LOSE.

### Temporización

- `get_tick_r0`
- `wait_ms`

Permiten obtener el tiempo actual y realizar esperas utilizando SysTick mediante polling.

### Control de LEDs

- `show_led`
- `leds_off`
- `leds_on`

Permiten mostrar un LED específico, apagar todos los LEDs o encenderlos todos.

### Reinicio

- `restart`

Restablece la posición, la dirección, la referencia temporal y el estado inicial de los LEDs.

---

## 9. Registros principales utilizados

El código simplificado utiliza algunos registros ARM para mantener directamente la información principal del juego:

| Registro | Función |
|---|---|
| `R4` | Referencia temporal / tiempo actual |
| `R5` | Posición actual del LED |
| `R6` | Dirección del movimiento |
| `R7` | Tiempo del último movimiento |

Esta organización permite mantener la lógica principal del juego de forma sencilla y reducir la cantidad de variables auxiliares.

---

## 10. Organización del repositorio

```text
Reto-Microprocesadores/
│
├── 00. Referencias/
│
├── 01. Codigo/
│
├── 02. Documentación/
│
├── 03. Diagramas/
│
├── 04. Hardware/
│
└── README.md
```

### `00. Referencias`

Contiene los materiales utilizados como referencia durante el desarrollo, como documentación técnica, datasheets, manuales y material proporcionado para el reto.

### `01. Codigo`

Contiene el código fuente del proyecto en lenguaje ensamblador ARM y los archivos necesarios para su compilación y ejecución.

### `02. Documentación`

Contiene los documentos escritos del proyecto, incluyendo:

- Cálculos de temporización.
- Registro de configuración de periféricos.
- Estrategias de desarrollo.
- Explicación del funcionamiento.
- Evidencias del proceso de desarrollo.
- Capturas relacionadas con el uso de herramientas de apoyo.

### `03. Diagramas`

Contiene los diagramas utilizados para representar el proyecto, incluyendo:

- Diagrama de flujo del programa.
- Diagrama de conexiones.
- Representaciones de la lógica de funcionamiento.

### `04. Hardware`

Contiene las evidencias y documentación del montaje físico:

- Fotografías del montaje.
- Conexiones de los pines.
- Matriz de LEDs.
- Pulsador K1.
- Distribución de los cables.
- Identificación de los LEDs y pines físicos.

---

## 11. Proceso de desarrollo

El desarrollo del proyecto se realizó de manera incremental:

1. Análisis del reto.
2. Planificación de la solución.
3. Identificación y configuración de los GPIO.
4. Pruebas individuales de los LEDs.
5. Identificación de la correspondencia entre posiciones lógicas y pines físicos.
6. Pruebas de la matriz y corrección de conexiones.
7. Implementación del movimiento del LED.
8. Implementación del pulsador K1.
9. Implementación del antirrebote.
10. Implementación de SysTick mediante polling.
11. Implementación de las condiciones WIN y LOSE.
12. Integración de las funciones.
13. Pruebas y corrección de errores.
14. Simplificación de la implementación final.

Durante el desarrollo se realizaron pruebas de hardware y software para identificar errores y ajustar la solución. La implementación final conserva únicamente los mecanismos necesarios para cumplir el reto de forma clara y sencilla.

---

## 12. Herramientas utilizadas

- Tarjeta basada en microcontrolador STM32 utilizada en el laboratorio.
- Matriz de LEDs 1088AS.
- Pulsador K1.
- Entorno de desarrollo utilizado para el código.
- Documentación técnica del microcontrolador.
- Herramientas de apoyo utilizadas durante el análisis, desarrollo y depuración.

---

## 13. Resultado

El resultado final es un juego implementado en lenguaje ensamblador ARM sobre el microcontrolador STM32.

El sistema controla una secuencia de ocho LEDs, utiliza SysTick como referencia temporal y detecta las pulsaciones del botón K1 mediante GPIOE.

El programa determina si la pulsación ocurre sobre el LED objetivo y ejecuta la correspondiente secuencia de victoria o derrota. Posteriormente, el sistema reinicia las condiciones del juego y vuelve al bucle principal.
