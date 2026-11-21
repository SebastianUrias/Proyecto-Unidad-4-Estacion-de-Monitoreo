INCLUDE c:\Users\sebas\.antigravity-ide\extensions\istareatscreens.masm-runner-1.0.0-universal\native\irvine\Irvine32.inc

GetLogicalDrives PROTO

GetFileAttributesA PROTO,
    lpFileName: PTR BYTE

GetPrivateProfileStringA PROTO,
    lpAppName:PTR BYTE,
    lpkeyName:PTR BYTE,
    lpDefault:PTR BYTE,
    lpReturnedString:PTR BYTE,
    nSize:DWORD,
    lpFileName:PTR BYTE

GetPrivateProfileIntA PROTO,
    lpAppName:PTR BYTE,
    lpkeyName:PTR BYTE,
    nDefault:DWORD,
    lpFileName:PTR BYTE

INVALID_FILE_ATTRIBUTES EQU 0FFFFFFFFh
ESPERA_MONTAJE_MS EQU 250

; el intervalo de revision
INTERVALO_SONDEO EQU 300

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

; Limpia el renglon y aplica color para imprimir mensajes mas compuestos
mPrepararLineaColor MACRO color
    call LimpiarLineaEstado
    mov eax, color
    call SetTextColor
ENDM    

; Limpia el renglon y muestra un mensaje fijo con el color indicado
mMostrarEstado MACRO color, mensaje
    mov eax, color
    mov edx, OFFSET mensaje
    call MostrarEstado
ENDM

; Rempleza la 'X' inicial de las tres rutas con la letra detectada
mAsignarLetrasRutas MACRO letraReg
    mov rutaSensorIni, letraReg
    mov rutaLecturasCsv, letraReg
    mov rutaResultadosCsv, letraReg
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
mascaraAnterior DWORD 0
mascaraActual DWORD 0
nuevasUnidades DWORD 0
bitUnidadActiva DWORD 0
letraUnidad BYTE 0
; rutas dinamicas
rutaSensorIni BYTE "X:\sensor.ini", 0
rutaLecturasCsv BYTE "X:\lecturas.csv", 0
rutaResultadosCsv BYTE "X:\resultados.csv", 0 

; seccion y claves de sensor.ini
iniSeccion BYTE "sensor", 0
iniClaveSitio BYTE "SITIO", 0
iniClaveInterv BYTE "INTERVALO_MS", 0
cadenaVacia BYTE 0

; Valores leidos de sensor.ini
nombreSitio BYTE 64 dup(0)
intervaloMS DWORD 0
.code
main PROC
    call Clrscr

    ; Registrar ls unidades que ya existen al iniciar el programa
    INVOKE GetLogicalDrives
    mov mascaraAnterior, eax

bucleEspera:
    mMostrarEstado COLOR_ESPERA, msgEsperando

sondearUSB:
    INVOKE Sleep, INTERVALO_SONDEO
    call DetectarNuevaUnidad
    cmp al, 0
    je sondearUSB

    ; mostrar la letra de la unidad detectada
    mPrepararLineaColor COLOR_DETECTADA
    mov edx, OFFSET msgDetectada
    call WriteString
    mov edx, OFFSET nombreSitio
    call WriteString
    ; Mantener el estado hasta que se retire la memoria
    call EsperarRetiroUSB
    jmp bucleEspera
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


; Compara getlogicaldrives contra mascaraAnterior
; si aparece una unidad nueva, guarda bitUnidadActiva y 
; letraUnidad y retorna la letra en AL, si no AL = 0
DetectarNuevaUnidad PROC USES ebx ecx edx
    INVOKE GetLogicalDrives
    mov mascaraActual, eax

    ; nuevasUnidades = mascaraActual and (not mascaraAnterior)
    mov edx, mascaraAnterior
    not edx
    and eax, edx
    mov nuevasUnidades, eax

    ; Actua;izar mascara conocida
    mov eax, mascaraActual
    mov mascaraAnterior, eax

    cmp nuevasUnidades, 0
    je noHayNueva

    ; pausa mientras windows monta el volumen USB
    INVOKE Sleep, ESPERA_MONTAJE_MS


    ; Buscar una unidad nueva que tenga sensor.ini valido
    mov ebx, 1
    xor ecx, ecx

buscarBit:
    test nuevasUnidades, ebx
    jz siguienteBit

    mov eax,ecx
    add al, 'A'
    call CargarPerfilSensor
    cmp eax, 1
    je encontrada

siguienteBit:
    shl ebx, 1
    inc ecx
    cmp ecx, 26
    jb buscarBit

noHayNueva:
    ; AL = 0
    xor eax, eax
    ret

encontrada:
    mov bitUnidadActiva, ebx
    mov eax, ecx
    ; se convierte el indice a letra ASCII
    add al, 'A'
    mov letraUnidad, al
    ret
DetectarNuevaUnidad ENDP

CargarPerfilSensor PROC USES ecx edx
    mAsignarLetrasRutas al

    ; comprobar que X:\sensor.ini existe y no sea carpeta
    INVOKE GetFileAttributesA, OFFSET rutaSensorIni
    cmp eax, INVALID_FILE_ATTRIBUTES
    je perfilInvalido
    test eax, FILE_ATTRIBUTE_DIRECTORY
    jnz perfilInvalido

    ; leer sitio de sensor
    INVOKE GetPrivateProfileStringA,
        OFFSET iniSeccion,
        OFFSET iniClaveSitio,
        OFFSET cadenaVacia,
        OFFSET nombreSitio,
        SIZEOF nombreSitio,
        OFFSET rutaSensorIni
    cmp eax, 0
    je perfilInvalido

    ; leer intervalo ms de sensor
    INVOKE GetPrivateProfileIntA,
        OFFSET iniSeccion,
        OFFSET iniClaveInterv,
        0,
        OFFSET rutaSensorIni
    cmp eax, 0
    jle perfilInvalido
    mov intervaloMS, eax

    mov eax, 1
    ret

perfilInvalido:
    xor eax, eax
    ret    
CargarPerfilSensor ENDP

; Bloquea hasta que el bit de bitUnidadActiva vuelve a 0 
EsperarRetiroUSB PROC USES eax ecx edx
esperandoRetiro:
    INVOKE Sleep, INTERVALO_SONDEO
    INVOKE GetLogicalDrives
    test eax, bitUnidadActiva
    jnz esperandoRetiro
    
    ; actualizar mascara y limpiar estado de unidad activa
    mov mascaraAnterior, eax
    mov bitUnidadActiva, 0
    mov letraUnidad, 0
    ret
EsperarRetiroUSB ENDP
end main