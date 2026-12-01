# Lab 6 IaC en AWS

Laboratorio UCU: red, EC2 con nginx, S3 privado y estado remoto con bloqueo.
AWS `us-east-1`; owner `UCU-brunocanepa`; una instancia `t3.micro`.

**Los recursos permanecen activos para capturas de consola, a pedido del usuario.**
No se ejecutó destroy ni se revocaron las credenciales. La limpieza se completa
después de las capturas.

## Ejecución local y CI

Usar OpenTofu **1.12.6**, igual que GitHub Actions. El estado y el lockfile usan
`registry.opentofu.org`; alternar con Terraform puede requerir migrar providers.

```bash
./scripts/install-tofu.sh 1.12.6
export PATH="$HOME/.local/bin:$PATH"
aws sts get-caller-identity
TF_DIR=aws ./scripts/tf.sh plan
TF_DIR=aws ./scripts/tf.sh apply
```

Las credenciales se configuran fuera del repositorio con `aws configure` o
variables de entorno. La identidad local verificada es `iac-lab-user`; los
secretos existentes de GitHub siguen autenticando el pipeline. No pegar claves
en documentación, issues ni capturas.

El script ejecuta fmt, init, validate y plan/apply/destroy. Apply usa un plan
binario guardado y valida HTTP con el entorno configurado, además del contenido
de `evidencia.txt` en S3. Los cambios de infraestructura hacia main disparan apply;
los PR ejecutan plan; workflow_dispatch permite las tres acciones. Los commits
solo de documentación no despliegan. Backend locking y concurrency evitan
escrituras simultáneas; plan, apply y destroy esperan hasta 60 s por el lock.

## Resultados verificados

Repositorio: https://github.com/BrunoCanepa/ucu-iac-aws-lab

