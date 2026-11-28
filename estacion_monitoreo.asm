INCLUDE Irvine32.inc
OPTION CASEMAP:NONE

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

; Procedimientos exportados para el coordinador en C (STDCALL)
InicializarEstacion PROTO STDCALL
MostrarEstadoCodigo PROTO STDCALL, codigoEstado:DWORD
DetectarNuevaUnidad PROTO STDCALL
AbrirYLeerCSV PROTO STDCALL
ProcesarLecturasCSV PROTO STDCALL
GuardarResultadosCSV PROTO STDCALL
EsperarRetiroUSB PROTO STDCALL

; Codigos de estado compartidos con main.c
ESTADO_ESPERA         EQU 1
ESTADO_DETECTADA      EQU 2
ESTADO_LEYENDO        EQU 3
ESTADO_FINAL          EQU 4
ESTADO_ERROR_ABRIR    EQU 5
ESTADO_ERROR_ESCRIBIR EQU 6

; el equivalente al -1, si al leer el archivo no existe se regresa un -1 y utilizo esto para comparar dicho caso
INVALID_FILE_ATTRIBUTES EQU 0FFFFFFFFh
ESPERA_MONTAJE_MS EQU 250

; el intervalo de revision
INTERVALO_SONDEO EQU 300

PAUSA_ESTADO_MS EQU 1000
; MAXIMO DE BYTES A LEER EN EL ARCHIVO lecturas.csv
TAM_BUFFER_CSV EQU 16384
; maximo de caracteres por linea del csv
TAM_LINEA EQU 64

; espacio para el archivo resultados
TAM_BUFFER_RES EQU 32768

; soporte multi-sensor: sensor.ini + sensor0.ini..sensor9.ini
MAX_SENSORES      EQU 11
TAM_SITIO         EQU 64
INDICE_DIGITO_INI EQU 9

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

; Reemplaza la 'X' inicial de las rutas con la letra detectada
mAsignarLetrasRutas MACRO letraReg
    mov rutaSensorIni, letraReg
    mov rutaSensorNumIni, letraReg
    mov rutaLecturasCsv, letraReg
    mov rutaResultadosCsv, letraReg
ENDM

; muestra "lectura (numero): (temperatura) C" en verde claro sobre negro
mMostrarLectura MACRO numero, cadenaTemp
    mPrepararLineaColor COLOR_LECTURA
    mov edx, OFFSET msgLecturaPref
    call WriteString
    mov eax, numero
    call WriteDec
    mov edx, OFFSET msgDosPuntos
    call WriteString
    mov edx, OFFSET cadenaTemp
    call WriteString
    mov edx, OFFSET msgUnidadC
    call WriteString
ENDM

; agrega una cadena terminada en 0 al final de bufferResultados
mAgregarResultado MACRO etiquetaCadena
    mov edx, OFFSET etiquetaCadena
    call AgregarCadenaResultados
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
bitUnidadActiva DWORD 0
; rutas dinamicas
rutaSensorIni BYTE "X:\sensor.ini", 0
rutaSensorNumIni BYTE "X:\sensor0.ini", 0
rutaLecturasCsv BYTE "X:\lecturas.csv", 0
rutaResultadosCsv BYTE "X:\resultados.csv", 0 

; seccion y claves de sensor*.ini
iniSeccion BYTE "sensor", 0
iniClaveSitio BYTE "SITIO", 0
iniClaveInterv BYTE "INTERVALO_MS", 0
cadenaVacia BYTE 0

; Valores del sensor activo y arreglos para multiples sensores
ptrSitioActual DWORD OFFSET sitiosSensores
intervaloMS DWORD 0
totalSensores DWORD 0
sensorActual DWORD 0
sitiosSensores BYTE (MAX_SENSORES * TAM_SITIO) DUP(0)
intervalosSensores DWORD MAX_SENSORES DUP(0)

