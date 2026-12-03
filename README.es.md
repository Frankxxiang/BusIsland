<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="Icono de Bus Island" width="120" height="120">
</p>

<h1 align="center">Bus Island</h1>

<p align="center">
  Tu parada de autobús habitual. A un toque.<br>
  Una aplicación personal para seguir los autobuses de Charlottesville desde tu iPhone, con información de llegadas en la Dynamic Island y la pantalla de bloqueo.
</p>

<p align="center">
  <a href="README.md" lang="en">English</a> · <a href="README.zh-CN.md" lang="zh-CN">简体中文</a> · <strong>Español</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-17%2B-142430?labelColor=0B1118&amp;color=C4F5A5" alt="Requiere iOS 17 o posterior">
  <img src="https://img.shields.io/badge/UI-SwiftUI-C4F5A5?labelColor=142430" alt="Desarrollada con SwiftUI">
  <img src="https://img.shields.io/badge/Status-Early_testing-C4F5A5?labelColor=142430" alt="En fase inicial de pruebas">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-C4F5A5?labelColor=142430" alt="Licencia: MIT"></a>
</p>

<p align="center">
  <a href="#vista-previa">Vista previa</a> ·
  <a href="#funciones">Funciones</a> ·
  <a href="INSTALLATION_GUIDE.md">Guía de instalación (en inglés)</a> ·
  <a href="https://github.com/Frankxxiang/BusIsland/issues">Comentarios y problemas</a> ·
  <a href="#licencia">Licencia</a>
</p>

> [!IMPORTANT]
> **Bus Island está en una fase inicial de pruebas y no está disponible en la App Store.**

## Vista previa

<p align="center">
  <img src="Preview/Overview.png" alt="Vista previa de Bus Island: llegadas guardadas, selector de líneas y paradas, y una Dynamic Island expandida que sigue dos autobuses" width="1000">
</p>

*Imágenes de las pantallas de SwiftUI renderizadas en macOS con datos de ejemplo. No son capturas de la aplicación ejecutándose en un iPhone.*

## Funciones

| Función | Descripción |
| --- | --- |
| Líneas y paradas guardadas | Ten a mano tus trayectos habituales con etiquetas como Casa, Escuela, Trabajo o una personalizada. |
| Próximas llegadas | Consulta las estimaciones de llegada y filtra por sentido en las paradas que atienden ambos sentidos. |
| Dynamic Island y pantalla de bloqueo | Sigue hasta dos autobuses guardados en una sola actividad en vivo. |
| Vista de mapa | Consulta las posiciones recientes de los autobuses y tus paradas guardadas en un mapa. |
| Estado de las llegadas | Distingue entre predicciones en tiempo real, horarios programados e información que necesita actualizarse. |
| Actualizaciones opcionales en segundo plano | Conecta un servidor privado para recibir información actualizada en la actividad en vivo mientras la aplicación está en segundo plano. |

## Instalación

Bus Island requiere **iOS 17 o posterior**. Para mostrar la información en la Dynamic Island necesitas un iPhone que disponga de ella; los demás iPhone compatibles pueden mostrar la actividad en vivo en la pantalla de bloqueo.

1. Instala Xcode y sus componentes de la plataforma iOS, y abre `BusIsland.xcodeproj`.
2. Configura tu propio prefijo de identificador de paquete (Bundle Identifier) y selecciona tu equipo de firma para ambos targets.
3. Selecciona tu iPhone como dispositivo de ejecución y compila la aplicación.

Consulta la [Guía de instalación (en inglés)](INSTALLATION_GUIDE.md) para ver la configuración completa, las instrucciones de firma y el servidor opcional de actualizaciones en segundo plano. Este repositorio contiene el código fuente, no un archivo IPA firmado y listo para instalar.

## Por qué creé este proyecto

Empecé este proyecto porque los sistemas de autobuses de la zona de Charlottesville tienen algunas limitaciones a la hora de presentar información a los pasajeros. Encontrar la línea, la parada y la hora de llegada adecuadas puede requerir más esfuerzo del necesario, especialmente en los trayectos diarios.

Bus Island es mi intento de facilitar esa experiencia. Presenta la misma información de transporte público a través de una interfaz más moderna para iPhone y mantiene a mano las líneas y paradas que más utilizas. La versión actual usa las fuentes públicas de datos de transporte de CAT.

## Fuente de datos

Bus Island es un proyecto personal e independiente. Utiliza los [datos públicos de transporte de CAT](https://www.charlottesville.gov/1843/GTFS-Data-for-Developers) y no es una aplicación oficial de CAT ni de ETA. Las horas de llegada son estimaciones.

## Licencia

El código y la documentación originales de Bus Island se distribuyen bajo la [licencia MIT](LICENSE). Puedes utilizarlos, modificarlos y distribuirlos, incluso con fines comerciales y en proyectos de código cerrado, siempre que conserves los avisos de derechos de autor y de licencia. El software se ofrece sin garantía.

Las fuentes de datos de transporte de CAT/ETA y los datos derivados, incluidos el [catálogo incluido](Resources/catalog.json) y los [datos grabados para las pruebas](Tests/TransitCoreTests/Fixtures/), son materiales de terceros y no están cubiertos por esta licencia MIT. Su uso y redistribución están sujetos a los términos aplicables de sus proveedores; consulta las [Fuentes de datos (en inglés)](INSTALLATION_GUIDE.md#data-sources).
