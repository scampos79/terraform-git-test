# Laboratorio Terraform + Azure + GitHub Actions

Laboratorio práctico de **Infrastructure as Code (IaC)** para administrar recursos de Microsoft Azure con Terraform y validar un flujo de integración y despliegue mediante GitHub Actions.

El objetivo es experimentar con automatización, estado remoto, autenticación federada, planificación de cambios y aprobación manual. **No es una arquitectura de producción.**

## Alcance actual

La rama `main` administra una **Azure Virtual Network (VNet)** con el espacio de direcciones `10.50.0.0/16` y las etiquetas `environment=lab` y `managed_by=terraform`.

El **Resource Group** se obtiene mediante un bloque `data "azurerm_resource_group"`: debe existir antes de ejecutar la configuración actual y **su ciclo de vida no está gestionado por Terraform en este proyecto**. No se documenta aquí cómo fue creado originalmente.

El proyecto todavía **no despliega** máquinas virtuales, subredes, Network Security Groups ni configuraciones de Ansible. El ejercicio de inventario con archivos locales se mantiene separado en la rama `lab/inventario`; por eso `main.tf` está vacío en `main`.

## Tecnologías

| Componente | Uso |
| --- | --- |
| Terraform 1.15.9 | Planificación y administración de infraestructura |
| AzureRM Provider `~> 5.14.0` | Recursos de Azure |
| Azure Blob Storage | Backend remoto para el estado |
| GitHub Actions | CI y CD |
| Microsoft Entra ID y OIDC | Autenticación federada de los jobs |
| GPG | Cifrado del plan transferido entre jobs |
| Bash, Azure CLI y `jq` | Validaciones, operación y resumen del plan |

`versions.tf` acepta Terraform `>= 1.15.0, < 1.16.0`; los workflows instalan explícitamente la versión `1.15.9`. El archivo `.terraform.lock.hcl` fija la selección y los hashes del proveedor.

## Organización del repositorio

```text
.github/workflows/
  terraform-ci.yml       # Validación en push y pull request
  terraform-cd.yml       # Planificación y aplicación manual
azure.tf                 # VNet y consulta del Resource Group
backend.tf               # Estado remoto en Azure Blob Storage
provider.tf              # Configuración de AzureRM
versions.tf              # Restricciones de versiones
validate.sh              # Comprobaciones de CI
plan.sh                  # Plan guardado y señalización de cambios
terraform-cd-public.asc  # Clave pública para cifrar el plan
main.tf                  # Vacío en la rama main
.terraform.lock.hcl
.gitignore
README.md
```

## Infraestructura y estado remoto

La infraestructura declarada actualmente consiste en una VNet dentro de un Resource Group existente. Su ubicación se obtiene del propio Resource Group.

El backend `azurerm` utiliza un **Storage Account y un contenedor preexistentes**, ajenos al ciclo de vida de la configuración Terraform de este repositorio. El acceso al blob de estado se configura con autenticación de Microsoft Entra ID (`use_azuread_auth = true`) y soporte para credenciales de Azure CLI (`use_cli = true`).

El estado **no se guarda en Git**. El backend remoto permite centralizarlo y emplear el mecanismo de bloqueo del backend durante operaciones de Terraform. El contenido del estado puede incluir datos sensibles: el almacenamiento requiere permisos adecuados y no debe hacerse público.

Los nombres reales del Storage Account, contenedor y clave del estado están definidos en `backend.tf` para este entorno. No se repiten en esta documentación porque no son necesarios para explicar el diseño. **Estos identificadores no son credenciales**, pero evitar su repetición reduce la exposición innecesaria. Publicar el repositorio implica que los valores incluidos en los archivos `.tf` también serán visibles.

## Integración continua (CI)

Workflow: [`.github/workflows/terraform-ci.yml`](.github/workflows/terraform-ci.yml)

Se activa en **push a `main`** y **pull requests hacia `main`**. Realiza checkout, instala Terraform, ejecuta `terraform init -input=false` e invoca `validate.sh`.

El script de validación ejecuta:

```bash
terraform fmt -check -diff
terraform validate
terraform plan -detailed-exitcode
```

En el último comando, un código `0` indica ausencia de cambios, `2` indica cambios planificados correctamente y cualquier otro resultado se trata como error. **Detectar cambios no hace fallar el CI ni aplica recursos.**

La autenticación en Azure con `azure/login@v2` y OIDC está condicionada a los **push a `main`**. Sin embargo, `terraform init` y `validate.sh` también se ejecutan en los pull requests. Por eso **no está garantizado que un PR sin acceso al backend y a Azure complete todas las validaciones**; es una limitación pendiente de resolver o probar específicamente.

## Despliegue continuo (CD)

Workflow: [`.github/workflows/terraform-cd.yml`](.github/workflows/terraform-cd.yml)

Se inicia **manualmente** (`workflow_dispatch`). La configuración de concurrencia utiliza el grupo `terraform-cd-lab` y no cancela automáticamente una ejecución en curso.

### 1. Planificar Terraform

El job `terraform-plan`:

