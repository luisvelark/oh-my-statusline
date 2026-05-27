# README: Configuración de Claude Code Statusline

Este documento detalla los pasos para configurar la línea de estado personalizada de Claude Code en tu entorno de proyectos y de manera global. La línea de estado te proporciona información útil sobre tu **proyecto, rama actual, modelo activo, estilo de salida, uso de contexto, costo total última consulta realizada y más...**

**Compatibilidad:** Linux, macOS, Windows.

![alt text](image.png)

## Pasos para la Configuración

Sigue estos pasos para instalar y configurar el componente `statusline` de Claude Code:

1. **Obtener los archivos de configuración:**
   Descarga o clona el repositorio que contiene los archivos de configuración del `statusline`. Esto incluye típicamente `statusline.sh` y `settings.json`. Si ya estás trabajando en un proyecto que incluye esta configuración, puedes saltar este paso y usar los archivos existentes del proyecto.

2. **Configurar a nivel de proyecto (Opcional, para pruebas):**
   Para probar o personalizar la línea de estado para un proyecto específico, crea un directorio `.claude` en la raíz de tu proyecto. Copia los archivos `settings.json` y `statusline.sh` dentro de este directorio `.claude`. Esto permite configuraciones específicas por proyecto.

3. **Configurar a nivel global:**
   Para que la línea de estado esté disponible en todos tus proyectos, copia los archivos de configuración (`settings.json` y `statusline.sh`) desde tu proyecto local (o donde los hayas descargado) al directorio global de configuración de Claude Code en tu sistema operativo.
   - **Linux/macOS:** Copia al directorio `~/.claude/`.
   - **Windows:** Copia al directorio `%USERPROFILE%\.claude\`.
     **IMPORTANTE:** Al copiar `settings.json`, asegúrate de **eliminar el flag `---debug`** para quitar los logs y usar la configuración limpia.

4. **Verificar la configuración:**
   Cierra y reinicia Claude Code o tu editor de código. La línea de estado personalizada debería aparecer ahora en la parte inferior de tu interfaz, mostrando información relevante del proyecto.

5. **Consultar documentación oficial:**
   Para una comprensión más profunda de las opciones de configuración y características avanzadas, revisa la documentación oficial: [Claude Code Statusline](https://code.claude.com/docs/es/statusline)

¡Con estos pasos, tendrás tu línea de estado de Claude Code configurada, 100% personalizable y lista para usar!
