# gitops-tienda

El repositorio de ejemplos de *Entrega y gobierno del cambio en Kubernetes*.
Aquí viven los manifiestos de la tienda —`web`, `api`, `db`, `cache` y el
resto— y lo que el libro monta encima de ellos, capítulo a capítulo. El código
de la tienda vive en otro repositorio: aquí solo hay manifiestos.

## Un commit por capítulo

Cada capítulo que cambia el repositorio deja un commit cuyo asunto es el título
del capítulo, con el repositorio tal como lo deja su última página. Un capítulo
que no lo cambia no tiene commit: su estado es el del anterior.

| Capítulo | Qué añade al repositorio |
|---|---|
| *El problema, no la solución* | Los manifiestos con los que se desplegó la tienda, en `k8s/`: once ficheros numerados y `opcional/`. Es el primer commit, y todavía no hay nada más. |
| *Empaquetar: YAML plano* | El primer cambio que entra por pull request: las etiquetas `app.kubernetes.io/*` en todo `k8s/`, salvo la plantilla del Job `backups`, que es inmutable. Desde aquí `api` lleva su versión en tres sitios de `40-api.yaml`. El pull request que la sube a `2.2.0` se queda abierto y no está en la historia. |
| *Kustomize en profundidad* | `k8s/` pasa a ser `base/`, con su `kustomization.yaml`, `LOG_LEVEL=info` en `api` y `web-config` fabricado desde `base/nginx.conf`. Nace `entornos/pro/`: la versión de imagen, el HPA (`91-escalado.yaml`), `LOG_LEVEL=warn` y el patch que quita `replicas` de `api`. El `recomendador` pasa a `componentes/recomendador/`. El Gateway espera en `base/opcional/`, fuera de la base, hasta *Estructura de repositorios*. |
| *Helm en profundidad* | La tienda otra vez entera, como chart en `charts/tienda/` (versión `0.5.0`): plantillas, `_helpers.tpl`, `values.yaml` y `values-pro.yaml`, el hook `pre-upgrade` de `backups`, un `helm test` y la CRD de `Promocion` en `crds/`. Depende del library chart `charts/comun/`, con su `Chart.lock`. |
| *Cómo elegir, y qué hay además* | Nada: no tiene commit. `plataforma/external-secrets/` es un ejemplo que se adelanta, y entra en *Secretos en un mundo declarativo*. |
| *Estructura de repositorios* | La forma definitiva: un `CODEOWNERS` que dice quién aprueba cada carpeta, un `.gitignore` con sus patrones anclados y `plataforma/`, que nace casi vacía, con las CRDs de Gateway API y la entrada de la tienda (la `GatewayClass` y el `Gateway`). El `HTTPRoute` `tienda` pasa a `entornos/pro/`, y `base/opcional/` desaparece. |
| *Argo CD* | Nace `argocd/`: el `AppProject` `tienda` (`proyecto-tienda.yaml`) y la `Application` `tienda-pro` sobre `entornos/pro/`, ya con `automated`, `prune` y `selfHeal`. En `base/`, el Job `backups` pasa a ser un hook `PreSync`. Argo CD se instala a mano, fuera del repositorio. |
| *ApplicationSet* | Nacen `entornos/dev/` (una réplica de `web`, `api` y `cache`, `db` sin disco y sin el hook de `backups`) y `entornos/pre/` (dos, dos y tres), los dos con `api` en `2.2.0`, y sus `values-dev.yaml` y `values-pre.yaml` en el chart. En `argocd/`, el `ApplicationSet` `tienda-entornos` fabrica las tres `Application`, con su `syncPolicy` fuera de la comparación para poder pausarlas a mano, y sustituye a `tienda-pro.yaml`; `tienda-pr` (sobre `entornos/pr/`, que es `dev` sin sus objetos Namespace ni `agent`, y con las etiquetas de Pod Security en `managedNamespaceMetadata`) fabrica un entorno por pull request, y el `AppProject` admite `dev`, `pre` y los Namespaces `tienda-pr-*`. |
| *Flux* | Nace `flux/`: lo que deja `flux bootstrap` en `flux/flux-system/` (Flux 2.9.6, con los controladores de imágenes), el `GitRepository` `gitops-tienda`, las `Kustomization` `plataforma` (sobre `flux/plataforma/`, que da a cada chart de `plataforma/` su `HelmRelease`) y `tienda-pro`, los avisos (`notificaciones.yaml`) y el `HelmRelease` `tienda`, que está en la carpeta pero no en la lista que aplica `flux/kustomization.yaml`. |
| *Argo CD frente a Flux* | Nada: no tiene commit. `argocd/` y `flux/` conviven a propósito sobre la misma tienda. |
| *Hablar con el motor* | Nada: no tiene commit. Es el capítulo de la línea de comandos. |
| *Las estrategias y su precio* | El `HTTPRoute` de `entornos/pro/` reparte `/api` por peso, 90 a `api` y 10 a `api-canary`, la candidata: un ejemplo aislado con su Deployment de `tienda/api:2.2.0` y su Service, solo en `pro`. |
| *Despliegue progresivo automático* | `api` deja de ser un Deployment y pasa a ser un `Rollout` de Argo Rollouts en `base/40-api.yaml`, con sus pasos, su `AnalysisTemplate` `tasa-errores` contra Prometheus y el Service `api-canary`; el Deployment `api-canary` desaparece. El puerto del `Rollout` escribe `protocol: TCP`, el valor por defecto, porque la CRD lo rellena y, con `ServerSideApply=true`, Argo CD vería `api` en `OutOfSync` para siempre. Argo Rollouts y su plugin de Gateway API entran en `plataforma/argo-rollouts/`. En `pro` el peso del `HTTPRoute` vuelve a 100/0 y lo mueve el controller; el HPA, los patches y el `replacements` apuntan al `Rollout`, y `tienda-entornos` deja fuera de la comparación los pesos y el hash de los selectores. |
| *Cambios con estado* | La migración de esquema entra como Job en `base/85-migracion.yaml`, `migracion-2-2-0`: un hook de la fase `Sync` en la wave -1, detrás de `db` (-2) y delante de `api` (0), con la imagen de `api` y un `initContainer`, `volcado`, que deja un `pg_dump` en `backups-pvc` si el esquema va por detrás; en `dev` solo espera a `db`, sin volcar. `db-credentials` y la NetworkPolicy de `db` van con ella, en la -2, para que la migración encuentre los del commit, y `backups-pvc` en la -1. Así el Job no espera a nada que el mismo sync no haya creado ya, tampoco en un clúster vacío. `backups` vuelve a ser un CronJob nocturno con siete días de retención en su propio disco, `backups-pvc`, y `dev` deja de necesitar el patch que le quitaba el hook. |
| *Promoción entre entornos* | Las imágenes viajan por `digest`: los tres overlays escriben etiqueta y huella pegadas por una arroba (`2.2.0@sha256:…`), también las de `postgres` y `redis`, y `api` llega a `pro` en `2.2.0`, la misma imagen que `dev` y `pre`. El `replacements` que copiaba la versión a la etiqueta se va, porque copiaría la arroba, y la versión se escribe al lado. Nace `renovate.json`: Renovate abre los pull requests de `dev` y no toca `pre` ni `pro`. |
| *Secretos en un mundo declarativo* | `db-credentials` sale de Git: `base/10-config.yaml` desaparece, y cada entorno trae un `ExternalSecret` (`entornos/<entorno>/db-credentials.yaml`) que lo lee de Vault a través del `ClusterSecretStore` `vault-tienda`. En `plataforma/` entran external-secrets, con el `helmCharts` y el patch que se adelantaron en *Cómo elegir, y qué hay además*, y Reloader, que reinicia `api` cuando el Secret cambia. `.sops.yaml` pone una clave age por entorno y otra para `arranque/`, donde van los secretos del arranque, `github-token`, `gitops-tienda-auth` y `registro` cifrados y `gitops-tienda-firmas` en claro: ninguna `Application` los lee, se descifran y se aplican a mano. `CODEOWNERS` da `arranque/` y `.sops.yaml` a plataforma. |
| *Políticas como código* | Nace `politicas/`, con las seis políticas de Kyverno del catálogo, `ValidatingPolicy` en CEL y todas en `Audit` (nada de `latest`, `requests` obligatorios, registro propio, etiquetas obligatorias, sin `hostPath` y sin `privileged`), la `MutatingPolicy` que pone `app.kubernetes.io/part-of`, y en `politicas/excepciones/` la `PolicyException` de `agent`, que lee `/var/log`. Kyverno 1.20 entra en `plataforma/kyverno/`, con las excepciones habilitadas solo en `plataforma`. La `Application` `politicas` las despliega, y la CI las pasa contra el render de los tres entornos y de la plataforma. Los overlays dicen de qué registro viene cada imagen de la tienda, con `newName: registro.example.com/tienda/…`, y `hack/pruebas/` guarda los casos de `nada-de-latest`, el del puerto del registro incluido. |
| *Cadena de suministro* | La séptima política, `politicas/verificar-firma.yaml`, una `ImageValidatingPolicy`: exige que las imágenes de `registro.example.com/tienda/*` traigan la firma keyless de la CI de `fjvela/tienda`. Entra en `Audit`, con `mutateDigest: false`. La CI pasa a la CLI de Kyverno `--registry`. El `GitRepository` de Flux solo acepta commits firmados (`verify`, modo `HEAD`). |
| *Bootstrap y el huevo y la gallina* | `plataforma/` se completa y se ordena por waves, una por carpeta: el CNI y el driver CSI adoptados (-3), las CRDs de todos en `plataforma/crds/` (-2), cert-manager con `tienda-tls`, el controlador de Gateway API y external-secrets (-1), el `Gateway`, Argo Rollouts, Reloader y Kyverno (0) y Prometheus (1). Los Namespaces `plataforma` y `observabilidad` pasan de `base/` a `plataforma/`. Argo CD se gestiona a sí mismo desde `plataforma/argocd/` —base remota con el `ref` fijado, sus ConfigMaps y los dos `AppProject`—, y en `argocd/` nace la aplicación raíz con sus hijas `argocd`, `plataforma` y `politicas`. En `entornos/pro/`, `reports` recibe su ServiceAccount, `reports-sa`, con el rol de IAM, y el bucket de informes. |
| *Flotas* | Nace `clusters/`: doce directorios, `<región>/<entorno>` en `eu-west`, `eu-central` y `us-east` por `dev`, `pre`, `pro-a` y `pro-b`, cada uno un overlay sobre su entorno; los de producción apuntan `api`, la migración y `backups` a la primaria de su región y `us-east/pro-a` pide seis réplicas de `web`. `entornos/pro/` deja de desplegar la `db` con un `$patch: delete`. En `argocd/`, `tienda-flota`, `plataforma-flota` y `politicas-flota` fabrican la tienda, la plataforma y las políticas en los doce, las dos últimas por olas, y sustituyen a `tienda-entornos` y a las `Application` `plataforma` y `politicas`. Los dos `AppProject` ganan las tres ventanas de producción, y el `CODEOWNERS`, una línea por región. |
| *Cuando GitOps falla* | Nada: no tiene commit. Es el capítulo de los fallos, sobre el repositorio de *Flotas*. |
| *Gobierno* | Nada: no tiene commit. El repositorio es el mismo, mirado por quien no despliega. |

