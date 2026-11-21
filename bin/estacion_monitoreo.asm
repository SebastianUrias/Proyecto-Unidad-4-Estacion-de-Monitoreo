INCLUDE c:\Users\sebas\.antigravity-ide\extensions\istareatscreens.masm-runner-1.0.0-universal\native\irvine\Irvine32.inc
FILA_ESTADO EQU 0
COLOR_ESPERA EQU lightGray + (black * 16)
COLOR_DETECTADA EQU cyan + (black * 16)
COLOR_LEYENDO EQU white + (blue * 16)
COLOR_LECTURA EQU lightGreen + (black *16)
COLOR_FINAL EQU lightGreen + (black * 16)
COLOR_ERROR EQU lightRed + (black * 16)

; Ubica el cursor al inicio del renglon de estado
mIrAEstado MACRO
    mov dh, FILA_ESTADO
    mov dl, 0
    call Gotoxy
ENDM

; Limpia el renglon y muestra un mensaje fijo con el color indicado
mMostrarEstado MACRO color, mensaje
    mov eax, color
    mov edx, OFFSET mensaje
    call MostrarEstado
ENDM

.data
lineaBlanca BYTE 78 DUP(' '), 0
msgEsperando BYTE "Esperando memoria USB...", 0
msgDetectada   BYTE "USB detectada: ", 0
msgLeyendo     BYTE "Leyendo archivo...", 0
msgLecturaPref BYTE "Lectura ", 0
msgDosPuntos   BYTE ": ", 0
msgUnidadC     BYTE " C", 0
msgFinal       BYTE "Proceso terminado. Puede retirar la USB.", 0
msgErrAbrir    BYTE "Error al abrir lecturas.csv", 0
msgErrEscribir BYTE "Error al escribir resultados.csv", 0
.code
main PROC
    call Clrscr
    mMostrarEstado COLOR_ESPERA, msgEsperando
    INVOKE Sleep, 1000
    mMostrarEstado COLOR_LEYENDO, msgLeyendo
    INVOKE Sleep, 1000
    mMostrarEstado COLOR_FINAL, msgFinal
    INVOKE Sleep, 1000
    mMostrarEstado COLOR_ERROR, msgErrAbrir
    INVOKE Sleep, 1000
    ; Restaurar color gris sobre negro al terminar la prueba
    mov eax, COLOR_ESPERA
    call SetTextColor
    call Crlf
    exit
main ENDP

; Borra el renglon completo con fondo negro, elimina caractares sobrantes
; y el fondo azul de "Leyendo" y deja el cursor en (0, FILA_ESTADO)
LimpiarLineaEstado PROC USES EAX EDX
    mov eax, COLOR_ESPERA
    call SetTextColor
    mIrAEstado
    mov edx, OFFSET lineaBlanca
    call WriteString
    mIrAEstado
    ret
LimpiarLineaEstado ENDP

MostrarEstado PROC USES EAX EDX
    call LimpiarLineaEstado
    call SetTextColor
    call WriteString
    ret
MostrarEstado ENDP
end main