# Periférico NES (peripheral_nes) en FemtoRV32 — Tang Nano 9K

Base `0x00490000`, `cs[10]` (11 bits de chip-select; las asignaciones anteriores no cambian).
Archivo `rtl/SOC.v`: puertos `nes_latch`, `nes_clock`, `nes_data`; instancia `nes0`;
decodificador `16'h0049`; entrada del mux `nes_dout`; `cpu_interrupt_request` incluye
`nes_interrupt_request`.

| Registro | Offset | Dirección | Bits | Permiso | Reset | Efecto |
|---|---:|---:|---|---|---|---|
| NES_BUTTONS | 0x10 | 0x00490010 | [7:0] A,B,Select,Start,Up,Down,Left,Right (1 = presionado) | R | 0 | Persistente; se actualiza al terminar cada lectura del control (~60 Hz). |
| NES_DONE | 0x14 | 0x00490014 | [0] data_disponible | R | 0 | Pulso de DAV_CYCLES = CLK_HZ/100000 ciclos (270 a 27 MHz, ~10 µs). No persistente. |

- Escrituras ignoradas; no reconocen la interrupción. Otros offsets leen 0.
- Solo se decodifica `mem_addr[4:0]`: 0x30, 0x34, … repiten 0x10 y 0x14.
- La interrupción es `ready`: un pulso de 1 ciclo al terminar cada lectura (~60 Hz), haya
  cambiado o no algún botón. No depende del chip-select. La CPU memoriza la petición, así
  que la ISR se ejecuta una vez por lectura. `NES_DONE` sigue siendo el pulso ensanchado.
- `test_nes.c` usa interrupciones: define `mtvec`, habilita `mstatus` (MIE) y la ISR lee
  `NES_BUTTONS`, detecta pulsaciones y lleva la repetición automática. `main` solo imprime.
  La ISR no distingue el origen: PS/2 y la entrada externa comparten la misma línea de CPU.
- Pines (`rtl/nes_tang_nano_9k.cst`): latch 25, clock 26, data 27 (pull-up), UART TX 17 / RX 18.
  El control NES es de 5 V; la FPGA es de 3,3 V: usar adaptación de nivel.

## Flujo (desde `rtl/`)
- `make sim_nes` — testbench `cores/nes/perip_nes_TB.v` (CLK_FREQ = 1 MHz).
- `make build_tang_nano_9k_nes` — firmware `nes_firmware`, síntesis, ruteo y `.fs` en `build/nano9k_nes/`.
- `make configure_tang_nano_9k_nes` — igual y además carga SRAM (solo con autorización).
