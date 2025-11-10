;======================================================
; LM35 Temperature Control + Software UART Transmission
; PIC18F4520 Assembly Language
;======================================================
; Temperature ranges:
; >40°C ? LED blink
; >45°C ? LED + Buzzer blink
; >50°C ? Fan ON + LED + Buzzer blink
;
; Transmits temperature serially bit-by-bit via RC7
;======================================================

        LIST P=18F4520
        INCLUDE <P18F4520.INC>

;======================== CONFIGURATION ========================
        CONFIG  OSC = HS
        CONFIG  WDT = OFF
        CONFIG  LVP = OFF
        CONFIG  PBADEN = OFF

;======================== VARIABLES ============================
        CBLOCK  0x20
        ADC_H
        ADC_L
        TEMP_VAL
        COUNT
        BIT_COUNT
        TEMP_SEND
        ENDC

;======================== PIN DEFINITIONS ======================
LED         EQU 0       ; RC0
BUZZER      EQU 1       ; RC1
FAN         EQU 2       ; RC2
TX_SOFT     EQU 7       ; RC7 (Software UART TX output)

;======================== RESET VECTOR =========================
        ORG     0x00
        GOTO    MAIN

;======================== SUBROUTINES ==========================

;------------------------------------------------------
; DELAY_MS – Basic software delay (~1ms)
;------------------------------------------------------
DELAY_MS
        MOVLW   D'255'
        MOVWF   COUNT
D1      DECFSZ  COUNT, F
        GOTO    D1
        RETURN

;------------------------------------------------------
; BIT_DELAY – Short delay between serial bits (~104 µs)
; Adjust for desired baud rate
;------------------------------------------------------
BIT_DELAY
        MOVLW   D'25'
BD1     DECFSZ  WREG, F
        GOTO    BD1
        RETURN

;------------------------------------------------------
; ADC INITIALIZATION
;------------------------------------------------------
ADC_INIT
        CLRF    ADCON1
        MOVLW   B'00000001'        ; AN0 channel, ADC ON
        MOVWF   ADCON0
        MOVLW   B'00001110'        ; Right justify, Fosc/64
        MOVWF   ADCON2
        RETURN

;------------------------------------------------------
; ADC READ (AN0)
;------------------------------------------------------
ADC_READ
        BSF     ADCON0, GO         ; Start conversion
WAIT_ADC
        BTFSC   ADCON0, GO
        GOTO    WAIT_ADC
        MOVF    ADRESH, W
        MOVWF   ADC_H
        MOVF    ADRESL, W
        MOVWF   ADC_L
        RETURN

;------------------------------------------------------
; BLINK LED
;------------------------------------------------------
BLINK_LED
        BSF     PORTC, LED
        CALL    DELAY_MS
        BCF     PORTC, LED
        CALL    DELAY_MS
        RETURN

;------------------------------------------------------
; BLINK LED + BUZZER
;------------------------------------------------------
BLINK_LED_BUZZER
        BSF     PORTC, LED
        BSF     PORTC, BUZZER
        CALL    DELAY_MS
        BCF     PORTC, LED
        BCF     PORTC, BUZZER
        CALL    DELAY_MS
        RETURN

;------------------------------------------------------
; SOFTWARE UART TRANSMIT (Serialize using RRF)
;------------------------------------------------------
SEND_SERIAL
        ; Send Start Bit (0)
        BCF     PORTC, TX_SOFT
        CALL    BIT_DELAY

        ; Copy data to TEMP_SEND
        MOVF    TEMP_VAL, W
        MOVWF   TEMP_SEND

        ; Send 8 Data Bits (LSB first)
        MOVLW   D'8'
        MOVWF   BIT_COUNT
TX_LOOP
        RRF     TEMP_SEND, F          ; Rotate Right (LSB ? Carry)
        BTFSC   STATUS, C
        BSF     PORTC, TX_SOFT        ; Send '1'
        BTFSS   STATUS, C
        BCF     PORTC, TX_SOFT        ; Send '0'
        CALL    BIT_DELAY
        DECFSZ  BIT_COUNT, F
        GOTO    TX_LOOP

        ; Send Stop Bit (1)
        BSF     PORTC, TX_SOFT
        CALL    BIT_DELAY
        RETURN

;======================== MAIN PROGRAM =========================
MAIN
        CLRF    PORTC
        CLRF    LATC
        MOVLW   0x00
        MOVWF   TRISC              ; PORTC = outputs
        MOVLW   0x01
        MOVWF   TRISA              ; RA0 input (LM35)

        CALL    ADC_INIT

MAIN_LOOP
        CALL    ADC_READ

        ; Simplified temperature conversion
        MOVF    ADC_H, W
        MOVWF   TEMP_VAL

        ;====================
        ; SERIAL TRANSMIT
        ;====================
        CALL    SEND_SERIAL

        ;====================
        ; TEMPERATURE CONTROL
        ;====================
        MOVLW   D'50'              ; >50°C
        CPFSGT  TEMP_VAL
        GOTO    CHECK_45
        BSF     PORTC, FAN
        CALL    BLINK_LED_BUZZER
        GOTO    MAIN_LOOP

CHECK_45
        MOVLW   D'45'
        CPFSGT  TEMP_VAL
        GOTO    CHECK_40
        BCF     PORTC, FAN
        CALL    BLINK_LED_BUZZER
        GOTO    MAIN_LOOP

CHECK_40
        MOVLW   D'40'
        CPFSGT  TEMP_VAL
        GOTO    NORMAL
        BCF     PORTC, FAN
        BCF     PORTC, BUZZER
        CALL    BLINK_LED
        GOTO    MAIN_LOOP

NORMAL
        BCF     PORTC, FAN
        BCF     PORTC, LED
        BCF     PORTC, BUZZER
        GOTO    MAIN_LOOP

        END
