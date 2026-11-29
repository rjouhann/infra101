{{/* Helpers: named snippets reused by the other templates. */}}

{{/* The name used for every object: the release name, here "hello". */}}
{{- define "hello.name" -}}
{{- .Release.Name -}}
{{- end -}}

{{/* Labels that tie the Deployment to its Service. */}}
{{- define "hello.selector" -}}
app: {{ include "hello.name" . }}
{{- end -}}
