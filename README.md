# Controlador NES

En el presente repositorio se encuentran los avances producidos y la información general para el desarrollo y la conexión del periférico mando NES en la consola KUBIX.

## Contenido

1. [Visión general](#1-visión-general)
2. [Conexión física](#2-conexión-física)
3. [Cómo funciona el mando](#3-cómo-funciona-el-mando)
4. [Protocolo de comunicación](#4-protocolo-de-comunicación)
5. [Especificaciones eléctricas](#5-especificaciones-eléctricas)
6. [Diseño interno](#6-diseño-interno)
7. [Interfaz con la CPU](#7-interfaz-con-la-cpu)
8. [Verificación](#8-verificación)
9. [Documentación adicional](#9-documentación-adicional)

## Contenido
1. [Funcionamiento básico del Control]
2. [Protocolo de Comunicaciones]
3. [Conexiones físicas del Mando]
4. [Tramas arrojadas por el control]
5. [Diagrama de Flujo]
6. [Diagrama de Bloques] - Dentro de esta seccion deberia explicar al menos de que tipo es cada señal o cambiarle el color si son de control, etc.
7. [Maquína de Estados Finitos]
8. [Datapath]
9. [Integración de Interrupciones para Exportar Datos]
10. [Testbench Realizado]
11. [Avances]
    

---

## 1. Funcionamiento Básico del Control 
El control de la consola NES cuenta con 8 botones (en el caso del control que se compró son 10 pero solo se emplearán 8): A, B, Select, Start, Arriba, Abajo, Izquierda y Derecha. Cuenta con 5 cables para las 5 señales asociadas al control (tanto entradas como salidas)

## 2. Protocolo de Comunicaciones 
El protocolo de comunicaciones del NES se basa en las siguientes señales: 
- latch: Una señal de control que genera la FPGA hacia el control. Esta señal causa que el circuito integrado al interior de la NES (4021N) capture en paralelo el estado de los 8 botones. Dura 12us. Cuando sube pone el registro en modo de carga paralela y cuando baja lo regresa a un desplazamiento en serie.
- Clock: Señal de control generada por la FPGA hacia el control. Cada pulso de clock desplaza el registro de corrimiento y ubica al bit siguiente en la línea de Data.
- Data: Señal de datos que va del control a la FPGA. Es lo único que el control le da a la FPGA y lleva el estado de cada botón

Este protocolo se puede evidenciar mediante la siguiente imagen: 

![Protocolo de comunicaciones](img/readme/protocolo_comunicaciones.png)

## 3. Conexiones Físicas del Mando 
Para el proyecto, se contaba con un mando de 9 pines, a pesar de solo contar con 5 conexiones: para alimentación (5V), GND, y las señales Clock, Latch y Data. Dentro del conector, se distribuyen de la siguiente forma y con los siguientes colores:

![Protocolo de comunicaciones](img/readme/Conexiones_NES.png)

Donde clock es el cable de color blanco, Data de color café, la alimentación con 5V es roja, la señal de Latch es azul y GND es amarillo. 











## 4. Protocolo de comunicación

Cada **16,6 ms** (60 Hz) se repite esta secuencia:

![Protocolo de comunicaciones](img/protocolo_comunicaciones.png)

1. El master sube **LATCH** durante **12 µs**. El mando "congela" los botones.
2. Al bajar LATCH, espera 6 µs y lee DATA, que muestra el primer bit: el botón **A**.
3. El master envía **7 pulsos de CLOCK** (6 µs en alto y 6 µs en bajo). Después de cada pulso lee el siguiente botón.
4. Con los 8 bits leídos, espera hasta completar los 16,6 ms y repite.

**Lógica negativa:** un botón presionado vale `0` y uno suelto vale `1`. Por eso cada bit pasa por una compuerta NOT al llegar a la FPGA. Ejemplo con Start presionado:

![Ejemplo con Start presionado](img/protocolo_coms_ej.png)

## 5. Especificaciones eléctricas

- Comunicación serie, síncrona y unidireccional.
- La FPGA controla LATCH y CLOCK, y recibe DATA.
- Niveles TTL / LVTTL (5 V o 3,3 V): nivel bajo con $V_{IL} < 0{,}8\ \text{V}$ y nivel alto con $V_{IH} > 2{,}0\ \text{V}$.

## 6. Diseño interno

El módulo [`nes_controller.v`](docs/testbench_1/nes_controller.v) contiene una máquina de estados que genera LATCH y CLOCK, lee DATA y entrega el byte de botones. 

### 6.1 Diagrama de bloques

![Diagrama de bloques del módulo](<img/Group 1(5).png>)

Al interior del bloque principal, 
![Diagrama de bloques del módulo](<img/Group 2(3).png>)

### Bosquejo inicial de maquína de estados finitos: 
![Diagrama de bloques del módulo](<img/Group 7.png>)

| Puerto | Dirección | Descripción |
|---|---|---|
| `clk` | Entrada | Reloj de la FPGA |
| `rst_n` | Entrada | Reset activo en bajo |
| `data` (`nes_data`) | Entrada | Línea DATA del mando |
| `latch` (`nes_latch`) | Salida | Línea LATCH hacia el mando |
| `clock` (`nes_clk`) | Salida | Línea CLOCK hacia el mando |
| `buttons[7:0]` | Salida | Botones: `1` = presionado |
| `start_read` | Entrada |  |
| `ready` | Salida |  |

### 6.2 Diagrama de flujo

![Diagrama de flujo](DiagramaNES.drawio.png)

| Botón | Bit | Máscara |
|---|:-:|:-:|
| A | 0 | `0x01` |
| B | 1 | `0x02` |
| Select | 2 | `0x04` |
| Start | 3 | `0x08` |
| Arriba | 4 | `0x10` |
| Abajo | 5 | `0x20` |
| Izquierda | 6 | `0x40` |
| Derecha | 7 | `0x80` |

## 8. Verificación

### 8.1 Simulación

El testbench [`tb_nes_controller.v`](docs/testbench_1/tb_nes_controller.v) emula el chip del mando y prueba tres casos: A y Start, Derecha y B, y todos los botones. Para acelerar la simulación, el control se lee a 5 kHz en lugar de 60 Hz. Para ejecutarla:

```bash
cd docs/testbench_1
make sim
make wave
```

![Resultado del testbench](img/resultado1_testbench.png)

En la captura se ven los pulsos de LATCH, los 7 pulsos de CLOCK y el byte `10000010` (Derecha y B) en `buttons`. Más detalles en [`info.md`](docs/testbench_1/info.md).

### 8.2 Prueba en la FPGA

El módulo [`nes_uart_top.v`](docs/testbench_1/nes_uart_top.v) conecta el controlador con un transmisor UART (115200 baudios). Envía 10 veces por segundo una línea con una letra por botón (`A B S T U D L R`) y un guion si el botón está suelto. También saca los 8 botones por pines de la FPGA, para conectar LEDs.

Para construirlo y programarlo hacen falta Yosys, nextpnr-ecp5, ecppack y openFPGALoader:

```bash
cd docs/testbench_1
make
make prog
```


### 8.3 Verificación con analizador lógico

Se conectó un analizador lógico de 8 canales entre una consola NES real y su control, para comparar las señales con las del diseño. Los detalles y las dificultades por la diferencia de voltajes están en [`verificación_protocolo_comunicacion.md`](<docs/testbench_1/verificación_protocolo_comunicacion.md>).

## 9. Documentación adicional

| Documento | Contenido |
|---|---|
| [`def_tramas.md`](def_tramas.md) | Tramas, polaridad lógica y vectores de prueba |
| [`mapa_controlador_NES.md`](mapa_controlador_NES.md) | Orden de los bits y máscaras en C |
| [`verificacion_botones.md`](verificacion_botones.md) | Enmascaramiento, flancos y filtro de direcciones opuestas |
| [`docs/testbench_1/info.md`](docs/testbench_1/info.md) | Testbench y resultados de simulación |
| [`img/diagrama_general.drawio.png`](img/diagrama_general.drawio.png) | Flujo general de la consola |
| [`img/diagrama_logica_juegos.drawio.png`](img/diagrama_logica_juegos.drawio.png) | Lógica de los juegos |

## Autores

- Juana Valentina Saavedra
- Manuel Alejandro Velasco Marinez