; lectura de lecturas.csv
encabezadoEsperado BYTE "temperatura_c", 0
bytesLeidos DWORD 0
bufferLecturas BYTE TAM_BUFFER_CSV DUP (0)
lineaActual BYTE TAM_LINEA DUP(0)
numLectura DWORD 0

; generacion y escritura de resultados.csv
encabezadoResultado BYTE "sitio,numero,temperatura_c", 0Dh, 0Ah, 0
fmtFilaResultado BYTE "%s,%u,%s", 0Dh, 0Ah, 0
bufferResultados BYTE TAM_BUFFER_RES DUP(0)
bytesResultados DWORD 0
bytesEscritos DWORD 0
lineaResultado BYTE 128 DUP(0)

.code
;-------------------------------------------------------
; InicializarEstacion
; Limpia la consola y registra la mascara inicial de
; unidades disponibles antes de iniciar el sondeo.
;-------------------------------------------------------
InicializarEstacion PROC STDCALL USES eax ecx edx
    call Clrscr
    INVOKE GetLogicalDrives
    mov mascaraAnterior, eax
    ret
InicializarEstacion ENDP

;-------------------------------------------------------
; MostrarEstadoCodigo
; Recibe codigoEstado por la pila (STDCALL) desde C y
; actualiza el renglon fijo de consola con su color.
;-------------------------------------------------------
MostrarEstadoCodigo PROC STDCALL USES eax ecx edx,
    codigoEstado:DWORD

    mov eax, codigoEstado
    cmp eax, ESTADO_ESPERA
    je mostrarEspera
    cmp eax, ESTADO_DETECTADA
    je mostrarDetectada
    cmp eax, ESTADO_LEYENDO
    je mostrarLeyendo
    cmp eax, ESTADO_FINAL
    je mostrarFinal
    cmp eax, ESTADO_ERROR_ABRIR
    je mostrarErrAbrir
    cmp eax, ESTADO_ERROR_ESCRIBIR
    je mostrarErrEscribir
    ret

mostrarEspera:
    mMostrarEstado COLOR_ESPERA, msgEsperando
    ret

mostrarDetectada:
    mPrepararLineaColor COLOR_DETECTADA
    mov edx, OFFSET msgDetectada
    call WriteString
    mov edx, ptrSitioActual
    call WriteString
    ret

mostrarLeyendo:
    mMostrarEstado COLOR_LEYENDO, msgLeyendo
    ret

mostrarFinal:
    mMostrarEstado COLOR_FINAL, msgFinal
    ret

mostrarErrAbrir:
    mMostrarEstado COLOR_ERROR, msgErrAbrir
    ret

mostrarErrEscribir:
    mMostrarEstado COLOR_ERROR, msgErrEscribir
    ret
MostrarEstadoCodigo ENDP

; Borra el renglon completo con fondo negro, elimina caracteres sobrantes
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


; Compara GetLogicalDrives contra mascaraAnterior.
; Si aparece una unidad nueva valida, guarda bitUnidadActiva
; y retorna la letra en EAX (AL); si no, retorna 0.
DetectarNuevaUnidad PROC STDCALL USES ebx ecx edx esi
    INVOKE GetLogicalDrives
    mov edx, mascaraAnterior
    mov mascaraAnterior, eax    ; actualizar mascara conocida

    ; esi = mascaraActual AND (NOT mascaraAnterior)
    not edx
    and eax, edx
    jz noHayNueva
    mov esi, eax

    ; pausa mientras windows monta el volumen USB
    INVOKE Sleep, ESPERA_MONTAJE_MS

    ; Buscar una unidad nueva que tenga sensor*.ini valido
    mov ebx, 1
    xor ecx, ecx

buscarBit:
    test esi, ebx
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
    ret
DetectarNuevaUnidad ENDP

