# Documentación Técnica — Procesamiento de Imágenes BMP y Esteganografía LSB en ARM64
- **Proyecto:** `ACYE1A-P2-VD2026-202504191`
- **Arquitectura / Entorno:** Linux AArch64 (`aarch64-linux-gnu-as`, `qemu-aarch64`)
- **Autor:** Santiago Benjamín Tzoc Ican - Ingeniería en Ciencias y Sistemas, USAC
- **Carnet:** 202504191
- **Fecha de entrega:** 28 de diciembre de 2026


## 1. Introducción
El programa implementa un sistema ensamblador en ARM64 para cargar imágenes BMP de 24 bits sin compresión, aplicar filtros de color (escala de grises, sepia, negativo) y realizar
esteganografía LSB (ocultar y extraer mensajes en ASCII mediante llamadas `syscalls` directas con Linux)

### Compilación y ejecución 

```bash
make -B run
```
## 2. Arquitectura 

| Archivo | Responsabilidad | Relación/Llamadas principales |
| --------- | --------- | --------- |
| src/main.c    | Punto de entrada del binario/enlace de arranque   | Invoca aes_main en la arquitectura arm64 |
| src/main.s    | Solicita ruta absoluta no relativa, valida que el archivo empiece con '/', carga BMP, gestiona el ciclo constante del menú. | Llama a bmp.s, menu.s, filtros.s y lsb.s |
| src/menu.s    | Imprime el menú principal de y lee la opción seleccionada. | Retorna a main.s |
| src/bmp.s     | Se encarga de verificar la cabecera BMP, stride/padding y asigna buffer y guarda los datos del archivo | bmp_abrir_y_cargar, bmp_guardar |
| src/filtros.s | Aplica los filtros correspondientes a la practica sepia, escala de grises y negativo | filtro_sepia, filtro_grises, filtro_negativo |
| src/lsb.s     | Oculta y extrae mensajes usando LSB, valida capacidad/nulos e imprime la traza del segundo caracter | lsb_ocultar, lsb_extraer |

### Carga de imagen en memoria

1.  Se lee la ruta usando una SYSCALL nativa con STDIN_FD, se eliminan \n y se verifica que el archivo solicitado inicie con /.
2.  Se llama a bmp_abrir_y_cargar y se comprueba que x0==0, debido a que x0 será nuestro registro que va a guardar la información mas relevante.
3.  En bmp_info se almacenan los datos y el puntero base a pixeles.

## 3. Menú

![Menu general](capturas/menu.png) 

Cada opción representa una función para el desarrollo del proyecto
- **1 - Aplicar filtro sepia:**  Aplica el filtro sepia y muestra el primer pixel ya transformado.

![Filtro sepia consola](capturas/sepia.png) 

- **2 - Aplicar filtro escala de grises:** Aplica el filtro escala de grises y muestra el primer pixel ya transformado.

![Filtro escala de grises consola](capturas/escaladegrises.png)
 
- **3 - Aplicar filtro negativo:** Aplica el filtro correspondiente de grises y muestra el primer pixel ya transformado.

![Filtro negativo consola](capturas/negativo.png) 

- **4 - Ocultar mensaje:** Solicita el mensaje recorrido y luego muestra el segundo carácter y su camino a ser ocultado.

![Ocultar mensaje](capturas/ocultar.png) 

- **5 - Mostrar mensaje:** Muestra el mensaje ya decodificado.

![Mostrar mensaje](capturas/extraer.png) 

- **6 - Salir:** Sale del programa

![salir](capturas/salir.png) 

## 4. Rutinas principales

| Rutina | Parámetros (AAPCS64) | Retorno | Registros usados/preservados |
| --------- | --------- | --------- | ---------- |
| aes_main | Sin argumentos | 0 / código de estado | Preserva x19-x20, x29-x30 |
| bmp_abrir_y_cargar | x0: ruta* , x1: bmp_info* | x0 =0 ok, != error | Llamada segun AAPCS64 |
| filtro_sepia/grises/negativo | x0: bmp_info* | 0/estado | usa x19-x28 (restaurados) |
| lsb_ocultar | x0: bmp_info*, x1: msg_ptr, x2: msg_len | x0 = 0 ok, -1 error| Guarda/restaura x19-x29, x30: respalda last_msg_ptr / last_msg_len |
| lsb_extraer | x0: bmp_info* | x0: longituo o -1 | Guarda/restaura x19-x29, x30 |

