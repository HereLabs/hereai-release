# HereAI releases

Official application images are distributed through GitHub Container Registry. Each stable release has a full version tag.

To pull the newest stable release without a GHCR login, use:

```sh
docker pull --platform linux/amd64 ghcr.io/herelabs/hereai-release:latest
```

The `latest` tag moves when a newer stable version is published. Use a full version tag to keep an installation on a specific release.

## Install 1.3.1

The public application image runs on Linux AMD64. Pull it without a registry login:

```sh
docker pull --platform linux/amd64 ghcr.io/herelabs/hereai-release:1.3.1
```

Clone this repository to use either [Docker Compose](#docker-compose) on one Linux host or [Helm](#helm) on Kubernetes. Both install one Mira application instance with PostgreSQL and persistent storage. You need a public hostname, an HTTPS Subscription Hub URL from your deployment contact and a subscription purchase key for activation.

```sh
git clone https://github.com/HereLabs/hereai-release.git
cd hereai-release
```

### Docker Compose

Point your hostname at the server and allow inbound TCP 80 and 443 for Caddy's automatic HTTPS. In the `compose` directory, create a private configuration on first install:

```sh
cd compose
umask 077
cp .env.example .env
```

Set `DOMAIN` to the bare hostname and `MIRA_SUBSCRIPTION_HUB_URL` to your Subscription Hub’s HTTPS URL. Generate a database password with `openssl rand -hex 32` and save it as `POSTGRES_PASSWORD` in `.env`. Keep these settings and the named volumes across upgrades.

```sh
docker compose config --quiet
docker compose pull
docker compose up -d
docker compose ps
```

### Helm

From the repository root, use a Kubernetes 1.31+ cluster with Linux AMD64 capacity, a ReadWriteOnce StorageClass and an ingress controller configured to redirect HTTP to HTTPS. Point your hostname at the ingress. Use a dedicated namespace for each installation.

```sh
kubectl create namespace mira
openssl rand -hex 32 | tr -d '\n' | kubectl -n mira create secret generic mira-secrets --from-file=postgres-password=/dev/stdin
```

Run the Secret command once on first install. Provision a TLS Secret named `mira-tls` in that namespace for your hostname, using your certificate manager or your certificate and key. Create `my-values.yaml` **outside** the chart directory. Substitute your hostname, Subscription Hub URL and ingress class:

```yaml
host: mira.example.com
activation:
  hubUrl: https://hub.example.com
ingress:
  className: traefik
  tlsSecret: mira-tls
```

```sh
helm upgrade --install mira ./helm/mira -n mira -f my-values.yaml --wait --timeout 15m
kubectl -n mira get pods,pvc,ingress
```

### Verify the installation

Open `https://<your-hostname>/healthz/ready` and check for HTTP 200. On a fresh Compose installation, use `docker compose exec api bash` in the `compose` directory, then run the [administrator provisioning commands](https://docs.hereai.io/guide/install-compose#create-the-first-administrator) inside that shell. For Kubernetes, follow the [pod provisioning instructions](https://docs.hereai.io/guide/install-kubernetes#create-the-first-administrator). Open the hostname in a browser to [activate Mira](https://docs.hereai.io/guide/activate-mira). Before storing customer data, set up and test backups of PostgreSQL, the application key ring and uploaded files.

## Version 1.3.0

```sh
docker pull ghcr.io/herelabs/hereai-release:1.3.0
```

Pin the image digest for a reproducible installation.

```sh
docker pull ghcr.io/herelabs/hereai-release@sha256:3e9eca0f6427d9f3d63eec861c2d0c07d17087a8c0e4ee54a7331f4f26c6b5eb
```

[Read the Mira installation guides](https://docs.hereai.io/guide/deploy-mira.html).
