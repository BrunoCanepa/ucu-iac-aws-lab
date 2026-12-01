# lab-iac-cloud — Lab Tema 6: red, VM y almacenamiento en la nube con IaC + pipeline

Elegí **una** nube y trabajá solo en su carpeta.

| Carpeta | Red | VM | Almacenamiento | Backend de estado |
|---|---|---|---|---|
| `aws/`   | VPC + subnet + IGW + SG | EC2 t3.micro (Amazon Linux 2023) | S3 + objeto | `s3` (use_lockfile) |
| `azure/` | VNet + subnet + NSG     | Linux VM B1s (Ubuntu 24.04)      | Storage Account + blob | `azurerm` |
| `gcp/`   | VPC + subnet + firewall | e2-micro (Debian 12)             | Cloud Storage + objeto | `gcs` |

```bash
# 1) completar <nube>/terraform.tfvars y <nube>/backend.hcl
# 2) desde tu máquina
TF_DIR=aws ./scripts/tf.sh plan
TF_DIR=aws ./scripts/tf.sh apply      # incluye smoke test HTTP
TF_DIR=aws ./scripts/tf.sh destroy
# 3) pipeline: .github/workflows/iac-cloud.yml  o  azure-pipelines.yml (cambiar TF_DIR)
```

Usar Terraform en lugar de OpenTofu: `TF_BIN=terraform`.

Versiones fijadas al preparar el material (oct-2026): aws `~> 6.0`, azurerm `~> 4.0`, google `~> 7.0`.
Ya existen azurerm 5.x y google 8.x: migrar de versión mayor queda como desafío.

**Al terminar: ejecutar destroy y borrar el bucket de estado.**

## Estado verificado al 1 de diciembre de 2026

La nube elegida es AWS, región `us-east-1`, owner `UCU-brunocanepa`.
El backend configurado es `rstatebucket-brunocanepa-2026`, key
`lab-v2/terraform.tfstate`, cifrado y bloqueo S3 habilitados.
Se verificó versionado Enabled y acceso autenticado al estado remoto.

Repositorio: https://github.com/BrunoCanepa/ucu-iac-aws-lab
PR de configuración: https://github.com/BrunoCanepa/ucu-iac-aws-lab/pull/3
Plan exitoso: https://github.com/BrunoCanepa/ucu-iac-aws-lab/actions/runs/45523671070
Ese resultado corresponde a un plan de PR, no demuestra un despliegue.
La PR está abierta; `main` conserva el commit inicial. Terraform validate pasa
localmente. La identidad actual es `iac-lab-user`; el estado contiene los recursos
y EC2 `i-09023ccf3c515bc6e` está running. El plan base no cambia infraestructura.

## Continuación del laboratorio

En esta máquina está instalado Terraform, por lo que se usa `TF_BIN=terraform`.
Las credenciales se configuran fuera del repositorio; AWS Academy también requiere
`AWS_SESSION_TOKEN` y renovar los secretos de GitHub cuando caduca la sesión.

```bash
aws sts get-caller-identity
aws s3api get-bucket-versioning --bucket rstatebucket-brunocanepa-2026
aws s3api get-public-access-block --bucket rstatebucket-brunocanepa-2026
TF_DIR=aws TF_BIN=terraform ./scripts/tf.sh plan
TF_DIR=aws TF_BIN=terraform ./scripts/tf.sh apply
terraform -chdir=aws output
terraform -chdir=aws state list
aws s3 cp "s3://$(terraform -chdir=aws output -raw bucket_name)/evidencia.txt" -
```

El apply comprueba HTTP con el entorno configurado y descarga `evidencia.txt`
para comparar su contenido. Guardar la salida y capturas de VM, etiquetas, VPC,
subred, firewall y estado remoto antes de destruir. No guardar state, planes
binarios ni credenciales como evidencias públicas. `evidence/` está ignorado.

Revisar y completar la PR de pipeline; el merge dispara apply en `main`.
Después ejecutar manualmente plan. Cada experimento siguiente necesita su propia
rama y PR desde la base actualizada; conservar URL y salida del plan.

| Cambio requerido | Resultado esperado, aún pendiente de ejecución | Evidencia a registrar |
|---|---|---|
| Agregar `CostCenter = "lab-ucu"` a `local.tags` | Actualización en sitio de recursos etiquetables | Plan sin destrucciones y etiquetas de AWS |
| Cambiar `mensaje` en tfvars | Reemplazo de EC2 por `user_data_replace_on_change` | ID/IP anterior y posterior, curl con mensaje nuevo |
| Restringir `allowed_cidr` a IP local `/32` | El provider AWS puede reemplazar la regla; revisar el plan real | curl local exitoso, smoke de runner fallido; revertir CIDR |
| Usar `instance_type = "t3.xlarge"` | Error de validación | PR fallida; cerrar sin merge ni apply |
| Editar etiqueta de VM en consola | Plan detecta drift y propone restaurar código | Captura antes y plan manual después |

