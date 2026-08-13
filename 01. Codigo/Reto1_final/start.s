        .syntax unified
        .cpu    cortex-m4
        .thumb
        .global _start
        .text

/* ---- Direcciones ---- */
        .equ RCC_BASE,          0x40023800
        .equ RCC_AHB1ENR,       0x30
        .equ EN_GPIOD,          (1 << 3)
        .equ EN_GPIOE,          (1 << 4)

        .equ GPIOD_BASE,        0x40020C00
        .equ GPIOE_BASE,        0x40021000
        .equ GPIO_MODER,        0x00
        .equ GPIO_OTYPER,       0x04
        .equ GPIO_PUPDR,        0x0C
        .equ GPIO_IDR,          0x10
        .equ GPIO_ODR,          0x14

        .equ SYSTICK_BASE,      0xE000E010
        .equ SYST_CSR,          0x00
        .equ SYST_RVR,          0x04
        .equ SYST_CVR,          0x08
        .equ SYST_RELOAD_1MS,   15999

/* ---- Ajustes del juego ---- */
        .equ STEP_MS,           100
        .equ DEBOUNCE_MS,       30
        .equ WIN_BLINK_MS,      200
        .equ LOSE_FREEZE_MS,    2000
        .equ TARGET_LED,        3      /* LED objetivo (central) */
        .equ NUM_LEDS,          8

        .align 2
COL_MAP:        .byte 0, 1, 2, 3, 4, 5, 6, 7
        .align 2

/* ===================================================================
 *  Inicializacion
 * =================================================================== */
        .thumb_func
