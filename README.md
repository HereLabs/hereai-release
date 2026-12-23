# Install Mira

This repository holds the installation files for Mira, the HereAI workspace for running customer conversations and sales across your channels. Use it to run one Mira instance, with its PostgreSQL database and storage, on your own server or Kubernetes cluster.

| Current release | Image | Platform |
| --- | --- | --- |
| 1.4.0 | `ghcr.io/herelabs/hereai-release:1.4.0` | Linux AMD64 |

## The path from zero to a working workspace

1. **Install** Mira with [Docker Compose](#1a-install-with-docker-compose) on one Linux server, or with [Helm](#1b-install-with-helm) on Kubernetes.
2. **[Create the first administrator](#2-create-the-first-administrator)** from the command line.
3. **[Activate](#3-activate-the-installation)** the installation with the purchase key from your subscription order.
4. **[Sign in and connect a model](#4-sign-in-and-connect-a-model)** so your agents can write replies.

Steps 1 and 2 need no purchase. You can buy the subscription while the server is being set up.

## Before you start

Collect these first. Each one says where it comes from and when you need it.

| You need | Where it comes from | Used in |
| --- | --- | --- |
| A Linux AMD64 server, or a Kubernetes cluster with Linux AMD64 nodes | Your infrastructure. For a pilot on one server, start with 2 vCPUs and 4 GB of memory. | Step 1 |
| A public DNS hostname for Mira, such as `mira.example.com` | Your DNS provider. Point it at the server or at your ingress controller. | Step 1 |
| A subscription purchase key | Your Mira Subscription order on Alibaba Cloud Marketplace. It is the **Product authorization code** in the order details. | Step 3 |
| A model provider API key, for example from OpenAI | Your own model provider account. | Step 4 |

Mira needs outbound HTTPS from the server to:

- `ghcr.io` and Docker Hub, to download images.
- `subs.hereai.ai`, the HereAI Subscription Hub, for activation and periodic subscription checks.
- Your model provider, once a model is connected.
- `api.telegram.org`, if you connect a Telegram bot.
- `graph.facebook.com` for Instagram, `business-api.tiktok.com` for TikTok and `partner.shopeemobile.com` for Shopee, if you connect them.
- Your website, if an agent should read its pages.
- Let's Encrypt, for the automatic certificate in the Docker Compose installation.

## 1A. Install with Docker Compose

This runs Mira, PostgreSQL and Caddy on one server. Caddy obtains and renews the HTTPS certificate for your hostname.

**Prepare the server.** Install Docker Engine with the Compose plugin. Point your hostname at the server and allow inbound TCP 80 and 443.

**Download the files and create your configuration.**

```sh
git clone https://github.com/HereLabs/hereai-release.git
cd hereai-release/compose
umask 077
cp .env.example .env
openssl rand -hex 32
```

Open `.env` in an editor and fill in these two values. The rest of the file is optional.

| Setting | Value |
| --- | --- |
| `DOMAIN` | Your hostname without `https://`, for example `mira.example.com`. |
| `POSTGRES_PASSWORD` | The 64-character value printed by `openssl rand -hex 32` above. |

Keep `.env` private and keep a copy in your password manager. The database password is set when the database is first created. Changing it in `.env` later locks Mira out of its database.

**Start Mira.**

```sh
docker compose config --quiet
docker compose pull
docker compose up -d
docker compose ps
```

`docker compose config --quiet` prints nothing when `.env` is complete. If it names a missing setting, fill that setting in.

The first start creates the database and can take two minutes. Wait until `api` and `postgres` show `healthy`.

**Check the address your team will use.** Replace the hostname with yours.

```sh
curl -fsS -o /dev/null -w 'Readiness HTTP %{http_code}\n' https://mira.example.com/healthz/ready
```

Expect `Readiness HTTP 200`. Then open `https://mira.example.com` in a browser. A new installation shows **Activate your instance**.

Continue with [step 2](#2-create-the-first-administrator).

## 1B. Install with Helm

This installs one Mira instance and its PostgreSQL database into one namespace.

**Check the cluster.** You need:

- Kubernetes 1.31 or later, with Linux AMD64 nodes.
- `kubectl` and Helm 3 on your workstation. Run `kubectl config current-context` to confirm you are on the intended cluster.
- A StorageClass that provisions ReadWriteOnce volumes. The chart requests 19 GiB in total.
- An ingress controller that redirects HTTP to HTTPS, with your hostname pointing at it.

**Download the chart and create the namespace and database password.** Run the last command once, on first install only.

```sh
git clone https://github.com/HereLabs/hereai-release.git
cd hereai-release
kubectl create namespace mira
openssl rand -hex 32 | tr -d '\n' | kubectl -n mira create secret generic mira-secrets --from-file=postgres-password=/dev/stdin
```

**Provide the HTTPS certificate.** The chart expects a TLS Secret named `mira-tls` in the same namespace. Use one of these.

If you already have a certificate and key for the hostname:

```sh
kubectl -n mira create secret tls mira-tls --cert=fullchain.pem --key=privkey.pem
```

If the cluster runs cert-manager, let it issue the certificate. Replace the hostname and the issuer name, then apply:

```yaml
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: mira-tls
  namespace: mira
spec:
  secretName: mira-tls
  dnsNames: [mira.example.com]
  issuerRef:
    kind: ClusterIssuer
    name: letsencrypt
```

**Write your values.** Create `my-values.yaml` in the repository root, outside the chart directory. Replace the hostname and the ingress class with yours. Find your ingress class with `kubectl get ingressclass`.

```yaml
host: mira.example.com
ingress:
  className: traefik
  tlsSecret: mira-tls
```

The chart uses the cluster's default StorageClass. To use another, add `storageClassName: <name>` to the file.

**Install.**

```sh
helm upgrade --install mira ./helm/mira -n mira -f my-values.yaml --wait --timeout 15m
kubectl -n mira get pods,pvc,ingress
```

Expect both pods `Running`, three volume claims `Bound` and the ingress showing your hostname.

**Check the address your team will use.** Replace the hostname with yours.

```sh
curl -fsS -o /dev/null -w 'Readiness HTTP %{http_code}\n' https://mira.example.com/healthz/ready
```

Expect `Readiness HTTP 200`. Then open `https://mira.example.com` in a browser. A new installation shows **Activate your instance**.

## 2. Create the first administrator

A new installation has no accounts and registration is closed. Create the first workspace and its administrator from the command line. This account also receives System Admin access to the installation, so choose the person responsible for it.

Open a shell in the running application.

Docker Compose, from the `compose` directory:

```sh
docker compose exec api bash
```

Kubernetes:

```sh
kubectl -n mira exec -it deployment/mira-api -- bash
```

In that shell, run the following. The password needs at least 12 characters with an uppercase letter, a lowercase letter, a digit and a symbol. It is hidden as you type.

```sh
read -r -p 'Workspace name: ' WORKSPACE_NAME
read -r -p 'Administrator email: ' ADMIN_EMAIL
read -rs -p 'New administrator password: ' MIRA_ADMIN_PASSWORD
echo
export MIRA_ADMIN_PASSWORD
dotnet Lurnet.Api.dll --provision-tenant "$WORKSPACE_NAME" "$ADMIN_EMAIL"
unset MIRA_ADMIN_PASSWORD
exit
```

Look for a line starting with `Provisioned tenant` that names the administrator's email.

## 3. Activate the installation

Team sign-in opens after the installation is activated. One purchase key activates one installation.

1. Buy **Mira Subscription** on Alibaba Cloud Marketplace and copy the **Product authorization code** from the order details. [Buy and find your purchase key](https://docs.hereai.ai/guide/activate-mira)
2. Open your Mira address. On **Activate your instance**, check that the **Name** and **Instance ID** belong to the installation you mean to license.
3. Paste the code into **Purchase key** and select **Verify key**. Check the plan and expiry date.
4. Select **Activate this instance**. When **Mira is activated** appears, select **Sign in to Mira**.

## 4. Sign in and connect a model

Sign in with the administrator account from step 2. Then open **Settings → AI and connections → Generation model**, enter your model provider's API key and select **Test connection**. [Connect a model](https://docs.hereai.ai/guide/connect-a-model)

From here, the product guides take over:

- [Send your first reviewed reply](https://docs.hereai.ai/guide/first-reviewed-reply)
- [Connect a Telegram bot](https://docs.hereai.ai/guide/connect-a-channel)
- [Operate across channels](https://docs.hereai.ai/guide/operate-across-channels)

The same guides are served by your own installation at `/docs/`.

## Optional settings

On Docker Compose, these go in `.env`. The file you copied lists each one with a `#` in front. Remove the `#` to use it. An `.env` from 1.3.1 or earlier does not list them, so copy the lines you need from `.env.example`. On Kubernetes, they go in `my-values.yaml`.

| To do this | Docker Compose | Kubernetes |
| --- | --- | --- |
| Have a person approve every reply | `ALLOW_AUTOMATIC_REPLIES=false` | `autoSendEnabled: false` |
| Connect to an agent's mail server on your private network | `EMAIL_ALLOW_PRIVATE_MAIL_HOSTS=true` | `mailboxAllowPrivateNetworkHosts: true` |
| Connect Instagram, TikTok or Shopee | The settings for that channel | `instagram`, `tiktok` or `shopee`, with the credentials in the `mira-secrets` Secret |

Automatic replies are allowed by default. An agent still sends nothing by itself until it passes the release check and someone on your team turns automatic replies on for it.

Instagram, TikTok and Shopee each need your own app on that platform, and the platform's approval. [Set up Instagram, TikTok and Shopee](https://docs.hereai.ai/guide/channel-apps) shows the steps there and the settings to fill in here.

To apply a change, run `docker compose up -d`, or the `helm upgrade` command from [step 1B](#1b-install-with-helm).

## Back up before you store customer data

An installation has three things to keep. Losing the key ring makes saved credentials, such as model API keys and channel tokens, unreadable.

| What | Where it lives | Holds |
| --- | --- | --- |
| Database | The `postgres` service | Workspaces, conversations, settings |
| Key ring | `/keys` in the application | Encryption keys and the installation's identity |
| Uploads | `/blobs` in the application | Uploaded and received files |

Also keep your `.env` or `my-values.yaml`, and for Kubernetes the `mira-secrets` Secret.

### Docker Compose

Run from the `compose` directory. Store the two output files away from the server.

```sh
docker compose exec -T postgres pg_dump -U mira -d mira --format=custom > mira-db.dump
docker compose exec -T api tar -czf - -C / keys blobs > mira-files.tgz
```

To restore onto a new or emptied server, install the same release with the same `.env`, but start only the database first. Restore before Mira starts for the first time.

```sh
docker compose up -d --wait postgres
docker compose exec -T postgres pg_restore -U mira -d mira --clean --if-exists --no-owner < mira-db.dump
docker compose run --rm --no-deps -T --entrypoint tar api -xzf - -C / < mira-files.tgz
docker compose up -d
```

After the restore, the activation page shows the same **Instance ID** as before and existing accounts can sign in. Rehearse this once on a spare server before you rely on it.

### Kubernetes

Take the same two files through `kubectl`:

```sh
kubectl -n mira exec mira-postgres-0 -- pg_dump -U mira -d mira --format=custom > mira-db.dump
kubectl -n mira exec deployment/mira-api -- tar -czf - -C / keys blobs > mira-files.tgz
```

For recovery, use your cluster's volume backup tooling for the three volume claims, or restore these files with help from HereAI.

## Upgrade

Take a backup first. A new release migrates the database when it starts.

**From 1.3.1 or earlier**, two defaults change. Decide before you upgrade:

- **Automatic replies are now allowed.** If automatic replies were already turned on for an agent, it starts sending to customers by itself once it passes the release check. To keep a person approving every reply, first set `ALLOW_AUTOMATIC_REPLIES=false` in `.env`, or `autoSendEnabled: false` in `my-values.yaml`.
- **Website reading now works on Kubernetes.** A website that was added earlier and never read is read after the upgrade.

Docker Compose:

```sh
cd hereai-release
git pull
cd compose
docker compose pull
docker compose up -d
```

Kubernetes:

```sh
cd hereai-release
git pull
helm upgrade --install mira ./helm/mira -n mira -f my-values.yaml --wait --timeout 15m
```

Your `.env`, `my-values.yaml`, volumes and Secrets stay in place. To go back to the previous release, restore the backup you took before the upgrade.

## Stop or remove

Docker Compose, from the `compose` directory:

```sh
docker compose stop
docker compose down
```

`stop` pauses the services. `down` removes the containers and keeps all data. `docker compose down -v` also deletes the database, key ring and uploads, permanently.

Kubernetes:

```sh
helm uninstall mira -n mira
```

This keeps the volume claims and the `mira-secrets` Secret. Deleting the namespace deletes them and all data.

## If something goes wrong

| What you see | What to check |
| --- | --- |
| `docker compose config` names a missing setting | Fill in that setting in `.env`. `DOMAIN` and `POSTGRES_PASSWORD` are required. |
| The browser reports a certificate error, or the address does not load | The hostname must resolve to this server and inbound TCP 80 and 443 must be open. See `docker compose logs --tail=80 caddy`. |
| `api` does not become `healthy` | Wait two minutes on first start, then read `docker compose logs --tail=100 api`. If you just changed a channel's settings, the log names the one to correct. |
| The TikTok or Shopee row in Mira says to ask your deployment administrator | One of the channel's settings is missing or mistyped. Check them against the guide, then apply the change again. |
| `helm upgrade` stops because the Secret has no `instagram-app-id` or a similar key | Add that key to `mira-secrets`, then run the command again. Mira keeps running in the meantime. |
| The image fails to start with a platform or `exec format` error | The image runs on Linux AMD64 only. |
| A pod stays `Pending` | Run `kubectl -n mira describe pod <name>`. An unbound volume claim points to the StorageClass. No matching node means the cluster has no Linux AMD64 node. |
| The ingress serves the wrong certificate | The `mira-tls` Secret must exist in the `mira` namespace and cover the hostname. |
| Activation reports **Purchase verification is currently unavailable** | Mira cannot reach the Subscription Hub. Allow outbound HTTPS from the server to `subs.hereai.ai`. |
| Activation reports **Invalid key** | Copy the Product authorization code again from the order. A key that is bound to another installation cannot be reused. |
| Sign-in is refused after activation | Create the administrator in [step 2](#2-create-the-first-administrator). Activation does not create accounts. |

More answers are in the [troubleshooting guide](https://docs.hereai.ai/guide/troubleshooting).

If the problem remains, email [support@hereai.ai](mailto:support@hereai.ai). Include your Mira address and the **Instance ID** shown on the activation page.

## Image tags

Each stable release has a full version tag. The files in this repository pin the release shown at the top of this page.

```sh
docker pull --platform linux/amd64 ghcr.io/herelabs/hereai-release:1.4.0
```

The `latest` tag moves to the newest stable release when one is published. Use a full version tag for an installation you intend to keep.
