/*
 * nes_test.c - Prueba del control NES desde C (sin carpeta firmware ni libfemtorv)
 *
 * Salida por la UART del SoC (57600 8N1):   minicom -b 57600 -D /dev/ttyUSB1
 *
 * El hardware solo entrega UN registro de lectura (direccion NES_BASE):
 *     bit 8     = data_disponible (la interrupcion de nes_notify, pulso de ~10 us
 *                 al terminar cada lectura del control, unas 60 veces por segundo)
 *     bits 7..0 = botones, 1 = presionado
 * Toda la logica (atender la interrupcion, comparar con la lectura anterior,
 * imprimir) esta aqui, en C. Solo RV32I: sin multiplicacion ni division.
 */

#ifndef NES_BASE
#define NES_BASE     0x00420000u   /* debe coincidir con 16'h0042 en el decodificador de SOC.v */
#endif

#ifdef HOST_TEST
#include "host_mock.h"             /* prueba en el PC con perifericos simulados */
#else
#define RD32(a)      (*(volatile unsigned int *)(a))
#define WR32(a, v)   (*(volatile unsigned int *)(a) = (v))
#define FOREVER      for (;;)
#endif

/* ---------------- UART del SoC (peripheral_uart) ---------------- */
#define UART_BASE      0x00400000u
#define UART_DATA      (UART_BASE + 0x08)
#define UART_CONTROL   (UART_BASE + 0x10)
#define UART_TX_WRITE  0x001
#define UART_TX_BUSY   0x200

/* ---------------- Registro del NES ---------------- */
#define NES_REG        (NES_BASE)
#define NES_IRQ_BIT    0x100u      /* data_disponible */
#define NES_BTN_MASK   0x0FFu

static const char *const names[8] = {
    "A", "B", "Select", "Start", "Up", "Down", "Left", "Right"
};

/* ---------------- Impresion por la UART ---------------- */
static void put_char(int c)
{
    WR32(UART_DATA, (unsigned int)c);
    WR32(UART_CONTROL, UART_TX_WRITE);
    WR32(UART_CONTROL, 0);
    while (RD32(UART_CONTROL) & UART_TX_BUSY)
        ;
}

static void put_str(const char *s)
{
    while (*s)
        put_char(*s++);
}

static void put_hex(unsigned int v, int digits)
{
    int i;
    for (i = (digits - 1) * 4; i >= 0; i -= 4)
        put_char("0123456789ABCDEF"[(v >> i) & 0xF]);
}

static void put_bin8(unsigned int v)
{
    int i;
    for (i = 7; i >= 0; i--)
        put_char(((v >> i) & 1) ? '1' : '0');
}

/* Una linea con el registro: valor crudo, botones en binario y nombres. */
static void print_buttons(unsigned int reg)
{
    unsigned int b = reg & NES_BTN_MASK;
    int i, any = 0;

    put_str("REG=0x");  put_hex(reg, 3);
    put_str("  BTN=");  put_bin8(b);
    put_str("  :");
    for (i = 0; i < 8; i++) {
        if (b & (1u << i)) {
            put_char(' ');
            put_str(names[i]);
            any = 1;
        }
    }
    if (!any)
        put_str(" (ninguno)");
    put_str("\r\n");
}

int main(void)
{
    unsigned int reg;
    unsigned int prev = 0;

    put_str("\r\n=== Prueba control NES (C) ===\r\n");
    put_str("Registro NES en 0x");  put_hex(NES_REG, 8);
    put_str("  (bit 8 = interrupcion, bits 7..0 = botones)\r\n");
    put_str("Bits: [0]=A [1]=B [2]=Select [3]=Start [4]=Up [5]=Down [6]=Left [7]=Right\r\n");
    put_str("Presiona botones...\r\n");

    FOREVER {
        reg = RD32(NES_REG);
        if (reg & NES_IRQ_BIT) {                 /* llego la interrupcion (lectura nueva) */
            if ((reg & NES_BTN_MASK) != prev) {  /* imprime solo si cambiaron */
                print_buttons(reg);
                prev = reg & NES_BTN_MASK;
            }
        }
    }
    return 0;
}