## Cómo ver el estado de un capítulo

```sh
git log --oneline --reverse      # un commit por capítulo, en orden
git switch --detach <commit>     # el repositorio como lo deja ese capítulo
git switch main                  # de vuelta al final
```

Cuando existan las etiquetas, que las crea `hack/etiquetar.sh`, cada capítulo
que cambia el repositorio tiene la suya, `cap/NN-<nombre>`, con el número del
capítulo en el libro. El capítulo 1 no tiene: el repositorio nace en el 2.

```sh
git tag -l 'cap/*'
git switch --detach cap/02-yaml-plano
```

## Las imágenes

`tienda/api:2.1.0` y las demás `tienda/*` son nombres del libro y no existen en
ningún registro. Las publicadas de verdad son estas, y cada una se construyó
una sola vez, así que su `digest` no cambia:

| En los manifiestos | Publicada |
|---|---|
| `tienda/web:1.4.2` | `ghcr.io/fjvela/tienda-web:1.4.2` |
| `tienda/web:1.5.0` | `ghcr.io/fjvela/tienda-web:1.5.0` |
| `tienda/api:2.1.0` | `ghcr.io/fjvela/tienda-api:2.1.0` |
| `tienda/api:2.2.0` | `ghcr.io/fjvela/tienda-api:2.2.0` |
| `tienda/reports:1.0.3` | `ghcr.io/fjvela/tienda-reports:1.0.3` |
| `tienda/holgazan:0.9.0` | `ghcr.io/fjvela/tienda-holgazan:0.9.0` |

