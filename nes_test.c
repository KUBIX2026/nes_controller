/*
 * nes_test.c - Prueba del control NES en minicom (minicom -b 57600 -D /dev/ttyUSB1)
 *
 * Usa la libreria del curso (femtorv32.h): printf / putchar salen por la UART del SoC.
 *
 * El periferico (peripheral_nes.v) solo da un registro de lectura, en NES_BASE + 0x04:
 *     bit 8     = data_disponible (la interrupcion de nes_notify, pulso de ~10 us
 *                 al terminar cada lectura del control, unas 60 veces por segundo)
 *     bits 7..0 = botones, 1 = presionado
 * Toda la logica (atender la interrupcion, comparar, imprimir) esta aqui, en C.
 */
#include "femtorv32.h"

#ifndef NES_BASE
#define NES_BASE     0x00420000u        /* 16'h0042 en el decodificador de SOC.v */
#endif
#define NES_REG      (*(volatile uint32_t *)(NES_BASE + 0x04))

#define NES_IRQ_BIT  0x100u             /* data_disponible */
#define NES_BTN_MASK 0x0FFu

static const char *const names[8] = {
    "A", "B", "Select", "Start", "Up", "Down", "Left", "Right"
};

static void print_bin8(unsigned int v)
{
    int i;
    for (i = 7; i >= 0; i--)
        putchar(((v >> i) & 1) ? '1' : '0');
}

/* Una linea con el registro: valor crudo, botones en binario y sus nombres. */
static void print_buttons(unsigned int reg)
{
    unsigned int b = reg & NES_BTN_MASK;
    int i, any = 0;

    printf("REG=0x%x  BTN=", reg);
    print_bin8(b);
    printf("  :");
    for (i = 0; i < 8; i++)
        if (b & (1u << i)) {
            printf(" %s", names[i]);
            any = 1;
        }
    if (!any)
        printf(" (ninguno)");
    printf("\n");
}

int main(void)
{
    unsigned int reg;
    unsigned int prev = 0xFFFFFFFFu;     /* fuerza imprimir la primera lectura */

    printf("\n== Prueba control NES ==\n");
    printf("Registro en 0x%x : bit8 = interrupcion, bits7..0 = botones\n", NES_BASE + 0x04);
    printf("Oprime botones del control...\n");

    for (;;) {
        reg = NES_REG;
        if (reg & NES_IRQ_BIT) {                    /* llego la interrupcion */
            if ((reg & NES_BTN_MASK) != prev) {     /* y cambio algun boton  */
                print_buttons(reg);
                prev = reg & NES_BTN_MASK;
            }
        }
    }
    return 0;
}
