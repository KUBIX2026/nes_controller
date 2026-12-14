#include <femtostdlib.h>
#include "libfemtorv/include/peripheral_registers.h"

/* La interrupcion llega al terminar cada lectura del control (cada 16,6 ms):
 * sirve tambien como base de tiempo para la repeticion automatica. */
#define REPEAT_DELAY  30u   /* ~500 ms hasta la primera repeticion */
#define REPEAT_RATE   6u    /* ~100 ms entre repeticiones */

#define MSTATUS_MIE   8u    /* habilitacion global de interrupciones */

/* Botones por informar: los escribe la ISR y los consume main. */
static volatile uint8_t pending;

static inline void irq_enable(void)
{
    __asm__ volatile ("csrsi mstatus, %0" :: "i"(MSTATUS_MIE) : "memory");
}

static inline void irq_disable(void)
{
    __asm__ volatile ("csrci mstatus, %0" :: "i"(MSTATUS_MIE) : "memory");
}

/* Una ejecucion por cada lectura completa del control.
 * - Transicion 0->1: se anota de inmediato y se arma REPEAT_DELAY.
 * - Boton mantenido: al vencer el plazo se anota de nuevo todo lo que siga
 *   presionado y se repite cada REPEAT_RATE.
 * - Soltar el control detiene las repeticiones. */
__attribute__((interrupt("machine"), aligned(4)))
static void nes_isr(void)
{
    static uint8_t previous;
    static uint8_t ticks;       /* lecturas que faltan para repetir */
    uint8_t current = hw_nes_buttons();
    uint8_t pressed = (uint8_t)(current & (uint8_t)~previous);

    if (pressed) {
        ticks = REPEAT_DELAY;
    } else if (current && --ticks == 0u) {
        pressed = current;
        ticks = REPEAT_RATE;
    }

    previous = current;
    pending |= pressed;
}

static void report_pressed(uint8_t pressed)
{
    if (pressed & NES_BUTTON_A)
        print_string("A\r\n");
    if (pressed & NES_BUTTON_B)
        print_string("B\r\n");
    if (pressed & NES_BUTTON_SELECT)
        print_string("Select\r\n");
    if (pressed & NES_BUTTON_START)
        print_string("Start\r\n");
    if (pressed & NES_BUTTON_UP)
        print_string("Up\r\n");
    if (pressed & NES_BUTTON_DOWN)
        print_string("Down\r\n");
    if (pressed & NES_BUTTON_LEFT)
        print_string("Left\r\n");
    if (pressed & NES_BUTTON_RIGHT)
        print_string("Right\r\n");
}

int main(void)
{
    print_string("\r\nNES: prueba de pulsaciones\r\n");
    print_string("Presione un boton del control.\r\n");

    __asm__ volatile ("csrw mtvec, %0" :: "r"(nes_isr));
    irq_enable();

    /* La UART bloquea a main, pero no a la ISR: lo que se pulse durante un
     * envio queda en pending. Varias pulsaciones del mismo boton durante un
     * envio se informan como una sola. */
    for (;;) {
        uint8_t pressed;

        irq_disable();          /* leer y borrar sin que la ISR intervenga */
        pressed = pending;
        pending = 0u;
        irq_enable();

        report_pressed(pressed);
    }
}
