# Documentación Técnica — Procesamiento de Imágenes BMP y Esteganografía LSB en ARM64
 
- **Proyecto:** `ACYE1A-P2-VD2026-202504191`
- **Arquitectura / Entorno:** Linux AArch64 (`aarch64-linux-gnu-gcc`, `qemu-aarch64`)
- **Autor:** Santiago Benjamín Tzoc Ican - Ingeniería en Ciencias y Sistemas, USAC
- **Carnet:** 202504191
- **Fecha de entrega:** 28 de diciembre de 2026
 
## 1. Introducción
 
El programa está escrito en ensamblador ARM64 y permite cargar imágenes BMP de 24 bits sin compresión, aplicar filtros de color (escala de grises, sepia, negativo) y realizar
esteganografía LSB (ocultar y extraer mensajes ASCII), mediante *syscalls* directas de Linux.
 
### Compilación y ejecución
 
```bash
make -B run
```
 
## 2. Arquitectura
 
| Archivo | Responsabilidad | Relación/Llamadas principales |
| --------- | --------- | --------- |
| src/main.c    | Punto de entrada del ejecutable | Invoca `aes_main` |
| src/main.s    | Solicita la ruta, valida que sea absoluta (inicie con `/`), carga el BMP y controla el ciclo del menú. | Llama a bmp.s, menu.s, filtros.s y lsb.s |
| src/menu.s    | Imprime el menú principal y lee la opción seleccionada. | Retorna a main.s |
| src/bmp.s     | Verifica la cabecera BMP, calcula el stride, reserva el búfer, carga los píxeles y guarda la salida | bmp_abrir_y_cargar, bmp_guardar |
| src/filtros.s | Aplica los filtros del proyecto: sepia, escala de grises y negativo | filtro_sepia, filtro_grises, filtro_negativo |
| src/lsb.s     | Oculta y extrae mensajes usando LSB, valida capacidad y bytes nulos, e imprime la traza del segundo carácter | lsb_ocultar, lsb_extraer |
 
### Carga de imagen en memoria
 
1.  Se lee la ruta con la syscall `read` sobre `STDIN_FD`, se elimina el `\n` y se verifica que inicie con `/`.
2.  Se llama a bmp_abrir_y_cargar y se comprueba que devuelva `x0 == 0`, lo que indica una carga correcta.
3.  En `bmp_info` se almacenan los datos de la imagen y el puntero base a los píxeles.
 
## 3. Menú
 
![Menu general](capturas/menu.png)
 
Cada opción representa una función del proyecto:
 
- **1 - Aplicar filtro sepia:**  Aplica el filtro sepia y muestra el primer píxel ya transformado.
 
![Filtro sepia consola](capturas/sepia.png)
 
- **2 - Aplicar filtro escala de grises:** Aplica el filtro escala de grises y muestra el primer píxel ya transformado.
 
![Filtro escala de grises consola](capturas/escaladegrises.png)
 
- **3 - Aplicar filtro negativo:** Aplica el filtro negativo y muestra el primer píxel ya transformado.
 
![Filtro negativo consola](capturas/negativo.png)
 
- **4 - Ocultar mensaje:** Solicita el mensaje, lo oculta y muestra cómo se ocultó el segundo carácter.
 
![Ocultar mensaje](capturas/ocultar.png)
 
- **5 - Mostrar mensaje:** Muestra el mensaje decodificado.
 
![Mostrar mensaje](capturas/extraer.png)
 
- **6 - Salir:** Sale del programa.
 
![salir](capturas/salir.png)
 
## 4. Rutinas principales
 
| Rutina | Parámetros (AAPCS64) | Retorno | Registros usados/preservados |
| --------- | --------- | --------- | ---------- |
| aes_main | Sin argumentos | Sin valor de retorno | Preserva x19–x20, x29–x30 |
| bmp_abrir_y_cargar | x0: ruta* , x1: bmp_info* | x0 = 0 ok, -1 error | Preserva x19–x30 |
| filtro_sepia/grises/negativo | x0: bmp_info* | Sin valor de retorno | Preserva x19–x26, x29–x30 |
| lsb_ocultar | x0: bmp_info*, x1: msg_ptr, x2: msg_len | x0 = 0 ok, -1 error| Preserva x19–x30; respalda `last_msg_ptr` y `last_msg_len` |
| lsb_extraer | x0: bmp_info* | x0: longitud o -1 | Preserva x19–x30 |
 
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
 
- Cada filtro tiene una fórmula que convierte los valores RGB, entre 0 y 255, en valores nuevos.
 
- Escala de grises y sepia: Se evita punto flotante escalando coeficientes por 1024, sumando un redondeo de + 512 y desplazando a la derecha >> 10 (división entera entre 1024).
 
- Negativo: Usa el complemento a 255 de cada canal (`255 - canal`), que equivale a invertir sus bits.
 
### Cálculos (fórmulas RGB)
 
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
 
* **Ejemplo (`Hola mundo`):** al ocultar `"Hola mundo"`, se guarda el BMP de salida y se imprime la traza binaria (`antes > despues`) del segundo carácter.
 
![Muestra](capturas/muestra.png)
 
## 8. Diagrama de flujo
 