;-------------------------------------------------------
; IntentarCargarUnSensor
; Recibe: EDX = OFFSET ruta de un archivo sensor*.ini
; Si existe y tiene SITIO e INTERVALO_MS validos, lo guarda
; en sitiosSensores/intervalosSensores y suma totalSensores.
; Retorna: EAX = 1 si se cargo, 0 si no.
;-------------------------------------------------------
IntentarCargarUnSensor PROC USES ebx ecx edx esi edi
    mov esi, edx

    mov eax, totalSensores
    cmp eax, MAX_SENSORES
    jae unSensorInvalido

    ; comprobar que el archivo existe y no sea carpeta
    INVOKE GetFileAttributesA, esi
    cmp eax, INVALID_FILE_ATTRIBUTES
    je unSensorInvalido
    test eax, FILE_ATTRIBUTE_DIRECTORY
    jnz unSensorInvalido

    ; destino en sitiosSensores[totalSensores * TAM_SITIO]
    mov eax, totalSensores
    shl eax, 6
    mov edi, OFFSET sitiosSensores
    add edi, eax

    ; leer SITIO de [sensor]
    INVOKE GetPrivateProfileStringA,
        OFFSET iniSeccion,
        OFFSET iniClaveSitio,
        OFFSET cadenaVacia,
        edi,
        TAM_SITIO,
        esi
    cmp eax, 0
    je unSensorInvalido

    ; leer INTERVALO_MS de [sensor]
    INVOKE GetPrivateProfileIntA,
        OFFSET iniSeccion,
        OFFSET iniClaveInterv,
        0,
        esi
    cmp eax, 0
    jle unSensorInvalido

    mov ebx, totalSensores
    mov intervalosSensores[ebx * 4], eax
    inc totalSensores

    mov eax, 1
    ret

unSensorInvalido:
    xor eax, eax
    ret
IntentarCargarUnSensor ENDP

;-------------------------------------------------------
; SeleccionarSensorActivo
; Recibe: EAX = indice del sensor (0..totalSensores-1)
; Actualiza ptrSitioActual e intervaloMS sin copiar texto.
;-------------------------------------------------------
SeleccionarSensorActivo PROC USES eax edx
    mov sensorActual, eax

    mov edx, intervalosSensores[eax * 4]
    mov intervaloMS, edx

    shl eax, 6
    add eax, OFFSET sitiosSensores
    mov ptrSitioActual, eax
    ret
SeleccionarSensorActivo ENDP

; Busca sensor.ini y sensor0.ini..sensor9.ini en la raiz de la unidad AL
; Retorna EAX = 1 si encontro al menos un perfil valido, 0 si no.
CargarPerfilSensor PROC USES ebx ecx edx
    mov totalSensores, 0
    mAsignarLetrasRutas al

    ; 1. Probar X:\sensor.ini
    mov edx, OFFSET rutaSensorIni
    call IntentarCargarUnSensor

    ; 2. Probar X:\sensor0.ini hasta X:\sensor9.ini
    mov bl, '0'
bucleSensoresNum:
    mov rutaSensorNumIni[INDICE_DIGITO_INI], bl
    mov edx, OFFSET rutaSensorNumIni
    call IntentarCargarUnSensor

    inc bl
    cmp bl, '9'
    jbe bucleSensoresNum

    cmp totalSensores, 0
    je perfilInvalido

    ; Activar el primer sensor encontrado para Etapa 2
    xor eax, eax
    call SeleccionarSensorActivo

    mov eax, 1
    ret

perfilInvalido:
    xor eax, eax
    ret
CargarPerfilSensor ENDP

; Bloquea hasta que el bit de bitUnidadActiva vuelve a 0 
EsperarRetiroUSB PROC STDCALL USES eax ecx edx
esperandoRetiro:
    INVOKE Sleep, INTERVALO_SONDEO
    INVOKE GetLogicalDrives
    test eax, bitUnidadActiva
    jnz esperandoRetiro
    
    ; actualizar mascara y limpiar estado de unidad activa
    mov mascaraAnterior, eax
    mov bitUnidadActiva, 0
    mov totalSensores, 0
    mov sensorActual, 0
    ret