`postgres:16-alpine`, `redis:7-alpine` y `fluent/fluent-bit:3.0` son las
públicas de siempre. `tienda/recomendador:1.0.0` no existe en ningún sitio, y
da igual: sin una GPU el `recomendador` se queda en `Pending` y el kubelet ni
llega a pedirla.

La versión que corre en un entorno está en su overlay, nunca en la base: la de
`base/` es solo la de partida. Desde *Promoción entre entornos* los overlays
fijan cada imagen por `digest`, y son los de las imágenes publicadas: el libro
imprime su principio. Para desplegar con ellas, cambia en el `images:` del
overlay de tu copia solo el nombre; la etiqueta y el `digest` no se tocan:

```yaml
images:
  - name: tienda/api
    newName: ghcr.io/fjvela/tienda-api
    newTag: 2.2.0@sha256:a2211dcfa9a959619c97309ecbecc6ed8be250cb9bcb0093b3fdcd61ea9b4f0f
```

Los tres entornos corren ya `api` `2.2.0`, y `crane digest
ghcr.io/fjvela/tienda-api:2.2.0` devuelve el mismo `digest` que fijan.

## Comprobar sin clúster

`.github/workflows/validar.yaml` renderiza todo lo que haya en el árbol —cada
directorio con `kustomization.yaml` con `kustomize build`, cada chart con
`helm template`, y los directorios de YAML plano tal cual— y lo pasa por
`kubeconform`. Después cuenta que el patch de external-secrets llegue a lo que
se va a aplicar, y pasa las políticas de `politicas/` por la CLI de Kyverno.
A mano, con lo que hay hoy:

