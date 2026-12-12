# Imagen en dos etapas: la primera construye el frontend y baja los datasets,
# la segunda se queda SOLO con lo que hace falta para servir. El backend sirve
# la API y el frontend ya construido en el mismo puerto (ver el check de
# frontendDist en backend/src/index.ts).
#
# Por que dos etapas y no una: en una sola, la imagen final se queda con
# typescript, vite, esbuild, todos los @types y el codigo fuente del frontend.
# Nada de eso corre en produccion, pero si esta ahi para que lo use quien entre
# en el contenedor.

# La etiqueta se queda por legibilidad; el digest es lo que manda. Sin el,
# "22-bookworm-slim" apunta a una imagen distinta cada pocas semanas y dos
# construcciones del mismo commit no dan lo mismo.
FROM node:22-bookworm-slim@sha256:6c74791e557ce11fc957704f6d4fe134a7bc8d6f5ca4403205b2966bd488f6b3 AS build
WORKDIR /app

# npm ci contra el lockfile, no npm install: `ci` instala exactamente lo que
# dice package-lock.json y verifica el integrity (sha512) de cada paquete.
# Con `install` cada reconstruccion resolvia de nuevo todos los rangos ^ sin
# comprobar un solo hash, asi que nadie sabia que corria realmente dentro.
#
# El lockfile ya se puede copiar porque se regenero con `npm install
# --package-lock-only`, que apunta los binarios opcionales de TODAS las
# plataformas (npm/cli#4828) -- antes, escrito por un `npm install` normal en
# Windows, solo traia los de win32 y dejaba la imagen sin los de linux-x64.
COPY package.json package-lock.json ./
COPY shared/package.json shared/package.json
COPY backend/package.json backend/package.json
COPY frontend/package.json frontend/package.json
RUN npm ci --no-fund

# Datasets dentro de la imagen, para que en marcha no haga falta ni una
# peticion a la red: radicales, oraciones, diccionario y el modelo de OCR de
# respaldo (sin este ultimo, tesseract.js se lo baja de un CDN en caliente la
# primera vez que alguien escanea).
#
# Van ANTES de copiar el codigo, y solo con los scripts que los descargan
# delante. Al reves -- que es como estaban -- cualquier cambio en cualquier
# archivo del proyecto invalidaba estas cuatro capas, asi que CADA build se
# bajaba ~50 MB otra vez: de 20 segundos a veinte minutos, y con una
# probabilidad nada pequeña de morir a mitad si la red hipa (UND_ERR_SOCKET).
# Los scripts de descarga no importan nada del resto del backend -- solo
# modulos node: y seek-bzip -- asi que copiarlos sueltos es suficiente, y
# cambian una vez al año.
COPY backend/tsconfig.json backend/tsconfig.json
COPY backend/src/scripts backend/src/scripts
RUN npm run setup:chardata
RUN npm run setup:tatoeba
RUN npm run setup:cedict
RUN npm run setup:tessdata

# El codigo, ya con los datasets cacheados detras. backend/data/* esta en
# .dockerignore, asi que este COPY no pisa nada de lo que acaban de bajar los
# pasos de arriba.
COPY shared shared
COPY backend backend
COPY frontend frontend

# Las tipografias Noto ANTES del build: viven en frontend/public, que vite
# copia a dist. Al reves, dist saldria sin ellas y el navegador las pediria a
# Google -- justo lo que este paso existe para evitar.
RUN npm run setup:fonts
RUN npm run build:frontend

# ---------------------------------------------------------------------------
FROM node:22-bookworm-slim@sha256:6c74791e557ce11fc957704f6d4fe134a7bc8d6f5ca4403205b2966bd488f6b3 AS runtime
WORKDIR /app

ENV NODE_ENV=production
ENV PORT=3001
# Inside the container the server must listen on all interfaces for Docker's
# port publishing to reach it; docker-compose.yml restricts the host-side
# binding to 127.0.0.1.
ENV HOST=0.0.0.0

# Solo dependencias de produccion. `tsx` esta entre ellas a proposito: el
# arranque es `tsx src/index.ts`, asi que aqui no es una herramienta de
# desarrollo sino el interprete.
COPY package.json package-lock.json ./
COPY shared/package.json shared/package.json
COPY backend/package.json backend/package.json
COPY frontend/package.json frontend/package.json
RUN npm ci --omit=dev --no-fund && npm cache clean --force

# Lo que de verdad se sirve: tipos compartidos, backend, frontend construido y
# los datasets. El codigo fuente del frontend no entra.
COPY shared shared
COPY backend/src backend/src
COPY --from=build /app/backend/data /app/backend/data
COPY --from=build /app/frontend/dist /app/frontend/dist

# El proceso no corre como root. Node hace OCR con binarios nativos sobre
# imagenes que sube cualquiera, con la base de TODAS las cuentas montada en
# escritura: un fallo en esa cadena siendo UID 0 es todo el contenedor.
# La imagen base ya trae el usuario `node` (UID 1000).
RUN chown -R node:node /app

# La version (la etiqueta git, "v5"), que /api/health devuelve. La pasa GitHub
# Actions con --build-arg; construida a mano queda en "dev". Va al final a
# proposito: un ARG cambia en cada version, y todo lo que viniera despues
# perderia la cache.
ARG APP_VERSION=dev
ENV APP_VERSION=$APP_VERSION

USER node

EXPOSE 3001

# backend/data/db (SQLite) and backend/data/import (CSV drop folder) are
# meant to be volume-mounted -- see docker-compose.yml.
CMD ["npm", "run", "start"]
