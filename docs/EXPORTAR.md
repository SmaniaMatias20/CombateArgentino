# Exportar el juego

El proyecto ya tiene `export_presets.cfg` con dos destinos: **Web** y **Windows**.

## Desde el editor

1. *Editor → Administrar plantillas de exportación → Descargar e instalar* (una sola vez).
2. *Proyecto → Exportar*, elegí **Web** o **Windows** y *Exportar proyecto*.

## Desde la terminal

```
godot --headless --export-release "Web" build/web/index.html
godot --headless --export-release "Windows" build/windows/CombateArgentino.exe
```

La carpeta `build/` está en `.gitignore`. Se excluyen `tools/` y `assets/sprites/source/` (las hojas originales), así el juego pesa unos 90 MB en vez de 200. Los JSON de `data/` se incluyen a mano (`include_filter`), porque Godot no los toma solo.

## Subirlo a itch.io

1. Comprimí **el contenido** de `build/web/` en un `.zip` (con `index.html` en la raíz del zip).
2. En itch.io: *Create new project* → *Kind of project: HTML* → subí el zip y marcá *This file will be played in the browser*.
3. *Viewport dimensions*: 1152 × 648. Activá *Fullscreen button*.
4. No hace falta activar *SharedArrayBuffer*: la exportación web va sin hilos, justamente para que ande en itch.io sin configuración extra.

Límite de itch.io: 200 MB por archivo y 500 MB en total; el `index.pck` pesa unos 90 MB.

## Windows

`CombateArgentino.exe` es un solo archivo con todo adentro. Windows puede mostrar un aviso de "editor desconocido" porque no está firmado: *Más información → Ejecutar de todas formas*.

## Tipografía

El juego usa DejaVu Sans Bold (`assets/fonts/`), configurada en *Proyecto → Configuración → GUI → Tema → Fuente personalizada*. Hace falta porque la letra que trae Godot no tiene las flechas (▶ ◀ ← →) y en la web no hay fuentes del sistema de respaldo.