```sh
kustomize build entornos/pro | kubeconform -strict -ignore-missing-schemas -summary
kustomize build clusters/eu-west/pro-a                            # lo que recibe un clúster de la flota
kustomize build --enable-helm plataforma                          # los add-ons salen de sus charts
diff -u <(kustomize build base) <(kustomize build entornos/pro)   # lo que pro tiene de particular

helm package charts/comun -d charts/tienda/charts                 # el registro de comun es ficticio
helm template tienda charts/tienda -n tienda -f charts/tienda/values-pro.yaml

kustomize build --enable-helm plataforma/external-secrets | grep -c preStop   # 0 es un patch que no aplicó
SOPS_AGE_KEY_FILE=arranque.agekey sops --decrypt arranque/github-token.enc.yaml
```

### Las políticas, sin clúster

Es el último paso del workflow. Las políticas salen de la rama y los
manifiestos, del render de cada entorno, uno por pasada y con la plataforma al
lado, como en su clúster. Para `pro`, a mano:

```sh
kustomize build entornos/pro > /tmp/pro.yaml
kustomize build --enable-helm plataforma > /tmp/plataforma.yaml
yq 'select(.kind == "CustomResourceDefinition")' /tmp/plataforma.yaml > /tmp/crds.yaml
kyverno apply politicas/ --exceptions-within-policies \
  --crd-paths /tmp/crds.yaml -f hack/kyverno-namespaces.yaml \
  --resource /tmp/pro.yaml --resource /tmp/plataforma.yaml \
  --registry --output-dir /tmp/mutados
```

