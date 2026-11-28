# Proyecto-Unidad-4-Estacion-de-Monitoreo

Este es un Proyecto con el objetivo de detectar cuando un dispositivo de almacenamiento es introducido en el puerto y leer los datos y detectar semántica y léxico correcto

## Integrantes

Alma Crispina Angulo Machado

Sebastian Urias Hernandez

## Pasos de ejecucion

### 1. Requisitos previos

- Sistema operativo **Windows** con la librería **Irvine32** instalada en `C:\Irvine`.
- **Visual Studio 2026** (o **Visual Studio 2022 / Build Tools**) con la carga de trabajo **Desarrollo para el escritorio con C++** (`cl.exe`, `ml.exe`, `link.exe` y `MSBuild.exe`).
- Una memoria USB física.

### 2. Preparar la memoria USB

Coloca en la **raíz** de la memoria USB los archivos `sensor.ini` (o varios perfiles `sensor0.ini`..`sensor9.ini`) y `lecturas.csv`, guardados en formato **UTF-8 sin BOM** o **ANSI**:

- **`sensor.ini`** (o `sensor1.ini`, `sensor2.ini`, ...):
  ```ini
  [sensor]
  SITIO=Tanque_A
  INTERVALO_MS=2000
  ```

- **`lecturas.csv`** *(si usas varios archivos `sensor*.ini`, cada bloque nuevo se separa repitiendo el encabezado `temperatura_c`)*:
  ```csv
  temperatura_c
  24.6
  24.8
  25.1
  ```

### 3. Ejecución en Visual Studio 2026

1. Abre la solución `EstacionMonitoreo.sln`.
2. En la barra superior verifica que esté seleccionada la configuración **`Debug` | `x86`** (`Win32`).
3. Presiona **`Ctrl + F5`** para compilar y ejecutar (o **`F5`** para depurar).
   > Si abres el proyecto en **Visual Studio 2022**, haz clic derecho sobre la solución → **Redestinar solución** (*Retarget solution*) para usar el toolset `v143`.

### 4. Ejecución en VS Code

1. Abre la carpeta del repositorio en VS Code o Antigravity.
2. Presiona **`Ctrl + Shift + B`** para ejecutar la tarea de compilación predeterminada (`.vscode/tasks.json` llama a `MSBuild` y ejecuta `Debug\EstacionMonitoreo.exe` en la terminal integrada).

### 5. Uso en consola

1. Inicia el programa **con la memoria USB desconectada**; mostrará `Esperando memoria USB...`.
2. Conecta la memoria USB **sin presionar ninguna tecla**. El programa detectará la unidad, leerá los perfiles y mostrará cada medición en el mismo renglón según el intervalo configurado.
3. Al finalizar aparecerá `Proceso terminado. Puede retirar la USB.` y se generará o reemplazará `resultados.csv` en la raíz de la memoria USB.
4. Retira la USB para que vuelva automáticamente al estado de espera, o presiona **`Ctrl + C`** para cerrar el programa.
