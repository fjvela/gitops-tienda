{{/* charts/comun/templates/_helpers.tpl */}}

{{/* Etiquetas comunes a todos los objetos de cualquier chart del equipo */}}
{{- define "comun.labels" -}}
app.kubernetes.io/part-of: tienda
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end }}

{{/* Imagen completa a partir de la clave de una pieza */}}
{{- define "comun.image" -}}
{{ .image }}:{{ .tag }}
{{- end }}