_start:
        /* Reloj de GPIOD y GPIOE */
        LDR   R0, =RCC_BASE
        LDR   R1, [R0, #RCC_AHB1ENR]
        ORR   R1, R1, #(EN_GPIOD | EN_GPIOE)
        STR   R1, [R0, #RCC_AHB1ENR]
        LDR   R1, [R0, #RCC_AHB1ENR]     /* dummy read */

        /* PD0..PD7 = salida push-pull, sin pull */
        LDR   R0, =GPIOD_BASE
        LDR   R1, [R0, #GPIO_MODER]
        LDR   R2, =0xFFFF0000
        AND   R1, R1, R2
        LDR   R2, =0x00005555
        ORR   R1, R1, R2
        STR   R1, [R0, #GPIO_MODER]
        LDR   R1, [R0, #GPIO_OTYPER]
        LDR   R2, =0xFFFFFF00
        AND   R1, R1, R2
        STR   R1, [R0, #GPIO_OTYPER]
        LDR   R1, [R0, #GPIO_PUPDR]
        LDR   R2, =0xFFFF0000
        AND   R1, R1, R2
        STR   R1, [R0, #GPIO_PUPDR]

        /* PE3 = entrada con pull-up (boton K1 de la placa) */
        LDR   R0, =GPIOE_BASE
        LDR   R1, [R0, #GPIO_MODER]
        LDR   R2, =0xFFFFFF3F         /* limpia bits[7:6] = PE3 -> entrada */
        AND   R1, R1, R2
        STR   R1, [R0, #GPIO_MODER]
        LDR   R1, [R0, #GPIO_PUPDR]
        LDR   R2, =0xFFFFFF3F         /* limpia bits[7:6] */
        AND   R1, R1, R2
        ORR   R1, R1, #0x40           /* 01 en bits[7:6] = pull-up en PE3 */
        STR   R1, [R0, #GPIO_PUPDR]

        /* SysTick a 1 ms */
        LDR   R0, =SYSTICK_BASE
        MOV   R1, #0
        STR   R1, [R0, #SYST_CSR]
        LDR   R1, =SYST_RELOAD_1MS
        STR   R1, [R0, #SYST_RVR]
        MOV   R1, #0
        STR   R1, [R0, #SYST_CVR]
        MOV   R1, #0x5                 
        STR   R1, [R0, #SYST_CSR]

        BL    leds_off

        /* Estado inicial (en registros) */
        MOV   R4, #0                    /* cronometro   */
        MOV   R5, #0                    /* posicion = 0 */
        MOV   R6, #1                    /* direccion +1 */
        MOV   R7, #0                    /* ultimo paso  */

/* ===================================================================
 *  Bucle principal
 * =================================================================== */
loop:
        /* --- Cronometro:  --- */
        LDR   R0, =SYSTICK_BASE
        LDR   R1, [R0, #SYST_CSR]       /* leerlo borra la bandera */
        LSR   R1, R1, #16               /* bit 16 = COUNTFLAG      */
        AND   R1, R1, #1
        ADD   R4, R4, R1                /* R4 += (0 o 1)           */

        /* --- Mostrar el LED actual --- */
        MOV   R0, R5
        BL    show_led

        /* --- Avanzar el barrido --- */
        SUB   R0, R4, R7
        CMP   R0, #STEP_MS
        BLT   read_btn
        MOV   R7, R4                    /* ultimo paso = ahora */
        ADD   R5, R5, R6                /* posicion += direccion */
        CMP   R5, #(NUM_LEDS - 1)
        BLT   chk_low
        MOV   R5, #(NUM_LEDS - 1)       /* tope arriba (7)  */
        MVN   R6, #0                    /* direccion = -1   */
        B     read_btn
chk_low:
        CMP   R5, #0
        BGT   read_btn
        MOV   R5, #0                    /* tope abajo (0)   */
        MOV   R6, #1                    /* direccion = +1   */

read_btn:
        /* --- Leer boton (PE3, activo en bajo) --- */
        LDR   R0, =GPIOE_BASE
        LDR   R1, [R0, #GPIO_IDR]
        LSR   R1, R1, #3                /* baja el bit de PE3 a la posicion 0 */
        AND   R1, R1, #1
        CMP   R1, #0
        BNE   loop                      /* alto = no presionado -> seguir */

        /* Antirrebote: esperar 30 ms y volver a mirar */
        MOV   R0, #DEBOUNCE_MS
        BL    wait_ms
        LDR   R0, =GPIOE_BASE
        LDR   R1, [R0, #GPIO_IDR]
        LSR   R1, R1, #3
        AND   R1, R1, #1
        CMP   R1, #0
        BNE   loop                      /* (rebote) -> ignorar */

        /* Pulsacion valida: */
        CMP   R5, #TARGET_LED
        BEQ   do_win

        /* --- FALLO: --- */
        MOV   R0, R5
        BL    show_led
        MOV   R0, #LOSE_FREEZE_MS
        BL    wait_ms
        B     restart

do_win:
        /* --- ACIERTO: --- */
        BL    leds_on
        MOV   R0, #WIN_BLINK_MS
        BL    wait_ms
        BL    leds_off
        MOV   R0, #WIN_BLINK_MS
        BL    wait_ms

        BL    leds_on
        MOV   R0, #WIN_BLINK_MS
        BL    wait_ms
        BL    leds_off
        MOV   R0, #WIN_BLINK_MS
        BL    wait_ms

        BL    leds_on
        MOV   R0, #WIN_BLINK_MS
        BL    wait_ms
        BL    leds_off
        MOV   R0, #WIN_BLINK_MS
        BL    wait_ms

restart:
        BL    leds_off
        MOV   R5, #0                    /* posicion = 0     */
        MOV   R6, #1                    /* direccion = +1   */
        MOV   R7, R4                    /* reiniciar conteo */
release:
        /* Esperar a que suelte el boton antes de reanudar */
        LDR   R0, =GPIOE_BASE
        LDR   R1, [R0, #GPIO_IDR]
        LSR   R1, R1, #3
        AND   R1, R1, #1
        CMP   R1, #0
        BEQ   release
        B     loop

        .thumb_func
show_led:
        PUSH  {R0, R1, R2, R3}
        LDR   R3, =COL_MAP
        LDRB  R0, [R3, R0]             /* R0 = pin fisico real (0..7) */
        MOV   R2, #1
        LSL   R2, R2, R0                /* 1 << pin_real          */
        MVN   R2, R2                    /* ese bit 0, resto 1     */
        LDR   R3, =GPIOD_BASE
        LDR   R1, [R3, #GPIO_ODR]
        ORR   R1, R1, #0xFF             /* los 8 apagados (todos alto) */
        AND   R1, R1, R2                /* baja solo el bit del LED    */
        STR   R1, [R3, #GPIO_ODR]
        POP   {R0, R1, R2, R3}
        BX    LR

/* leds_off: apaga los 8 (activo en bajo -> todos en alto) */
        .thumb_func
leds_off:
        PUSH  {R0, R1}
        LDR   R0, =GPIOD_BASE
        LDR   R1, [R0, #GPIO_ODR]
        ORR   R1, R1, #0xFF
        STR   R1, [R0, #GPIO_ODR]
        POP   {R0, R1}
        BX    LR

/* leds_on: enciende los 8 (activo en bajo -> todos en bajo) */
        .thumb_func
leds_on:
        PUSH  {R0, R1}
        LDR   R0, =GPIOD_BASE
        LDR   R1, [R0, #GPIO_ODR]
        BIC   R1, R1, #0xFF
        STR   R1, [R0, #GPIO_ODR]
        POP   {R0, R1}
        BX    LR

/* wait_ms: espera R0 milisegundos contando banderas de SysTick (polling) */
        .thumb_func
wait_ms:
        PUSH  {R0, R1, R2}
        MOV   R2, R0                    /* ms restantes */
wm_loop:
        CMP   R2, #0
        BEQ   wm_end
wm_poll:
        LDR   R0, =SYSTICK_BASE
        LDR   R1, [R0, #SYST_CSR]
        LSR   R1, R1, #16
        AND   R1, R1, #1               /* ¿completo otro 1 ms? */
        CMP   R1, #0
        BEQ   wm_poll
        SUB   R2, R2, #1
        B     wm_loop
wm_end:
        POP   {R0, R1, R2}
        BX    LR

        .end

