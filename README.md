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



