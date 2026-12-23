{{/*
Stops the command when a channel is enabled before its credentials are in the Secret. Without this
check Kubernetes stops the running Mira first, and the new pod cannot start. "helm template" has no
cluster to ask, so it skips the check.
*/}}
{{- define "mira.requireSecretKeys" -}}
{{- $secret := lookup "v1" "Secret" .root.Release.Namespace .root.Values.existingSecret -}}
{{- if $secret -}}
{{- range .keys -}}
{{- if not (get ($secret.data | default dict) .) -}}
{{- fail (printf "%s.enabled is true, but the Secret %s has no %s. Add it and run the command again." $.channel $.root.Values.existingSecret .) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