EsperarRetiroUSB ENDP

; abre X:\lecturas.csv con CreateFile y lee con ReadFile
; registra los bytes leidos y cierra el handle
; retorna en eax 1 si tuvo exito y 0 si hubo error
AbrirYLeerCSV PROC STDCALL USES ebx ecx edx esi
    mov bytesLeidos, 0

    INVOKE CreateFile,
        OFFSET rutaLecturasCsv,
        GENERIC_READ,
        FILE_SHARE_READ,
        NULL,
        OPEN_EXISTING,
        FILE_ATTRIBUTE_NORMAL,
        NULL
    cmp eax, INVALID_HANDLE_VALUE
    je errorAbrirCSV
    mov esi, eax

    INVOKE ReadFile,
        esi,
        OFFSET bufferLecturas,
        TAM_BUFFER_CSV,
        OFFSET bytesLeidos,
        NULL
    ; se guarda si se tuvo exito o no    
    mov ebx, eax

    ; cerrar el archivo
    INVOKE CloseHandle, esi

    ; se compara para ver si fallo
    cmp ebx,0
    je errorAbrirCSV
    ; se comprueba si esta vacio
    cmp bytesLeidos, 0
    je errorAbrirCSV

    mov eax, 1
    ret

errorAbrirCSV:
    xor eax, eax
    ret
AbrirYLeerCSV ENDP

; se recibe ESI que es el puntero en bufferLecturas, EBX el fin exacto
; copia la siguiente linea no vacia en linea actual y avanza ESI
; retorna en EAX 1 si obtuvo la linea y 0 si llego al final
LeerLineaCSV PROC USES ecx edi
buscarInicio:
    cmp esi, ebx
    jae finBuffer

    mov al, [esi]
    ; CR
    cmp al, 0Dh
    je saltarBasura
    ; Lf
    cmp al, 0Ah
    je saltarBasura
    cmp al, ' '
    je saltarBasura
    cmp al, TAB
    je saltarBasura
    jmp copiarLinea

saltarBasura:
    inc esi
    jmp buscarInicio

copiarLinea:
    mov edi, OFFSET lineaActual
    xor ecx, ecx

bucleCopia:
    cmp esi, ebx
    jae terminarLinea
    mov al, [esi]
    cmp al, 0Dh
    je terminarLinea
    cmp al, 0Ah
    je terminarLinea

    ; para evitar el desbordamiento
    cmp ecx, TAM_LINEA - 1
    jae avanzarSinGuardar
    mov [edi], al
    inc edi
    inc ecx

avanzarSinGuardar:
    inc esi
    jmp bucleCopia

terminarLinea:
    ; recorta espacios o tabs al final de la linea
recortarFinal:
    dec edi
    mov al, [edi]
    cmp al, ' '
    je quitarUltimo
    cmp al, TAB
    je quitarUltimo
    inc edi
    jmp cerrarCadena

quitarUltimo:
    dec ecx
    jmp recortarFinal

cerrarCadena:
    mov BYTE PTR [edi], 0
    mov eax, 1
    ret

finBuffer:
    xor eax, eax
    ret
LeerLineaCSV ENDP

; valida el encabezado "temperatura_c" y muestra cada lectura
; retorna en EAX 1 si es valido y 0 si el encabezado no coincide
ProcesarLecturasCSV PROC STDCALL USES ebx ecx edx esi
    mov esi, OFFSET bufferLecturas
    mov ebx, esi
    ; limite exacto de ReadFile
    add ebx, bytesLeidos

    cmp bytesLeidos, 3
    jb leerEncabezado
    cmp BYTE PTR [esi], 0EFh
    jne leerEncabezado
    cmp BYTE PTR [esi + 1], 0BBh
    jne leerEncabezado
    cmp BYTE PTR [esi + 2], 0BFh
    jne leerEncabezado
    add esi, 3