Termina así, con las siete en `Audit`:

```text
pass: 117, fail: 44, warn: 0, error: 0, skip: 6
```

Los 44 fallos son tres conversaciones: 24 de `registro-propio` (lo que no viene
de `registro.example.com`: las imágenes públicas de `cache`, `backups`, el volcado de la migración y `agent`, y los
charts de `plataforma/`), 12 de
`requests-obligatorios` (los
controladores de los charts de `plataforma/`) y 8 de `etiquetas-obligatorias`
(los Deployments de los charts de `plataforma/`, sin `component`). El CNI y el
driver CSI no salen: viven en `kube-system`, que las seis excluyen. El `skip`
es la excepción de `agent` y la mutación que no tuvo nada que poner. La CLI
cuenta como fallo también lo que está en `Audit` y sale con 1: `--audit-warn`
no hace nada con las políticas en CEL. Por eso el workflow la pasa dos veces
por entorno, todas para leer y solo las que estén en `Deny` para romper.
`verificar-firma` no sale en la cuenta: mira Pods, no genera reglas para los
controladores, y en el render no hay ningún Pod.

## Levantarlo sobre un clúster vacío

Desde *Bootstrap y el huevo y la gallina*, dos pasos a mano y una espera:

```sh
kubectl apply -k plataforma/argocd/ --server-side --force-conflicts   # Argo CD y los dos AppProject
kubectl apply -f argocd/raiz.yaml                                     # la raíz despliega todo lo demás
kubectl get application -n argocd -w                                  # la espera: quién ha llegado y quién falta
```

El primer comando puede fallar la primera vez, porque los dos `AppProject` van
en la misma tanda que su CRD: se repite tal cual. Y `argocd app wait raiz` no
sirve para la espera hasta que estén dados de alta todos los clústeres y
aplicado `github-token`: sin ellos hay `ApplicationSet` en `Degraded`, y la
raíz hereda su salud.

Antes, mira *Lo que no está en el repositorio* y *En qué se aparta del libro*:
la plataforma adopta un CNI y un driver CSI que tienen que ser los del clúster.

Desde *Flotas*, cuánta tienda sale depende de las etiquetas del Secret con el
que cada clúster se registró en Argo CD: `region` (`eu-west`, `eu-central` o
`us-east`) y `entorno` (`dev`, `pre`, `pro-a` o `pro-b`). Un clúster sin
ellas no recibe nada. Las pone quien crea el clúster; a los tres de antes hay
que añadirles `region: eu-west`, y al de producción, `entorno: pro-a`.

### Jubilar `tienda-entornos` y las `Application` `plataforma` y `politicas`

Si vienes del estado de *Bootstrap y el huevo y la gallina*, el orden importa,
porque la raíz poda lo que sale de `argocd/` y `plataforma` y `politicas`
llevan finalizer:

1. Entran `clusters/`, `tienda-flota.yaml`, `plataforma-flota.yaml` y
   `politicas-flota.yaml`, con los Secrets de clúster ya etiquetados. Espera a
   que las treinta y seis `Application` nuevas estén `Synced` y `Healthy`.
2. Quita el finalizer a las viejas `plataforma` y `politicas`, para que
   borrarlas no se lleve lo que desplegaron: `argocd app delete plataforma
   politicas --cascade=false`, con la
   raíz parada (`argocd app set raiz --sync-policy none`), porque si no la
   vuelve a crear con su finalizer.
