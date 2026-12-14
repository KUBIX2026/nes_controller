#include <femtorv32.h>
#include "include/peripheral_registers.h"

/* offset: NES_BUTTONS o NES_DONE, expresados en bytes.
 * Se divide entre 4 porque el puntero es de uint32_t: nes[1] avanza 4 bytes. */
uint32_t hw_nes_read(uint32_t offset)
{
    volatile uint32_t *nes = (volatile uint32_t *)NES_BASE;

    return nes[offset / 4];
}

/* Emite una escritura de bus de 32 bits. El hardware actual la ignora;
 * no cambia los botones y no reconoce la interrupcion. */
void hw_nes_write(uint32_t offset, uint32_t value)
{
    volatile uint32_t *nes = (volatile uint32_t *)NES_BASE;

    nes[offset / 4] = value;
}

uint8_t hw_nes_buttons(void)
{
    volatile uint32_t *nes = (volatile uint32_t *)NES_BASE;

    return (uint8_t)(nes[NES_BUTTONS / 4] & NES_BUTTONS_MASK);
}

uint8_t hw_nes_done(void)
{
    volatile uint32_t *nes = (volatile uint32_t *)NES_BASE;

    return (uint8_t)(nes[NES_DONE / 4] & NES_DONE_MASK);
}
