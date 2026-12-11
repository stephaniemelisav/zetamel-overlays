# zetamel-overlays
Overlays de stream Zetamel

## La casita de Kick (arquitectura)

Overlay de la casa de Zetamel para Kick, con botonera compartida Kick + TikTok.
El dibujo de la casita en sí no está acá porque pesa mucho (imágenes embebidas).

| Archivo | Qué hace |
|---|---|
| `Iniciar overlays Zetamel.bat` + `serve-overlays.ps1` | Servidor local en `http://localhost:8787/` con el estado compartido (`/casa/estado`) |
| `botonera-casa.html` | Botonera unificada: clima, luces, subs y seguidores de prueba, visitas |
| `kick/capa-kick.html` | Capa sobre la casita: clima por la ventana, modo boliche, cartel de sub, Copito adentro |
| `kick/panel-zetamel.html` | Panel privado: meta, acciones de Zetamel en la casa, chat junto |
| `kick/panel-sonidos.html` | Volumen por sonido con medidor de nivel |
| `kick/fondo-universo.html`, `kick/marco-chat.html` | Cielo negro con luna y clima, y marco "chateando" |
| `kick-platillo.html` | Platillo 3D que trae el baúl de quien se suscribe |

Los eventos de Kick llegan por Streamer.bot (WebSocket `ws://127.0.0.1:8080/`, acción "casa puente").
En `kick/panel-zetamel.html` hay que poner la sesión propia de Social Stream donde dice `TU_SESION_SOCIAL_STREAM`.
