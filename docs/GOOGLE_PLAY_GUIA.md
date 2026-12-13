# Guía de Compilación Android y Publicación en Google Play

Esta guía explica cómo instalar **Polombia: Un Pueblo Viviente** directamente en tu celular Android y los pasos exactos para publicarlo en **Google Play Store**.

---

## 1. Archivos generados para Mobile

- **`builds/android/Polombia-pruebas.apk`**: APK universal firmado (`arm64-v8a` + `armeabi-v7a`) para instalar y probar directo en cualquier teléfono Android.
- **`builds/android/Polombia-GooglePlay.aab`**: Android App Bundle (`.aab`) firmado con llave de publicación, formato obligatorio exigido por Google Play Console.
- **`scripts/tools/export_android.sh`**: Script de exportación por consola (`./scripts/tools/export_android.sh [apk|aab|both]`).
- **`assets/marketing/polombia_icon_512.png`**: Ícono oficial `512×512` listo para Android y la ficha de Play Console.

### Cómo probar el `.apk` en tu teléfono ahora mismo
1. Conecta tu Android por USB con **Depuración USB** activada y ejecuta:
   ```bash
   adb install -r builds/android/Polombia-pruebas.apk
   ```
   *(O copia `Polombia-pruebas.apk` a tu celular por USB/Drive y ábrelo para instalar).*
2. En el juego aparecerán automáticamente los **controles táctiles**:
   - **Lado izquierdo**: Joystick virtual adaptativo (empuja hasta el borde para correr).
   - **Lado derecho (zona libre)**: Desliza el dedo para girar la cámara.
   - **Botones derechos**: **DISPARAR / ESCÁNER** *(puedes arrastrar el dedo mientras disparas para apuntar)*, **SALTAR**, **REC [R]** y **USAR [E]**.
   - **Botón Atrás / Pausa**: Abre el menú de pausa donde también puedes forzar `TÁCTIL: AUTO / SÍ / NO`.

---

## 2. Llaves de firma (¡Haz copia de seguridad!)

Las llaves se generaron en `~/.local/share/godot/keystores/`:
- `debug.keystore` — Solo para pruebas locales.
- `polombia_upload.keystore` — **Llave oficial de subida (`upload key`) para Google Play**.
  - Alias: `polombia_upload`
  - **IMPORTANTE**: Guarda `polombia_upload.keystore` en un respaldo seguro (nube privada/USB). Si pierdes esta llave después de subir a Google Play, tendrás que solicitar restablecimiento de llave en Play Console.

---

## 3. Requisitos reales para subirlo a Google Play

**¿Se puede subir a Google Play?** Sí, técnicamente el `.aab` ya cumple con la arquitectura (`arm64-v8a` + `armeabi-v7a`), orientación horizontal (`SENSOR_LANDSCAPE`), textura comprimida `ETC2/ASTC`, formato `.aab` firmado y `target_sdk >= 35`. Para publicarlo en Play Console necesitas completar estos requisitos de tienda:

1. **Cuenta de Google Play Console**: Registro único de desarrollador (`$25 USD` pago único en `play.google.com/console`).
2. **Prueba cerrada (si tu cuenta personal es nueva)**: Desde finales de 2023, las cuentas personales nuevas requieren pasar una prueba cerrada con al menos **12 testers durante 14 días continuos** antes de habilitar Producción (las cuentas de organización/empresa no tienen ese requisito).
3. **Ficha gráfica obligatoria en Play Console**:
   - Ícono de la app `512×512` PNG → usa `assets/marketing/polombia_icon_512.png`.
   - Gráfico de funciones `1024×500` PNG/JPG.
   - Capturas de pantalla horizontales (mínimo 2–4 capturas reales dentro de Selva, El Éxito y Noticieros).
4. **Cuestionarios legales y clasificación**:
   - **Política de privacidad (URL pública)**: Incluso sin recopilar datos, Play Console exige un enlace (por ejemplo en GitHub Pages) indicando que el juego solo guarda progreso local en el dispositivo y no recolecta ni comparte datos personales.
   - **Seguridad de datos**: Declarar que no se recopilan ni comparten datos de usuario.
   - **Clasificación de contenido (IARC)**: Responder el cuestionario indicando violencia caricaturesca/satírica (tiroteo en Mundo 2).
   - **Obra de ficción satírica**: Dejar claro en la descripción que los personajes son ficticios/satíricos para evitar rechazos por suplantación (*Impersonation policy*).
5. **Versionado en cada actualización**: Antes de exportar un nuevo `.aab` para subir, incrementa `version/code` (`1 -> 2 -> 3...`) y `version/name` en `export_presets.cfg`.