![Diagrama](capturas/diagrama.png)
 
## 9. Pruebas
 
### Archivo de entrada
 
![Ejemplo 1](capturas/muchoscolores.png)
 
* **Opción 1: Filtro sepia**

![Ejemplo 1 s](capturas/filtrosepiacaptura.png)
![Ejemplo 1 se](capturas/filtrosepiacaptura2.png)
 
* **Opción 2: Filtro escala de grises**

![Ejemplo 1 g](capturas/filtrogriscaptura.png)
![Ejemplo 1 gr](capturas/filtrogriscaptura2.png)
 
* **Opción 3: Filtro negativo**
 
![Ejemplo 1 n](capturas/filtronegativocaptura.png)
![Ejemplo 1 ne](capturas/filtronegativocaptura2.png)
 
* **Opción 4: Ocultar mensaje**
 
![Ejemplo 1 o](capturas/filtroocultarcaptura.png)
 
* **Opción 5: Extraer mensaje**
 
![Ejemplo 1 d](capturas/filtromostrarcaptura.png)
 
* **Opción 6: Salir.** Solo termina el programa.

### Cabecera del archivo BMP

| Campo | Offset | Tamaño | Cómo lo valida el programa |
|---|---|---|---|
| Firma (`bfType`) | `0x00` (`0`) | 2 bytes | Verifica que sea `'B'`, `'M'` (`0x4D42`) |
| Offset de píxeles (`bfOffBits`) | `0x0A` (`10`) | 4 bytes | Lee el desplazamiento donde inicia el arreglo de píxeles en el archivo |
| Ancho (`biWidth`) | `0x12` (`18`) | 4 bytes | Lee el ancho en píxeles (`> 0`) y lo guarda en `bmp_info + 16` |
| Alto (`biHeight`) | `0x16` (`22`) | 4 bytes | Lee el alto con signo (`> 0` *bottom-up*, `< 0` *top-down*) y guarda su valor absoluto en `bmp_info + 24` |
| Bits por píxel (`biBitCount`) | `0x1C` (`28`) | 2 bytes | Verifica que sea exactamente `24` bits por píxel (RGB/BGR sin paleta) |
| Compresión (`biCompression`) | `0x1E` (`30`) | 4 bytes | Verifica que sea `0` (`BI_RGB`, sin compresión) |

## 10. Errores controlados

| Caso | Mensaje mostrado | Captura |
|---|---|---|
| Ruta relativa | Error: la ruta debe ser absoluta (iniciar con `/`) | `![Error ruta relativa](capturas/err_ruta.png)` |
| Archivo inexistente | Error al abrir o cargar la imagen BMP | `![Error archivo inexistente](capturas/err_no_existe.png)` |
| Cabecera inválida | Error: formato BMP no válido o no soportado (firma != `BM`, bpp != `24` o compresión != `0`) | `![Error cabecera inválida](capturas/err_cabecera.png)` |
| Mensaje demasiado grande | `Error el mensaje excede la capacidad de la imagen.` | `![Error mensaje grande](capturas/err_capacidad.png)` |
| Imagen sin mensaje válido (extraer) | `Error La imagen no contiene un mensaje valido` | `![Error sin mensaje](capturas/err_no_valido.png)` |

## 11. Padding y alto negativo

| Imagen | Qué prueba | Resultado obtenido | Captura |
|---|---|---|---|
| Imagen con ancho no múltiplo de 4 (ej. `padding != 0`) | Verifica que el recorrido use `row_bytes = ancho * 3` y avance por fila con `stride = row_bytes + padding` sin corromper los bytes de relleno | Los filtros y la esteganografía LSB se aplican correctamente sin desfasar las filas | `![Prueba padding](capturas/prueba_padding.png)` |
| Imagen con `biHeight < 0` (*top-down*) | Verifica la lectura correcta del signo del alto y el orden de filas en memoria | La imagen se carga, procesa y guarda con la orientación vertical esperada | `![Prueba alto negativo](capturas/prueba_alto_negativo.png)` |

## 12. Entero contra punto flotante

| Píxel (R,G,B) | Filtro | Decimal | Programa | Diferencia |
|---|---|---|---|---|
| `(255, 0, 0)` | Grises | `0.299*255 = 76.245` → `76` | `(306*255 + 512) >> 10 = 76` | `0` |
| `(100, 150, 200)` | Grises | `0.299*100 + 0.587*150 + 0.114*200 = 140.75` → `141` | `(306*100 + 601*150 + 117*200 + 512) >> 10 = 141` | `0` |
| `(100, 150, 200)` | Sepia `R'` | `0.393*100 + 0.769*150 + 0.189*200 = 192.45` → `192` | `(402*100 + 787*150 + 194*200 + 512) >> 10 = 192` | `0` |
| `(100, 150, 200)` | Sepia `G'` | `0.349*100 + 0.686*150 + 0.168*200 = 171.40` → `171` | `(357*100 + 702*150 + 172*200 + 512) >> 10 = 171` | `0` |
| `(100, 150, 200)` | Sepia `B'` | `0.272*100 + 0.534*150 + 0.131*200 = 133.50` → `134` | `(279*100 + 547*150 + 134*200 + 512) >> 10 = 133` | `-1` |

