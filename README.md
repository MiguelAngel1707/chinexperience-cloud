# Chinexperience en la nube

[![Validar infraestructura](https://github.com/MiguelAngel1707/chinexperience-cloud/actions/workflows/validar-infra.yml/badge.svg)](https://github.com/MiguelAngel1707/chinexperience-cloud/actions/workflows/validar-infra.yml)

Una app web para practicar chino, puesta en internet con **Azure**, **Terraform**, **Docker** y
**GitHub Actions**, sin pagar nada de bolsillo.

**En vivo:** https://chinexperience.northcentralus.cloudapp.azure.com

> Proyecto final del curso de GitHub Actions, Docker, Cloud Computing y Terraform. Este repo
> contiene **la infraestructura y el despliegue**. El código de la app es privado (ver
> [Qué hay en este repo](#8-qué-hay-en-este-repo)).

---

## 1. Objetivo

**El problema real.** Chinexperience es una app que construí para practicar la escritura de
hanzi y el vocabulario: repaso espaciado, trazos animados, diccionario y escaneo de páginas de
libro con OCR. Solo corría en mi PC (`localhost`) dentro de Docker. No la podía usar desde el
celular cuando estudiaba lejos del escritorio, y nadie más podía usarla.

**El objetivo.** Ponerla en internet de forma que:

1. se abra desde **cualquier dispositivo**, con **HTTPS**;
2. toda la infraestructura esté **escrita como código**, para poder destruirla y recrearla con un comando;
3. publicar una versión nueva sea **automático**, y que **sea imposible publicar una que no pase las pruebas**;
4. los datos estén **protegidos** (backups diarios) y yo me **entere si se cae**;
5. **no cueste dinero**: todo cabe en el crédito de Azure for Students (~100 USD al año, sin tarjeta).

---

## 2. Arquitectura

```
 Yo: git tag v5 + git push origin v5
            │
            ▼
 GitHub Actions: prueba (9 gates) ──► construye ──► Docker Hub (privado)
                                                   :v4, :v5...  y  :prod
                                                          │
                          la VM pregunta cada 15 min ◄────┘

 Cualquier navegador                       UptimeRobot (revisa /api/health
            │  HTTPS                       cada 5 min y avisa si se cae)
            ▼
 ┌──────────────── Azure (región North Central US) ─────────────────┐
 │                                                                   │
 │  rg-chx-network-prod   (la RED: cambia poco)                      │
 │    IP pública fija + nombre DNS gratis                            │
 │    Firewall (NSG): 80 y 443 abiertos · 22 (SSH) solo desde mi IP  │
 │    Red privada (VNet) y subred                                    │
 │            │                                                      │
 │  rg-chx-app-prod       (la APP: se puede destruir y recrear)      │
 │    VM Ubuntu (2 CPU, 1 GB RAM + 2 GB swap)                        │
 │      Docker:  Caddy (HTTPS) ──► app (Chinexperience)              │
 │      Base SQLite en el disco                                      │
 │      Actualización sola cada 15 min (si hay :prod nueva)          │
 │    Alertas: VM caída · poca memoria · sin créditos de CPU         │
 │      Backup diario a las 3:00 ──────────────┐                     │
 │                                              ▼                    │
 │  rg-chx-data-prod      (los DATOS: sobreviven a todo)             │
 │    Storage de backups (30 días, sin contraseñas)                  │
 │                                                                   │
 │  rg-chx-tfstate        (la MEMORIA de Terraform: nunca se borra)  │
 │    Storage con el "state" de Terraform                            │
 └───────────────────────────────────────────────────────────────────┘
```

Los recursos van en **cuatro grupos, según su ciclo de vida**. Lo que se crea y se borra junto
va junto. Así, destruir la VM para practicar no se lleva ni la IP (la dirección web no cambia),
ni los backups, ni la memoria de Terraform.

---

## 3. Tecnologías

| Tema del curso | Qué se usó | Dónde está |
|---|---|---|
| **Cloud Computing (Azure)** | VM `Standard_B2ats_v2`, VNet, NSG, IP pública estática con DNS, Storage Accounts, **identidad administrada** + RBAC (la VM sube backups sin ninguna contraseña), Azure Monitor (alertas), Cost Management (presupuesto) | `infra/` |
| **Terraform** | Providers `azurerm` y `azurecaf` (nombres según la convención CAF de Microsoft); **backend remoto** en Azure Storage con login de Azure AD (sin claves) y bloqueo; módulos propios (`network`, `vm`); `for_each` sobre mapas (reglas del firewall, grupos, alertas); `lifecycle` (`prevent_destroy`, `ignore_changes`); `templatefile`; variables con `validation` | `infra/bootstrap/`, `infra/terraform/` |
| **Docker** | Imagen **multietapa** (la final no lleva compiladores ni código del frontend, corre sin root); **compose override** para producción sin tocar el compose base; **Caddy** con certificado HTTPS automático de Let's Encrypt; Docker Hub privado, con etiquetas por versión | `Dockerfile`, `docker-compose.yml`, `deploy/` |
| **GitHub Actions** | **Dos workflows.** `desplegar.yml` (CD, corre en el repo privado de la app): se dispara **solo con etiquetas `v*`**, construye, corre typecheck + 9 gates **dentro de la imagen** y, solo si pasan, publica. Usa caché de capas, secretos, tope de 30 min y cancela las corridas repetidas. `validar-infra.yml` (CI, **corre aquí** en cada push y PR): Terraform `fmt` + `validate` con matriz, `shellcheck` y validación del compose, en paralelo y sin secretos | `.github/workflows/` |
| **Linux / operación** | **cloud-init** (la VM se configura sola al nacer: Docker, swap, carpetas); **timers de systemd** para el backup diario y para la actualización automática | `infra/terraform/cloud-init.yaml`, `deploy/backup/`, `deploy/update/` |
| **Monitoreo** | Alertas de Azure Monitor en Terraform + **UptimeRobot** sobre `/api/health` | `infra/terraform/monitoring.tf` |

---

## 4. Cómo se publica una versión

```bash
git tag v5
git push origin v5
```

Eso es todo. Detrás pasa esto:

1. **GitHub Actions** construye la app y corre el typecheck y los **9 gates**, unas pruebas que,
   entre otras cosas, crean dos cuentas y comprueban que ninguna puede ver los datos de la otra.
2. **Si algo falla, se para ahí**: no se publica nada y la app sigue con la versión anterior.
3. Si todo pasa, sube la imagen a Docker Hub como `v5` y como `prod`.
4. **La VM** revisa cada 15 minutos si hay una `prod` nueva. Si la hay, la descarga, reinicia la
   app, **espera a que el healthcheck diga que está sana** y borra la imagen vieja.

**Por qué la VM "jala" en vez de que GitHub "empuje" por SSH:** GitHub no tiene IPs fijas, así
que para entrar por SSH habría que abrir el puerto 22 a todo internet, o guardar permisos de
Azure en GitHub. Así, **GitHub nunca entra a la VM**, y el puerto 22 sigue abierto solo a mi IP.

**Volver atrás** es cambiar `:prod` por `:v4` en el `.env` de la VM y correr `docker compose up -d`.

---

## 5. ¿Se alcanzó el objetivo?

**Sí.** La app está en línea, con HTTPS, y se puede usar desde cualquier celular o computador.

| Objetivo | Resultado |
|---|---|
| Abrirla desde cualquier dispositivo, con HTTPS | ✅ En línea en `*.cloudapp.azure.com`, con certificado de Let's Encrypt que se renueva solo |
| Infraestructura como código, recreable | ✅ 28 recursos de Azure, todos en Terraform. Se probó **destruir y recrear** la parte de la app: volvió idéntica, con la misma IP y la misma dirección |
| Publicar automático y sin poder romper | ✅ 2 comandos. Ninguna versión llega a la VM sin pasar las 10 comprobaciones |
| Datos protegidos y aviso si se cae | ✅ Backup diario verificado (`PRAGMA integrity_check`) a Azure, con retención de 30 días; **restauración probada**: el backup vuelve y la app arranca con esos datos; alertas por correo |
| Sin costo de bolsillo | ✅ ~4 USD/mes estimados, dentro del crédito de estudiante; presupuesto con aviso al 50 % y al 90 % |

**Lo que costó, o quedó a medias, dicho con honestidad:**

- **El escaneo (OCR) usa Tesseract en la nube, no PaddleOCR.** Paddle lee mejor, pero necesita
  ~940 MB y la VM tiene 1 GB. Siguiente paso: que el OCR corra en el navegador de cada persona.
- **Hubo errores que solo aparecieron en producción.** Guardar una palabra daba 502: la app leía
  un archivo de 109 MB entero en memoria. Se arregló leyendo por trozos (ver métricas).
- **Medir destapó un error.** La primera medición (v5) no terminaba: la VM respondía "Skipped".
  `docker compose pull` respeta el `pull_policy: missing` del compose de producción, así que con
  `:prod` ya presente nunca bajaba la versión nueva. Se cambió por `docker pull` y la v6 se midió
  ya con el arreglo. Sin la métrica, el error habría seguido escondido.
- **Pendiente:** que GitHub Actions también corra `terraform plan` contra Azure en cada PR (hoy
  `validar-infra.yml` hace `fmt` + `validate` sin conectarse), si la cuenta de estudiante deja
  crear el permiso que hace falta.

---

## 6. Métricas

Todas medidas, ninguna estimada salvo donde se indica.

| Qué | Antes | Después | Cómo se midió |
|---|---|---|---|
| **Publicar una versión** | ~8 comandos a mano en 3 sitios: build y push en el PC, SSH a la VM, editar `.env`, pull, reiniciar, comprobar | **2 comandos** (`git tag` + `git push`) | — |
| **De la etiqueta a la app nueva en línea** | Manual, y solo si estaba en el PC | **17 min 1 s** sin tocar nada (v6): 5 min 48 s en GitHub, 10 min 16 s esperando el turno de la VM, 44 s de descarga y 8 s de reinicio hasta quedar sana. Según cuándo toque el turno: de ~7 a ~22 min | Inicio de la corrida (`gh run view`), registro de la VM (`journalctl`) y la primera respuesta de `/api/health` con `"version":"v6"` (sondeo cada 10 s) |
| **Tiempo de mi parte** | ~8 comandos y estar pendiente | **2 comandos**, unos segundos | — |
| **Corte durante la actualización** | Lo que tardara a mano | **~7 s** (de "Recreate" a "Healthy") | Registro de la VM |
| **Pruebas antes de publicar** | Se corrían a mano, si me acordaba | **10 comprobaciones obligatorias** (typecheck + 9 gates) en cada publicación | Workflow |
| **Caché del pipeline** | 4 min 30 s en frío, construyendo y probando | 1 min 36 s – 2 min 12 s con caché, para el mismo trabajo | Los 4 intentos de la v4 en GitHub Actions |
| **Memoria al guardar una palabra** | 868 MB, y la app moría con un 502 (le tocaban 332 MB) | **~50 MB (−94 %)** | Heap de Node antes y después de leer el corpus por trozos |
| **Memoria del escaneo (OCR)** | ~940 MB con PaddleOCR (`exit 137`, el sistema lo mataba) | **~300 MB (−68 %)** con Tesseract | Pico de memoria del contenedor con la misma foto |
| **Memoria libre de la VM** | — | Mínimo de **275 MB** en 6 h, incluida una actualización (la alerta salta en 75 MB) | Azure Monitor |
| **Infraestructura en código** | 0: todo era mi PC | **28 recursos** de Azure en 4 grupos, 100 % Terraform | `terraform state list` |
| **Costo** | — | **~4 USD/mes** estimados (~45 USD/año, de 100 de crédito); gasto real del 1 al 12 de diciembre: **0,33 USD**, casi todo la IP pública (VM, disco y alertas: 0) | Cost Management (por grupo de recursos) |
| **GitHub Actions** | — | ~5 min por publicación del cupo gratis; el primer día, incluidos 3 intentos fallidos, fueron 15 min | Pestaña Actions |
| **Backups** | Ninguno | Diario, pérdida máxima de 24 h; 30 días en Azure + 7 en la VM; **restauración probada** | Timer de systemd + regla de ciclo de vida del Storage |
| **Detección de caídas** | Ninguna | **≤ 5 min** (UptimeRobot); alertas de memoria y CPU **antes** de caerse | UptimeRobot + Azure Monitor |

---

## 7. Decisiones (y lo que se descartó)

| Opción | Por qué no |
|---|---|
| **Kubernetes** | Sirve para correr muchas copias de una app; con SQLite solo puede haber una. AKS gastaría el crédito en ~3 meses, y k3s no cabe en 1 GB |
| **Una VM de 4 GB** para que quepa PaddleOCR | ~30 USD/mes: el crédito duraría 3 meses |
| **Azure Bastion** para entrar a la VM | ~140 USD/mes; SSH con llave y restringido a mi IP hace lo mismo para una persona |
| **Que GitHub Actions entre a la VM por SSH** | Habría que abrir el 22 a todo internet. La VM se actualiza sola |
| **El "runner" de GitHub dentro de la VM** | En 2026 se cobra por minuto en repos privados, y no cabe en 1 GB |
| **CI/CD en cada `git push`** | Gastaría minutos en cada cambio pequeño: se publica solo al poner una etiqueta |
| **Azure Backup** | ~5 USD/mes más; un timer + `.backup` de SQLite + Storage cuesta céntimos |
| **Comprar un dominio** | El DNS gratis de Azure basta para tener HTTPS |

---

## 8. Qué hay en este repo

```
infra/
  bootstrap/         Crea el Storage donde Terraform guarda su memoria (se aplica una vez)
  terraform/         La infraestructura: grupos, red, VM, storage, presupuesto, alertas
    modules/network/ VNet, subred, NSG (reglas desde un mapa) e IP pública
    modules/vm/      NIC, VM Ubuntu con identidad administrada
    cloud-init.yaml  Lo que la VM hace sola al nacer
deploy/
  docker-compose.prod.yml   Override de producción (imagen de Docker Hub, Caddy, memoria)
  Caddyfile                 HTTPS automático
  .env.example              Variables de producción (sin secretos)
  backup/                   Backup diario a Azure + script de restauración
  update/                   Actualización automática cuando hay versión nueva
.github/workflows/
  validar-infra.yml   CI de este repo: Terraform, shellcheck y compose en cada push
  desplegar.yml       CD de la app (corre en el repo privado)
Dockerfile, docker-compose.yml    La imagen y el compose base
```

**Sobre el código de la app:** vive en un repo privado. `Dockerfile` y `desplegar.yml` están
copiados de allí y corren allí, que es donde está el código que construyen. Aquí sirven para
mostrar cómo está armado, y como en este repo nunca se suben etiquetas `v*`, ese workflow no se
dispara. El que **sí corre aquí** es `validar-infra.yml`: valida la infraestructura en cada push
(ver la pestaña **Actions** y la insignia de arriba).

---

## 9. Cómo reproducirlo

Requisitos: una suscripción de Azure, Azure CLI con `az login`, Terraform ≥ 1.6 y una llave SSH.

```bash
# 1. La memoria de Terraform (una sola vez)
cd infra/bootstrap
cp terraform.tfvars.example terraform.tfvars    # tu subscription_id
terraform init && terraform apply

# 2. La infraestructura
cd ../terraform
cp terraform.tfvars.example terraform.tfvars    # suscripción, tu IP, tu correo, tu llave SSH
terraform init -backend-config=backend.hcl      # backend.hcl con los datos del paso 1
terraform plan                                   # leerlo buscando "destroy" antes de seguir
terraform apply

# 3. En la VM (ssh con: terraform output -raw ssh_command)
#    copiar deploy/ a /opt/chinexperience, crear el .env desde deploy/.env.example,
#    instalar los timers de deploy/backup y deploy/update, y:
docker compose up -d
```