La consigna anticipa actualización en sitio del firewall; con el recurso
`aws_vpc_security_group_ingress_rule` el resultado puede ser reemplazo de la regla.
Anotar la acción observada, sin confundirla con un reemplazo de la VM.

Al terminar, ejecutar destroy manual desde Actions y verificar `terraform state
list` vacío y ausencia de EC2 activa, VPC y bucket del laboratorio. Luego vaciar
**todas las versiones y delete markers** del bucket de estado, borrarlo y revocar
las claves dedicadas al laboratorio. Borrar solo el secreto de GitHub no revoca
una access key en AWS. No revocar claves compartidas con otros proyectos.

## Respuestas de cierre para completar con los planes reales

1. Un cambio en sitio conserva el recurso; un reemplazo destruye y recrea su
   identidad. Los casos esperados son CostCenter y mensaje, respectivamente;
   agregar IDs y acciones observadas después de los experimentos.
2. El backend debe existir antes de init: gestiona el state que necesita el propio
   despliegue. Separarlo permite destruir los recursos sin destruir su registro.
3. El runner usa otra IP de salida. Limitar HTTP a la IP local puede mantener
   funcional la aplicación mientras la prueba remota falla.
4. Las claves estáticas permiten acceso hasta revocarse y pueden filtrarse.
   OIDC permite credenciales temporales, con confianza limitada al repositorio y
   contexto autorizado; sigue requiriendo permisos y condiciones adecuados.
5. EC2 equivale a Azure Linux VM y Compute Engine; VPC a Azure VNet y Google VPC;
   S3 a Storage Account con container y Cloud Storage.

## Anexo D Registro de investigación

| # | Tema y documentación oficial | Hallazgo |
|---|---|---|
| 1 | [Bootstrap S3](https://developer.hashicorp.com/terraform/language/backend/s3) | El backend requiere un bucket ya existente antes de init. |
| 2 | [Versionado del estado](https://developer.hashicorp.com/terraform/language/backend/s3) | Conserva versiones anteriores para recuperar errores o eliminaciones. |
| 3 | [S3](https://developer.hashicorp.com/terraform/language/backend/s3), [Azure](https://developer.hashicorp.com/terraform/language/backend/azurerm), [GCS](https://developer.hashicorp.com/terraform/language/backend/gcs) | S3 usa lockfile con use_lockfile; Azure usa bloqueo de blob; GCS soporta bloqueo nativo. |
| 4 | [cloud-init](https://docs.cloud-init.io/en/latest/explanation/introduction.html) | Inicializa la VM con datos del proveedor; AWS user_data y Azure custom_data suministran arranque; GCP ejecuta startup scripts mediante su agente invitado. |
| 5 | [Lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle), [AWS provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs), [Google labels](https://cloud.google.com/resource-manager/docs/creating-managing-labels) | ignore_changes evita cambios por AMI nueva; default_tags/default_labels aplican metadatos en recursos compatibles; Google restringe caracteres de labels. |
| 6 | [GitHub concurrency](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency) | Serializa ejecuciones del grupo; el bloqueo del backend también protege contra applies locales simultáneos. |
| 7 | [Variables Azure DevOps](https://learn.microsoft.com/en-us/azure/devops/pipelines/process/variables?view=azure-devops&tabs=yaml) | Los secretos deben mapearse explícitamente en env para los scripts. |
| 8 | [aws_instance](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance) | Cambiar user_data reemplaza EC2 cuando user_data_replace_on_change es true; subnet_id también requiere reemplazo. |
| 9 | [prevent_destroy](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle) | Rechaza planes que destruyen el recurso mientras la regla sigue en configuración; no protege si se elimina toda la configuración. |
| 10 | [Direcciones EC2](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/using-instance-addressing.html) | La IPv4 pública automática no es persistente; una IP reservada independiente permite mantener una dirección al cambiar de VM. |

## Entrega pendiente

Crear el PDF final de máximo dos páginas con las evidencias reales, respuestas y
URL del repositorio, más el Anexo D. Todavía faltan el despliegue autenticado,
los cinco experimentos, apply de main, destroy y prueba de limpieza/revocación.
Los resultados esperados de esta guía no sustituyen esas evidencias.