leerEncabezado:
    call LeerLineaCSV
    cmp eax, 0
    je csvInvalido

    INVOKE Str_compare, 
        OFFSET lineaActual, 
        OFFSET encabezadoEsperado
    jne csvInvalido

    ; inicializar el buffer de resultados.csv (sensor 0 ya fue activado al detectar USB)
    mov bytesResultados, 0
    mAgregarResultado encabezadoResultado
    mov numLectura, 0

siguienteLectura:
    call LeerLineaCSV
    cmp eax, 0
    je finLecturas

    ; Si aparece otro "temperatura_c", cambiar al siguiente sensor cargado
    INVOKE Str_compare,
        OFFSET lineaActual,
        OFFSET encabezadoEsperado
    je cambiarSiguienteSensor

    inc numLectura
    mMostrarLectura numLectura, lineaActual

    ; formatear "sitio,numero,temperatura_c" y agregar al buffer
    INVOKE wsprintf,
        OFFSET lineaResultado,
        OFFSET fmtFilaResultado,
        ptrSitioActual,
        numLectura,
        OFFSET lineaActual
    mAgregarResultado lineaResultado

    INVOKE Sleep, intervaloMS
    jmp siguienteLectura

cambiarSiguienteSensor:
    mov eax, sensorActual
    inc eax
    cmp eax, totalSensores
    jae finLecturas

    call SeleccionarSensorActivo
    mov numLectura, 0
    INVOKE MostrarEstadoCodigo, ESTADO_DETECTADA
    INVOKE Sleep, PAUSA_ESTADO_MS
    jmp siguienteLectura

finLecturas:
    mov eax, 1
    ret

csvInvalido:
    xor eax, eax
    ret
ProcesarLecturasCSV ENDP

; recibe edx con una cadena terminada en 0
; copia la cadena al final de bufferResultados y actualiza
; bytesResultados sin rebasar TAM_BUFFER_RES
AgregarCadenaResultados PROC USES eax ecx edx edi
    mov ecx, bytesResultados
    mov edi, OFFSET bufferResultados
    add edi, ecx

copiarCharRes:
    mov al, [edx]
    cmp al, 0
    je finCopiaRes
    cmp ecx, TAM_BUFFER_RES
    jae finCopiaRes
    mov [edi], al
    inc edx
    inc edi
    inc ecx
    jmp copiarCharRes

finCopiaRes:
    mov bytesResultados, ecx
    ret
AgregarCadenaResultados ENDP

; guarda o reemplaza resultados.csv
; escribe en bufferResultados con WriteFile, cierra el handle
; y verifica que bytesEscritos sea igual a bytesResultados
; retorna en EAX 1 si es un exito y 0 si hubo error
GuardarResultadosCSV PROC STDCALL USES ebx ecx edx esi
    mov bytesEscritos, 0

    INVOKE CreateFile,
        OFFSET rutaResultadosCsv,
        GENERIC_WRITE,
        0,
        NULL,
        CREATE_ALWAYS,
        FILE_ATTRIBUTE_NORMAL,
        NULL
    cmp eax, INVALID_HANDLE_VALUE
    je errorEscribirCSV
    mov esi, eax

    INVOKE WriteFile,
        esi,
        OFFSET bufferResultados,
        bytesResultados,
        OFFSET bytesEscritos,
        NULL
    ; guarda el exito o error
    mov ebx, eax

    ; cierra el handle
    INVOKE CloseHandle, esi

    cmp ebx, 0
    je errorEscribirCSV

    ; comprobar que se guardaron los bytes previstos
    mov eax, bytesEscritos
    cmp eax, bytesResultados
    jne errorEscribirCSV

    mov eax, 1
    ret

errorEscribirCSV:
    xor eax, eax
    ret
GuardarResultadosCSV ENDP

END