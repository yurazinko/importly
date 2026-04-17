# Kubernetes Deployment Configuration

This directory contains Kubernetes manifests for deploying the Importly application to your dedicated cluster. The deployment is automatically managed through GitHub Actions CI/CD.

## Current Architecture

The deployment is designed for high-performance background processing:

- **PostgreSQL**: Single-instance database with persistent storage for application data.
- **Redis**: In-memory data store acting as a message broker for Sidekiq and ActionCable.
- **Rails Application**: The web interface handling uploads and real-time status broadcasts.
- **Sidekiq Worker**: Dedicated background process for heavy CSV parsing and data ingestion.
- **Ingress**: NGINX ingress with TLS (Cert-Manager) for secure HTTPS access.

## Manifest Files

Current manifests in this directory:

- `kustomization.yaml` - Kustomize configuration defining resources and image substitution
- `postgres-pvc.yaml` - PostgreSQL persistent volume claim (10Gi)
- `postgres-deployment.yaml` - PostgreSQL deployment
- `postgres-service.yaml` - PostgreSQL internal service
- `rails-deployment.yaml` - Rails application deployment
- `rails-service.yaml` - Rails application internal service
- `rails-ingress.yaml` - NGINX ingress with TLS termination
- `redis-deployment.yaml` - Redis deployment for background job queue
- `redis-service.yaml` - Redis internal service
- `sidekiq-deployment.yaml` - Sidekiq worker deployment (shares the Rails image)

## Placeholder Values

The manifests use placeholders that are automatically replaced during CI/CD deployment:

- `PLACEHOLDER_IMAGE_NAME` → Your container image (e.g., `registry.digitalocean.com/importly/yourname-app`)
- `PLACEHOLDER_APP_DOMAIN` → Your application domain (e.g., `yourname.importly.rewardful.app`)
- Namespace is set via `kustomize edit set namespace`

## Connectivity & Environment

- **Database**: Accessed via `DATABASE_URL` (from `postgres-secret`).
- **Redis**: Accessed via `REDIS_URL` set to `redis://redis:6379/1`.
- **Internal DNS**: All components communicate using Kubernetes internal service names (`postgres`, `redis`, `rails-service`).

## GitHub Actions Secrets (Pre-Configured)

Your repository has been configured with the following secrets:

### Shared Organization Secret

- `DO_REGISTRY_TOKEN` - Digital Ocean container registry access

### Repository-Specific Secrets

- `KUBECONFIG_LIMITED` - Namespace-scoped kubectl access
- `CLUSTER_NAME` - Your instance identifier
- `NAMESPACE` - Your Kubernetes namespace (same as cluster name)
- `APP_DOMAIN` - Your application domain
- `IMAGE_NAME` - Your full container image name

These secrets are automatically injected during deployment - you don't need to manage them.

## Automatic Deployment Pipeline

When code is pushed to your repository:

1. **Test**: RSpec tests run automatically
2. **Build**: Docker image is built for `linux/amd64`
3. **Push**: Image is pushed to the container registry
4. **Substitute**: Kustomize updates namespace and image references
5. **Deploy**: `kubectl apply` deploys to your namespace
6. **Verify**: Deployment rollout status is checked

Merge to `main` triggers automatic deployment to your environment.

## Secrets Management

**All secrets are managed automatically** - they are created and maintained by the infrastructure team using Pulumi. Your manifests reference these secrets, but you don't need to create or manage them:

- **postgres-secret**: PostgreSQL credentials and DATABASE_URL

  - `postgres-user`
  - `postgres-password`
  - `postgres-db`
  - `database-url` (complete connection string)

- **rails-secret**: Rails application secrets

  - `secret-key-base`

- **registry-secret**: Container registry credentials

- **redis**: No authentication is required for internal Redis communication in this setup. Connection is managed via the `REDIS_URL` environment variable in `rails-deployment.yaml` and `sidekiq-deployment.yaml`.

When adding Redis/Sidekiq, you'll reference the connection details via environment variables, but you won't need to create new secrets (Redis won't require authentication in this setup).