3. Entra el commit que borra `tienda-entornos.yaml`, `plataforma.yaml` y
   `politicas.yaml`.
   `tienda-entornos` lleva `preserveResourcesOnDeletion`, y sus `Application`
   no llevan finalizer: la poda las quita y deja la tienda donde está.
4. Vuelve a encender la raíz con `argocd app set raiz --sync-policy automated
   --auto-prune --self-heal`.

## Lo que no está en el repositorio

Las credenciales no entran en Git. `db-credentials` la escribe external-secrets
desde Vault: hace falta un Vault en `https://vault.tienda.example.com` con el
método `kubernetes` y el rol `tienda`, y un secreto con `username` y `password`
en `kv`, en `tienda/dev/db`, `tienda/pre/db` y `tienda/pro/db`. Las claves
privadas de age tampoco están: las cuatro públicas de `.sops.yaml` son de
ejemplo, y para abrir lo cifrado de `arranque/` hay que generar las tuyas,
volver a cifrarlo y aplicarlo descifrado: `github-token` (el generador de pull
requests de `tienda-pr`), `gitops-tienda-auth` (con el que Flux lee el
repositorio) y `registro` (el del registro de imágenes, en `plataforma`).
`gitops-tienda-firmas` va en claro, porque son claves públicas: la de GitHub,
que firma los *squash*, y la de quien empuje a `main` sin pasar por un pull request. Y hay que crear a mano en el clúster:
`argocd-notifications-secret` con la clave `slack-token` (los avisos al canal
`tienda-guardia`), y en Flux
`flux-system` (la clave que crea `flux bootstrap`),
`slack-webhook` y `github-webhook-token`. Lo mismo los Secrets de los
clústeres de la flota, que registra la capa de infraestructura con sus
etiquetas `region` y `entorno`.

La migración usa la herramienta que trae la imagen de `api`, con los ficheros
SQL de su versión: con `args: ["migrate", "up"]` el contenedor ejecuta
`/api migrate up`, que aplica lo que falte y no hace nada si el esquema ya
está al día. Si la base de datos va por delante de la imagen, se niega.

El `AnalysisTemplate` le pregunta a `http://prometheus.observabilidad:9090`,
que instala `plataforma/observabilidad/` desde *Bootstrap y el huevo y la
gallina*; antes, nada lo instala. Y la métrica que lee, `http_requests_total`
con su código, la expone `api` en su puerto `http`. El plugin de
Gateway API de Argo Rollouts se descarga para `linux-amd64`; en nodos `arm64`
hay que cambiar la URL en `plataforma/argo-rollouts/`.

Fuera del repositorio quedan también la StorageClass `fast-ssd`, que es de la
capa de infraestructura, el registro DNS de `tienda.example.com` y la
dirección del `Gateway`.

## En qué se aparta del libro

- **Los dueños del `CODEOWNERS` son usuarios, no equipos.** El repositorio
  vive en una cuenta personal, sin equipos; el equipo que el libro pone en
  cada línea va al lado, como comentario.
- **El primer commit no se llama como en el libro.** El libro lo crea con el
  mensaje «La tienda, tal cual está desplegada»; aquí es «Los manifiestos de la
  tienda, tal cual se desplegaron». El contenido es el mismo.
- **`k8s/` va por delante del repositorio de *Kubernetes 101* en tres
  detalles**, porque el libro los da por hechos: el Service `api` escucha en el
  80 (`web` llama a `http://api`); `web-config` lleva el `nginx.conf` que `web`
  monta con `subPath`, en lugar de `APP_PORT`; y el Namespace `tienda` fija
  `enforce-version` y `warn-version` a `v1.36`, que es lo que hace que el aviso
  de Pod Security diga `restricted:v1.36`. Con el Service en el 80, la ruta de
  `opcional/gateway.yaml` apunta al 80.
