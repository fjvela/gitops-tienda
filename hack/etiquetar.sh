#!/bin/sh
# Crea una etiqueta anotada cap/NN-<slug> en el commit con el que termina cada
# capítulo, buscándolo por su asunto en la historia de main.
#
# Se ejecuta después de firmar la historia (git rebase -S cambia los hashes).
# Es idempotente: una etiqueta que ya apunta a su commit se deja como está, y
# una que apunta a otro (el de antes de firmar) se mueve. No empuja nada.
#
#   hack/etiquetar.sh        crea o mueve las etiquetas
#   hack/etiquetar.sh -n     solo dice lo que haría
#
# NN es el número del capítulo en el libro. El capítulo 1 no tiene etiqueta:
# el repositorio nace en Empaquetar, y sus dos primeros commits son de ese
# capítulo. Los capítulos que no cambian el repositorio no tienen commit ni
# etiqueta: su estado es el del anterior.
set -eu

seco=no
case "${1:-}" in
  -n|--dry-run) seco=si ;;
  "") ;;
  *) echo "uso: $0 [-n]" >&2; exit 2 ;;
esac

cd "$(git rev-parse --show-toplevel)"
rama=${RAMA:-main}
git rev-parse -q --verify "$rama" >/dev/null || { echo "no existe la rama $rama" >&2; exit 1; }

# NN|slug|asunto del commit|título del capítulo (vacío: el mismo asunto)
capitulos() {
  cat <<'FIN'
02|yaml-plano|Empaquetar: YAML plano|
03|kustomize|Kustomize en profundidad|
04|helm|Helm en profundidad|
05|como-elegir|Cómo elegir, y qué hay además|
06|estructura|Estructura de repositorios|
07|argocd|Argo CD|
08|applicationset|ApplicationSet|
09|flux|Flux|
10|argocd-frente-a-flux|Argo CD frente a Flux|
11|hablar-con-el-motor|Hablar con el motor|
12|estrategias|Las estrategias y su precio|
13|despliegue-progresivo|Despliegue progresivo automático|
14|cambios-con-estado|Cambios con estado|
15|promocion|Promoción entre entornos|
16|secretos|Secretos en un mundo declarativo|
17|politicas|Políticas como código|
18|cadena-de-suministro|Cadena de suministro|
19|bootstrap|Bootstrap y el huevo y la gallina|
20|flotas|Flotas|
21|cuando-gitops-falla|Cuando GitOps falla|
22|gobierno|Gobierno|
FIN
}

echo "Etiquetas de capítulo sobre $rama$( [ "$seco" = si ] && echo ' (en seco: no se toca nada)')"

capitulos | while IFS='|' read -r nn slug asunto capitulo; do
  etiqueta="cap/$nn-$slug"
  capitulo=${capitulo:-$asunto}

  # El último commit con ese asunto exacto es el estado al final del capítulo.
  commit=$(git log "$rama" --format='%H%x09%s' | awk -F '\t' -v t="$asunto" '$2 == t { print $1; exit }')
  if [ -z "$commit" ]; then
    echo "  --     $etiqueta: ningún commit se llama «${asunto}»"
    continue
  fi
  veces=$(git log "$rama" --format='%s' | grep -cxF "$asunto" || true)
  if [ "$veces" -gt 1 ]; then
    echo "  aviso  $veces commits se llaman «${asunto}»; se usa el último"
  fi

  corto=$(git rev-parse --short "$commit")
  actual=$(git rev-parse -q --verify "refs/tags/$etiqueta^{commit}" || true)
  if [ "$actual" = "$commit" ]; then
    echo "  ok     $etiqueta ya apunta a $corto"
    continue
  fi

  if [ -n "$actual" ]; then
    echo "  mueve  $etiqueta: $(git rev-parse --short "$actual") -> $corto $asunto"
    [ "$seco" = si ] || git tag -f -a "$etiqueta" -m "Capítulo: $capitulo" "$commit" >/dev/null
  else
    echo "  crea   $etiqueta -> $corto $asunto"
    [ "$seco" = si ] || git tag -a "$etiqueta" -m "Capítulo: $capitulo" "$commit"
  fi
done

echo "Nada se ha empujado. Para publicarlas: git push origin 'refs/tags/cap/*'"