1. Obtiene el repositorio e inicia sesión en Azure mediante OIDC.
2. Instala Terraform e inicializa el backend.
3. Ejecuta `plan.sh`, que genera `tfplan` con `terraform plan -input=false -detailed-exitcode -out=tfplan`.
4. Expone `changes=false` cuando el resultado es `0`, o `changes=true` cuando es `2`; otros códigos detienen la ejecución.
5. Si existen cambios, publica en el resumen del job las **direcciones de los recursos** y las **operaciones** previstas, obtenidas con `terraform show -json` y `jq`.
6. Cifra el archivo binario `tfplan` con la clave pública GPG incluida en el repositorio.
7. Publica `tfplan.gpg` como artefacto de GitHub Actions con **retención de siete días**.

El resumen es una ayuda para la revisión, **no una representación detallada de todos los atributos que cambiarán**.

### 2. Aplicar Terraform

El job `terraform-apply` solo se habilita si `changes == 'true'` y utiliza el environment de GitHub **`lab`**, con **revisión manual requerida** según la configuración externa del repositorio.

Una vez obtenida la aprobación, el job:

1. Hace checkout del commit asociado a la ejecución.
2. Se autentica con una **identidad OIDC diferente** de la empleada para planificar.
3. Inicializa Terraform y descarga el artefacto cifrado.
4. Importa la clave privada GPG desde el secreto `TERRAFORM_GPG_PRIVATE_KEY`.
5. Descifra el plan con la passphrase almacenada en `TERRAFORM_GPG_PASSPHRASE`.
6. Ejecuta `terraform apply -input=false tfplan`.

**Se aplica el mismo plan guardado en el primer job**: no se genera otro después de la aprobación. Las identidades federadas, sus permisos en Azure, las reglas del environment y los secretos se configuran **fuera de este repositorio**.

### Esquema del flujo

```text
Push / PR a main
      |
      v
CI: fmt -> validate -> plan (sin apply)

Ejecución manual de CD
      |
      v
Plan (OIDC) -> ¿hay cambios?
                  |              |
                 No             Sí
                  |              |
             Fin sin apply   Resumen + GPG
                                 |
                           Artefacto cifrado
                                 |
                         Aprobación environment lab
                                 |
                         Apply (OIDC diferente)
                                 |
                      Descifrar -> terraform apply tfplan
```

## Pruebas verificadas

| Ejecución de GitHub Actions | Escenario | Resultado observado |
| --- | --- | --- |
| `49016983119` | Cambio en las etiquetas de la VNet | Plan con una modificación, aprobación manual, aplicación exitosa y verificación posterior desde Azure CLI; un plan local posterior no mostró diferencias. |
| `49019398068` | Infraestructura sin diferencias | `changes=false`; job de aplicación omitido. |

Estas pruebas validan **los escenarios indicados**. No equivalen a una auditoría integral de seguridad ni a una certificación para uso en producción.

## Seguridad y decisiones técnicas

- **OIDC:** evita almacenar credenciales estáticas de un service principal para el inicio de sesión de los workflows. La autorización efectiva depende de los permisos asignados a las identidades en Azure.
- **Separación de identidades:** la planificación y la aplicación utilizan distintos client IDs; la separación de privilegios depende de los roles efectivamente configurados.
- **Aprobación manual:** protege la etapa de aplicación cuando el environment `lab` exige revisión.
- **GPG:** protege el plan publicado como artefacto entre jobs. No reemplaza el control de accesos al estado remoto, los secretos, GitHub y Azure.
- **Runner de aplicación:** fijado en `ubuntu-24.04` por un problema de descifrado GPG observado al probar con Ubuntu 26.04 (`Bad passphrase`). El job de planificación utiliza `ubuntu-latest`; la compatibilidad futura debe volver a comprobarse.
- **Revisión del plan:** actualmente el resumen del CD solo presenta recursos y operaciones, por lo que la aprobación no cuenta con el detalle completo de atributos del cambio.

## Uso local

Prerrequisitos: Terraform compatible, Azure CLI autenticada, permisos sobre los recursos y el backend, y Storage Account/contenedor de estado creados de antemano.

```bash
az login
terraform init
bash validate.sh
```

Para consultar un plan desde la terminal sin ejecutarlo:

```bash
terraform plan -detailed-exitcode
```

**Nota:** `validate.sh` acepta el código `2` como un plan válido con cambios. En cambio, `plan.sh` está diseñado para GitHub Actions y utiliza la variable `GITHUB_OUTPUT`; no está pensado como comando local independiente sin ese entorno.

## Limitaciones y próximos ejercicios

- Revisar el comportamiento del CI para pull requests sin autenticación a Azure.
- Mejorar la visibilidad de los cambios específicos antes de aprobar un despliegue.
- Revalidar GPG al actualizar imágenes de los runners.
- Extender la VNet con subnets y NSG.
- Desplegar una o dos VMs Linux pequeñas para prácticas, con apagado y **desasignación** fuera del horario de uso.
- Integrar la configuración de esas máquinas mediante Ansible en una etapa posterior.
- Medir el consumo real de Azure para mantener un laboratorio de bajo costo.

Los ejercicios de Ansible existentes pertenecen a un laboratorio separado: **este repositorio no afirma contener sus playbooks ni tener una integración con Ansible ya implementada**.