- **Kustomize aprende qué es un `Rollout`.** Un patch estratégico sobre un
  kind que Kustomize no conoce no funde las listas: sustituye
  `containers` entera, y `api-log-level.yaml` dejaba a `api` con un contenedor
  sin imagen, sin error. `entornos/pro/` lleva por eso el `openapi:` con el
  esquema que publica Argo Rollouts, y `dev` y `pre`, sus `configurations:`,
  sin las que el campo `replicas` no encuentra a `api` y el build falla. Los
  dos se descargan al renderizar, fijados a un commit y a una versión.
- **`dev` y `pre` no tienen `HTTPRoute`**, así que su `Rollout` pierde el
  `trafficRouting` con un patch y el canary reparte por réplicas. Sin eso, cada
  despliegue se quedaría en el primer paso con `TrafficRoutingError`.
- **`api-canary` está en `base/` desde *Despliegue progresivo automático***, y
  no desde *Promoción entre entornos*: el `Rollout` de la base lo nombra en los
  tres entornos.
- **La migración de Deployment a `Rollout` no está en dos commits.** El libro
  la hace con `workloadRef` y dos pull requests; aquí cada capítulo es un
  commit, y el de *Despliegue progresivo automático* deja el estado final.
- **La versión de la etiqueta se escribe con un patch, no con `labels`.** El
  libro la pone con un bloque `labels` en el overlay, y Kustomize no sabe
  ceñir ese bloque a un objeto: le pondría `2.2.0` a `web`, a `db` y a todo lo
  demás. Va en un patch JSON sobre `api` (y sobre `web` en `dev` y `pre`).
- **El overlay de `pro` que imprime el libro es el de antes de promocionar**,
  con `api` en `2.1.0@sha256:88b7…`; aquí está el de después, con la línea de
  `api` cambiada, `httproute.yaml` en `resources` y el `openapi:` de *Despliegue
  progresivo automático*.
- **La cuarta comprobación de la CI no está.** Que el `digest` exista en el
  registro y lo haya firmado tu cadena es una llamada a
  `registro.example.com`, que no existe.
- **El nombre de la base de datos ya no sale del Secret.** El `ExternalSecret`
  del libro trae `username` y `password`, y nada más: `db`, `api`, `backups` y
  `reports` escriben `tienda` donde antes leían la clave `database`, como hace
  la migración.
- **El `ClusterSecretStore` vive con external-secrets**, en
  `plataforma/external-secrets/vault-tienda.yaml`, y entra por el
  `kustomization.yaml` del libro con un `resources` de más.
- **Reloader necesita una línea para los `Rollout`.** Su chart solo da permiso
  sobre ellos si el clúster los sirve, y al renderizar no hay clúster: el
  `helmCharts` le dice que sí con `apiVersions`.
- **`verificar-firma` no sale de `Audit`.** El libro la enseña ya en
  `Enforce` y con `mutateDigest: true`, que es el paso siguiente; aquí está en
  el estado con el que entra.
- **`tienda-flota` lleva el `ignoreDifferences` de `tienda-entornos`.** El
  libro la enseña sin él, y entonces `selfHeal` y Argo Rollouts vuelven a
  turnarse el peso del `HTTPRoute` y el hash de los selectores.
- **Solo `us-east/pro-a` pide seis réplicas de `web`**, como dice el mapa del
  libro, aunque `pro-a` y `pro-b` se reparten el tráfico de la región a partes
  iguales. Y no hay overlay que cambie la clase de almacenamiento de
  `eu-central`: el libro no dice cómo se llama.
- **La ventana del viernes sigue en el `AppProject` `tienda`**, nombrando a
  `tienda-pro`, que ya no existe: es la que el libro enseña en la salida de
  `argocd proj windows list tienda`. Las tres nuevas están en los dos
  proyectos, cada una con los tres patrones.
