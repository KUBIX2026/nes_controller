#include <femtostdlib.h>
#include "libfemtorv/include/peripheral_registers.h"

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
    uint8_t previous = 0u;

    print_string("\r\nNES: prueba de pulsaciones\r\n");
    print_string("Presione un boton del control.\r\n");

    /* Sondeo del estado persistente (NES_BUTTONS); NES_DONE es un pulso de
     * ~10 us y no se espera aqui. Cada boton tiene su propio bit, por lo que
     * se distinguen sin ambiguedad. Se informa la transicion 0->1; un boton
     * mantenido no repite el mensaje. Los mensajes UART bloquean: una
     * pulsacion completa durante su envio puede perderse. No se habilitan
     * interrupciones en esta prueba basica. */
    for (;;) {
        uint8_t current = hw_nes_buttons();
        uint8_t pressed = (uint8_t)(current & (uint8_t)~previous);

        previous = current;
        report_pressed(pressed);
    }
}
