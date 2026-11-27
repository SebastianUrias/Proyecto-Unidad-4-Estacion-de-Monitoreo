#include <windows.h>

#define ESTADO_ESPERA         1
#define ESTADO_DETECTADA      2
#define ESTADO_LEYENDO        3
#define ESTADO_FINAL          4
#define ESTADO_ERROR_ABRIR    5
#define ESTADO_ERROR_ESCRIBIR 6

#define INTERVALO_SONDEO_MS   300
#define PAUSA_ESTADO_MS       1000

/* Procedimientos en estacion_monitoreo.asm (convencion STDCALL) */
extern void __stdcall InicializarEstacion(void);
extern void __stdcall MostrarEstadoCodigo(int codigoEstado);
extern int  __stdcall DetectarNuevaUnidad(void);
extern int  __stdcall AbrirYLeerCSV(void);
extern int  __stdcall ProcesarLecturasCSV(void);
extern int  __stdcall GuardarResultadosCSV(void);
extern void __stdcall EsperarRetiroUSB(void);

int main(void) {
    InicializarEstacion();

    while (1) {
        /* Etapa 1: Esperar */
        MostrarEstadoCodigo(ESTADO_ESPERA);

        while (DetectarNuevaUnidad() == 0) {
            Sleep(INTERVALO_SONDEO_MS);
        }

        /* Etapa 2: USB detectada (primer sensor*.ini valido) */
        MostrarEstadoCodigo(ESTADO_DETECTADA);
        Sleep(PAUSA_ESTADO_MS);

        /* Etapa 3: Abrir y leer lecturas.csv (bloques separados por temperatura_c) */
        MostrarEstadoCodigo(ESTADO_LEYENDO);
        if (!AbrirYLeerCSV()) {
            MostrarEstadoCodigo(ESTADO_ERROR_ABRIR);
        } else {
            Sleep(PAUSA_ESTADO_MS);

            /* Etapas 4 y 5: Mostrar lecturas por sensor y guardar resultados.csv */
            if (!ProcesarLecturasCSV()) {
                MostrarEstadoCodigo(ESTADO_ERROR_ABRIR);
            } else if (!GuardarResultadosCSV()) {
                MostrarEstadoCodigo(ESTADO_ERROR_ESCRIBIR);
            } else {
                MostrarEstadoCodigo(ESTADO_FINAL);
            }
        }

        /* Etapa 6: Esperar retiro de la USB */
        EsperarRetiroUSB();
    }

    return 0;
}