- **La plataforma adopta un CNI y un driver CSI concretos: Cilium y el de EBS.**
  El libro no dice cuáles. Los dos se instalan con los `values` de serie, y
  adoptar es justo lo contrario: los `values` tienen que ser los de la
  instalación que ya corre en el clúster. En un clúster con otra red, como
  `kind` o `k3s`, hay que quitar `cilium` y `aws-ebs-csi-driver` de
  `plataforma/kustomization.yaml` antes del primer sync.
- **La `GatewayClass` la crea el controlador.** El chart de NGINX Gateway
  Fabric fabrica la suya y solo atiende a esa, así que se llama
  `tienda-gateway-class` y sale de `gateway.yaml`. Las CRDs propias del
  controlador (`gateway.nginx.org`) van con él: la lista de `plataforma/crds/`
  del libro tiene cinco ficheros y no las nombra.
- **`tienda-tls` es autofirmado.** Ninguna autoridad pública firma
  `tienda.example.com`; con un dominio de verdad, el `ClusterIssuer` de
  `plataforma/cert-manager/tienda-tls.yaml` pasa a ser uno de ACME.
- **Los Namespaces `plataforma` y `observabilidad` son de `plataforma/`.**
  En `base/` el `Gateway` y los add-ons dependían de que la tienda se
  aplicara antes que ellos, y en Flux `plataforma` esperaba a un Namespace
  que solo creaba `tienda-pro`, que a su vez esperaba a `plataforma`.
- **Las CRDs de `plataforma/crds/` son ficheros generados**, cada uno con el
  comando que lo produce en su cabecera; el de cert-manager y el de Gateway
  API son los que publica cada proyecto, tal cual.
- **Kyverno vigila también `plataforma`.** De serie, su chart excluye el
  Namespace donde se instala, y aquí es `plataforma`: la excepción de `agent`
  no haría falta y `prohibido-privileged` no vería nada. Con
  `excludeKyvernoNamespace: false` le quedan sus propias exclusiones, por
  nombre, en los `resourceFilters` del ConfigMap `kyverno`.
- **El chart sigue llevando `db-credentials`**, con la contraseña de ejemplo
  de siempre: el libro no vuelve a tocarlo.
- **El disco y el horario de las copias son de este repositorio.** El libro
  no imprime el `spec` de `backups-pvc`, donde deja su volcado el Job de
  migración: aquí son 10 GiB de la clase por defecto, y `backups` corre a las
  dos.
- **Flux no construye `plataforma/`.** Desde que los add-ons salen de sus
  charts con `helmCharts`, la `Kustomization` `plataforma` de `flux/` no
  renderiza: Flux no ejecuta Helm dentro de Kustomize. `flux/` se queda como la
  dejó *Flux*, con `tienda-pro` dependiendo de ella.
- **El `HelmRelease` y el chart siguen con `api` como Deployment.** El libro no
  vuelve a tocar `charts/tienda/` después de *Helm en profundidad*. En Flux,
  `tienda-pro` sí mira el `Rollout`, con una expresión CEL para su salud.
- **El registro de `comun` no existe.** `charts/tienda` depende de
  `oci://registro.example.com/charts`, como en el libro, y por eso
  `helm dependency build` falla. Para renderizarlo, empaqueta antes
  `charts/comun` en `charts/tienda/charts/`, que es lo que hace el workflow.
- **El chart y el overlay de producción no salen idénticos.** Además de las dos
  etiquetas de Helm, difieren en lo que cada herramienta hace a su manera: el
  nombre de `web-config` (Kustomize le pone un hash; Helm, una anotación
  `checksum/config`), el orden de las variables de `api` (Kustomize pone
  primero las que parchea), `backups`, que en el chart es el hook
  `pre-upgrade`, el Pod de `helm test`, el Namespace `tienda`, que un chart no
  puede crear porque es el de su release, y el `maxReplicas` del HPA, que el
  `values.yaml` del libro pone a 20 y `91-escalado.yaml` a 10. Desde
  *Despliegue progresivo automático*, además, `api` es un `Rollout` en el
  overlay y un Deployment en el chart.
