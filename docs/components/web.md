# Web Component - Peer 1

## Purpose

Deploy a sample web application into the shared AKS cluster.

The application is isolated in the Kubernetes namespace web.

## Resources and Kubernetes Objects

The component creates:

1. Kubernetes namespace: web
2. Kubernetes deployment: web
3. Kubernetes LoadBalancer service: web

## Variables and Defaults

| Variable | Default | Description |
|---|---|---|
| web_enabled | true | Enable or disable component |
| web_replicas | 1 | Number of replicas |
| web_image | mcr.microsoft.com/azuredocs/aks-helloworld:v1 | Container image |

## Verification

After Terraform apply, execute the following commands:

    kubectl get namespace web
    kubectl get deployments -n web
    kubectl get pods -n web
    kubectl get services -n web

Expected results:

- Namespace web exists.
- Deployment web is available.
- Pod status is Running.
- LoadBalancer has an external IP.
- Web application displays the team name.

## Estimated Cost

The component uses the existing AKS cluster.

Kubernetes namespace and deployment do not create direct Azure billing charges.

The Azure Load Balancer and networking resources may generate additional costs.

Actual costs depend on Azure pricing and deployment duration.
