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

; el equivalente al -1, si al leer el archivo no existe se regresa un -1 y utilizo esto para comparar dicho caso
INVALID_FILE_ATTRIBUTES EQU 0FFFFFFFFh
ESPERA_MONTAJE_MS EQU 250

; el intervalo de revision
INTERVALO_SONDEO EQU 300

PAUSA_ESTADO_MS EQU 1000
; MAXIMO DE BYTES A LEER EN EL ARCHIVO lecturas.csv
TAM_BUFFER_CSV EQU 4096
; maximo de caracteres por linea del csv
TAM_LINEA EQU 64

; espacio para el archivo resultados
TAM_BUFFER_RES EQU 8192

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

; muestra "lectura (numero): (temperatura) C" en verde claro sobre negro
mMostrarLectura MACRO numero, cadenaTemp
    mPrepararLineaColor COLOR_LECTURA
    mov edx, OFFSET msgLecturaPref
    call WriteString
    mov eax, numero
    call writeDec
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

; lectura de lecturas.csv valga la redundancia
encabezadoEsperado BYTE "temperatura_c", 0
hArchivoLecturas DWORD INVALID_HANDLE_VALUE
bytesLeidos DWORD 0
bufferLecturas BYTE TAM_BUFFER_CSV DUP (0)
lineaActual BYTE TAM_LINEA DUP(0)
numLectura DWORD 0

; generacio y escritura de resultados.csv
encabezadoResultado BYTE "sitio,numero,temperatura_c", 0Dh, 0Ah, 0
fmtFilaResultado BYTE "%s,%u,%s", 0Dh, 0Ah, 0
harchivoResultados DWORD INVALID_HANDLE_VALUE
bufferResultados BYTE TAM_BUFFER_RES DUP(0)
bytesResultados DWORD 0
bytesEscritos DWORD 0
lineaResultado BYTE 128 DUP(0)

.code
main PROC
    call Clrscr

    ; Registrar ls unidades que ya existen al iniciar el programa
    INVOKE GetLogicalDrives
    mov mascaraAnterior, eax

bucleEspera:
    ; Estapa 1 ESPERAR
    mMostrarEstado COLOR_ESPERA, msgEsperando

sondearUSB:
    INVOKE Sleep, INTERVALO_SONDEO
    call DetectarNuevaUnidad
    cmp al, 0
    je sondearUSB

    ; Etapa 2 se detecto el usb con sensor.ini valido
    mPrepararLineaColor COLOR_DETECTADA
    mov edx, OFFSET msgDetectada
    call WriteString
    mov edx, OFFSET nombreSitio
    call WriteString
    INVOKE Sleep, PAUSA_ESTADO_MS

    ; Etapa 3 abir y leer lecturas.csv
    mMostrarEstado COLOR_LEYENDO, msgLeyendo
    call AbirYLeerCSV
    cmp eax, 0
    je errorLecturaCSV
    INVOKE Sleep, PAUSA_ESTADO_MS

    ; Etapa 4 mostrar la lecturas en el mismo renglon
    call ProcesarLecturasCSV
    cmp eax, 0
    je errorLecturaCSV

    ; Etapa 5 Guardar en resultados.csv
    call GuardarResultadosCSV
    cmp eax, 0
    je errorEscrituraCSV
    
    mMostrarEstado COLOR_FINAL, msgFinal
    jmp esperarRetiro

errorLecturaCSV:
    mMostrarEstado COLOR_ERROR, msgErrAbrir
    jmp esperarRetiro

errorEscrituraCSV:
    mMostrarEstado COLOR_ERROR, msgErrEscribir

esperarRetiro:
    ; Etapa 6 se mantiene el estado final o error hasta que se retira la USB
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

; abre X:\lecturas.csv con CreateFile y lee con ReadFile
; registra los bytes leidos y cierra el handle
; retorna en eax 1 si tuvo exito y 0 si hubo error
AbirYLeerCSV PROC USES ebx ecx edx
    mov bytesLeidos, 0
    mov hArchivoLecturas, INVALID_HANDLE_VALUE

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
    mov hArchivoLecturas, eax

    INVOKE ReadFile,
        hArchivoLecturas,
        OFFSET bufferLecturas,
        TAM_BUFFER_CSV,
        OFFSET bytesLeidos,
        NULL
    ; se guarda si se tuvo exito o no    
    mov ebx, eax

    ; cerrar el archivo
    INVOKE CloseHandle, hArchivoLecturas
    mov hArchivoLecturas, INVALID_HANDLE_VALUE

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
AbirYLeerCSV ENDP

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
    ; recorta espacios o tabs al final de la llamada
recortarFinal:
    cmp ecx, 0
    je buscarInicio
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
ProcesarLecturasCSV PROC USES ebx ecx edx esi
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

    ; inicializar el buffer de resultados.csv
    mov bytesResultados, 0
    mAgregarResultado encabezadoResultado
    mov numLectura, 0

siguienteLectura:
    call LeerLineaCSV
    cmp eax, 0
    je finLecturas

    inc numLectura
    mMostrarLectura numLectura, lineaActual

    ; formatear "sitio, numero, temperatura_c" y agregar al buffer
    INVOKE wsprintf,
        OFFSET lineaResultado,
        OFFSET fmtFilaResultado,
        OFFSET nombreSitio,
        numLectura,
        OFFSET lineaActual
    mAgregarResultado lineaResultado

    INVOKE Sleep, intervaloMS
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
AgregarCadenaResultados PROC USES eax edx edi
    mov edi, OFFSET bufferResultados
    add edi, bytesResultados

copiarCharRes:
    mov al, [edx]
    cmp al, 0
    je finCopiaRes
    mov [edi], al
    inc edx
    inc edi
    inc bytesResultados
    jmp copiarCharRes

finCopiaRes:
    ret

AgregarCadenaResultados ENDP

; guarda o remplaza resultados.csv
; escribe en bufferResultados con WriteFile, cierra el handle
; y verifica que bytesEscritos sea igual a bytesResultados
; retorna en EAX 1 si es un exito y 0 si hubo error
GuardarResultadosCSV PROC USES ebx ecx edx
    mov bytesEscritos, 0
    mov harchivoResultados, INVALID_HANDLE_VALUE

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
    mov harchivoResultados, eax

    INVOKE WriteFile,
        harchivoResultados,
        OFFSET bufferResultados,
        bytesResultados,
        OFFSET bytesEscritos,
        NULL
    ; guarda el exito o error
    mov ebx, eax

    ; cierra el handle
    INVOKE CloseHandle, harchivoResultados
    mov harchivoResultados, INVALID_HANDLE_VALUE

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

end main