## 5. Formato BMP

**Estructura `bmp_info` (offsets usados en el proyecto)**

| Offset | Campo | Descripción |
| :--- | :--- | :--- |
| `+16` | `ancho` | Ancho en píxeles (`width`) |
| `+24` | `alto` | Alto en píxeles (`height`, considerar signo si es negativo / top-down) |
| `+32` | `stride` | Bytes por fila en memoria incluyendo alineación |
| `+40` | `pixeles` | Puntero base al arreglo de datos de píxeles |

### Orden de canales y padding

* En BMP de 24 bits, cada píxel ocupa 3 bytes en orden `B`, `G`, `R` (Azul, Verde, Rojo).
* Cada fila se alinea a múltiplos de 4 bytes:

- `row_bytes = ancho * 3`
- `padding = (4 - (row_bytes mod 4)) mod 4`
- `stride = row_bytes + padding`

* Al recorrer píxeles o LSB se itera hasta `row_bytes` por fila y se avanza usando `stride` para no corromper el *padding*.

## 6. Filtros

![Los cuatro filtros](capturas/multicolor.png) 

- Cada filtro tiene una formula asociada que convierte los valores RGB  entre [0, 255] en nuevos valores segun el filtro que usen.

- Escala de grises y sepia: Se evita punto flotante escalando coeficientes por 1024, sumando un redondeo de + 512 y desplazando a la derecha >> 10 (división entera entre 1024)

- Negativo: Usa una inversion bit a bit/ complemento a 255 por canal (255 - canal).

### Calculos:

### Cálculos (Fórmulas RGB)

**Sepia:**

- Fórmula en enteros escalados (`* 1024`, `+ 512`, `>> 10`):
    * `R' = (402 * R + 787 * G + 194 * B + 512) >> 10`
    * `G' = (357 * R + 702 * G + 172 * B + 512) >> 10`
    * `B' = (279 * R + 547 * G + 134 * B + 512) >> 10`

**Escala de grises:**
- Fórmula en enteros escalados (`* 1024`, `+ 512`, `>> 10`):
    * `Y = (306 * R + 601 * G + 117 * B + 512) >> 10`
**Negativo:**
  * `R' = 255 - R`
  * `G' = 255 - G`
  * `B' = 255 - B`

## 7. Esteganografía (LSB)

* **Validaciones:** comprueba capacidad `(msg_len + 1) * 8 <= ancho * alto * 3` (incluyendo el terminador `0x00`) y rechaza bytes nulos (`0x00`) dentro del mensaje de entrada.

* **Inserción:** escribe los 8 bits de cada carácter limpiando el bit 0 con `AND 0xFE` y aplicando `ORR bit`, respetando `stride` y cerrando con `0x00`.

* **Extracción:** lee bits hasta reconstruir `0x00`, con límite máximo de **100 caracteres** (`MAX_EXTRACT`); si no hay terminador válido dentro del límite/imagen, reporta error.

* **Ejemplo (`Hola mundo`):** al ocultar `"Hola mundo"`, se guarda el BMP de salida y se imprime la traza binaria (`antes > despues`) del carácter configurado para inspección.

![Muestra](capturas/muestra.png)

## 8. Diagrama de flujo 

![Diagrama](capturas/diagrama.png)

## 9. Pruebas

### Archivo de entrada

![Ejemplo 1](capturas/muchoscolores.png)

* **Opcion 1 Filtro sepia:**
![Ejemplo 1 s](capturas/filtrosepiacaptura.png)
![Ejemplo 1 se](capturas/filtrosepiacaptura2.png)

* **Opcion 2 Filtro escala de grises:**
![Ejemplo 1 g](capturas/filtrogriscaptura.png)
![Ejemplo 1 gr](capturas/filtrogriscaptura2.png)

* **Opcion 3 Filtro negativo:**

![Ejemplo 1 n](capturas/filtronegativocaptura.png)
![Ejemplo 1 ne](capturas/filtronegativocaptura2.png)


* **Opcion 4 Ocultar mensaje:**

![Ejemplo 1 o](capturas/filtroocultarcaptura.png)
![Ejemplo 1 oc](capturas/filtroocultarcaptura2.png)

* **Opcion 5 Demostrar mensaje:**

![Ejemplo 1 d](capturas/filtromostrarcaptura.png)
![Ejemplo 1 de](capturas/filtromostrarcaptura2.png)

* **Opcion 6 Salir:** Solo sale del programa