| Prueba | Resultado y evidencia |
|---|---|
| Pipeline base | [PR #3](https://github.com/BrunoCanepa/ucu-iac-aws-lab/pull/3), [apply + HTTP + S3 correctos](https://github.com/BrunoCanepa/ucu-iac-aws-lab/actions/runs/46569277140) |
| 1. CostCenter | [PR #4](https://github.com/BrunoCanepa/ucu-iac-aws-lab/pull/4): 0 altas, 10 cambios en sitio, 0 bajas. Tag confirmado en EC2. |
| 2. Mensaje | [PR #5](https://github.com/BrunoCanepa/ucu-iac-aws-lab/pull/5): 1 alta, 0 cambios, 1 baja. EC2 reemplazada; ID/IP nuevos y página nueva verificados. |
| 3. CIDR local | [PR #6](https://github.com/BrunoCanepa/ucu-iac-aws-lab/pull/6): 0 altas, 1 cambio en sitio, 0 bajas. Curl local correcto; [smoke del runner falló](https://github.com/BrunoCanepa/ucu-iac-aws-lab/actions/runs/46570062076). |
| Restaurar CIDR | [PR #8](https://github.com/BrunoCanepa/ucu-iac-aws-lab/pull/8): restaurado 0.0.0.0/0; [apply y smoke correctos](https://github.com/BrunoCanepa/ucu-iac-aws-lab/actions/runs/46571192093). |
| 4. VM grande | [PR #7](https://github.com/BrunoCanepa/ucu-iac-aws-lab/pull/7): t3.xlarge rechazado por validación; [CI roja](https://github.com/BrunoCanepa/ucu-iac-aws-lab/actions/runs/46570075381). Cerrada sin merge; nunca se aplicó. |
| 5. Drift | [PR #9](https://github.com/BrunoCanepa/ucu-iac-aws-lab/pull/9): CostCenter editado fuera de IaC con AWS CLI. Plan manual y CI: 0 altas, 1 cambio en sitio, 0 bajas; [apply](https://github.com/BrunoCanepa/ucu-iac-aws-lab/actions/runs/46571540788) restaura manual-drift → lab-ucu. |
| Plan manual | [workflow_dispatch exitoso](https://github.com/BrunoCanepa/ucu-iac-aws-lab/actions/runs/46569684064) |

El estado ya contenía la infraestructura al iniciar la sesión autenticada. El
primer plan no cambiaba infraestructura. Un apply inicial de CI chocó con el lock
de un plan local; el reintento fue correcto y se agregó espera al apply guardado.

## Recursos para las capturas de consola

Elegir región **N. Virginia / us-east-1**. Capturar las pantallas reales antes del
destroy, con IDs y pestaña de etiquetas visibles donde corresponda.

| Pantalla | Recurso |
|---|---|
| EC2 → Instances | `i-0154e1aaa9071a677` (`ucu-lab-dev-vm`), running, t3.micro, etiquetas incluyendo CostCenter=lab-ucu |
| VPC → Your VPCs | `vpc-027e1c79ade698458`, CIDR 10.10.0.0/16 |
| VPC → Subnets | `subnet-05a424622c6f20d2a`, CIDR 10.10.1.0/24 |
| EC2 → Security Groups | `sg-0a989466b6cffffae`, inbound únicamente TCP 80 desde 0.0.0.0/0 |
| S3 → bucket de aplicación | `ucu-lab-dev-9d47e3`: evidencia.txt, etiquetas, versionado y bloqueo público |
| S3 → bucket de estado | `rstatebucket-brunocanepa-2026` → `lab-v2/terraform.tfstate`, versionado Enabled |

Página actual: http://3.239.242.160

VM original: `i-09023ccf3c515bc6e`, IP `44.200.71.65`; fue reemplazada por el
cambio de mensaje y está terminada. Una entrada terminated puede seguir apareciendo
un tiempo en EC2; no es una segunda VM activa.

```bash
curl http://3.239.242.160
aws s3 cp s3://ucu-lab-dev-9d47e3/evidencia.txt -
```

## Respuestas de cierre

1. CostCenter actualizó 10 recursos en sitio, conservando sus IDs. Cambiar mensaje
   reemplazó EC2 por user_data_replace_on_change=true: cambió el ID y la IP pública.
2. El bucket de estado debe existir antes de init. Crearlo aparte evita una
   dependencia circular y conserva el registro mientras se destruye el laboratorio.
3. El runner tiene otra IP de salida. Al autorizar solo la IP local, la aplicación
   respondió localmente pero el smoke remoto falló; las pruebas dependen de la red.
4. Las claves estáticas permiten acceso hasta revocarse y pueden filtrarse. OIDC
   permite credenciales temporales sin almacenar access keys en GitHub; requiere
   permisos y condiciones de confianza adecuados.
5. EC2 equivale a Azure Linux VM y Google Compute Engine; VPC a Azure VNet y
   Google VPC; S3 a Storage Account con container y Google Cloud Storage.

## Limpieza después de las capturas

1. Ejecutar Actions → iac-cloud → Run workflow → action=destroy sobre main.
2. Verificar state vacío y ausencia de EC2 activa, VPC y bucket del laboratorio.
   La raíz EBS se elimina con la instancia; comprobar que no quedan volúmenes.
3. Vaciar todas las versiones y delete markers del bucket de estado, después de
   verificar que no contiene datos de otros proyectos, y borrarlo.
4. Desactivar las access keys dedicadas de `lab-06-user` e `iac-lab-user` desde
   IAM con una identidad autorizada. La identidad local no tiene permisos IAM
   para administrar claves. Retirar los secretos AWS de GitHub después del destroy.
   Borrar el secreto de GitHub no revoca la clave en AWS.
5. Agregar las capturas de consola y la evidencia de limpieza al PDF final.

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

## Entregables

- [Informe de dos páginas](deliverables/informe-lab-6.pdf): resultados reales y respuestas;
  pendiente agregar capturas de consola y completar limpieza.
- [Anexo D de una página](deliverables/anexo-d.pdf): diez temas con documentación oficial.
- `evidence/`: logs originales de plan/apply, resultados CLI y HTML descargado;
  permanece local e ignorado por Git. No contiene state ni planes binarios.

Los directorios azure/ y gcp/ conservan las alternativas del repositorio base;
este laboratorio desplegó únicamente AWS.
