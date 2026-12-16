> [!NOTE]
> 工事中 | Under Construction

# Requirements

- [`terraform`](https://github.com/hashicorp/terraform) / [`opentofu`](https://github.com/opentofu/opentofu)
- [`sops`](https://github.com/getsops/sops)

# Deployment

## Create custom LXC template
`ubuntu-24.04-2_amd64.tar.zst`の名前で作成する。
[ここ](https://qiita.com/bashaway/items/f79cb6dde2ec4fdf3ae7)がわかりやすい。

## `/docs`に書いてあることをやる
ZFSプールの作成、NFS Exportなど。

## Remotely managed cloudflare tunnelの作成
[このガイド](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/get-started/create-remote-tunnel/)に従い、Remotely managed cloudflare tunnelを作成する。

## Ansible
```shell
z ansible
ansible-playbook setup_homelab.yaml
```

## kubespray

```shell
# at repository root
cp kubespray.yaml kubespray/kubespray.yaml
cd kubespray
```

### venv作成とactivate
```shell
python3 -m venv venv
source venv/bin/activate
```

### requirements.txtのインストール
```bash
python3 -m pip install -r requirements.txt
```

```shell
ansible-playbook -i "../ansible/hosts.yaml" -e "@../kubespray-vars.yaml" kubespray.yaml -b --become-user=root --flush-cache
```

### `kubectl` without sudo
#### Control Plane Node

```shell
mkdir -p /home/$USER/.kube
sudo cp -i /etc/kubernetes/admin.conf /home/$USER/.kube/config
sudo chown $USER:$USER /home/$USER/.kube/config
```

#### Local Machine

```shell
cp ../ansible/artifacts/admin.conf ~/.kube/config
```

### Existing-cluster upgrades

Use Kubespray's `upgrade-cluster.yml` for an existing cluster, upgrading one
Kubernetes minor version at a time. Pin component versions in `kubespray-vars.yaml`
and use the Ansible version required by the selected Kubespray release.
Keep `kube_proxy_remove: true` and the `addon/kube-proxy` skip phase because
Cilium is installed separately through Helm.
See https://github.com/kubernetes-sigs/kubespray/blob/master/docs/operations/upgrades.md.

## Cilium
```shell
k delete daemonsets.apps -n kube-system kube-proxy
```

```shell
helm repo add cilium https://helm.cilium.io/
helm install cilium cilium/cilium --version 1.20.4 \
  --namespace kube-system \
  --values cilium-values.yaml
```

If you're getting an error `cp: cannot create regular file '/hostbin/cilium-mount': Permission denied`,
see [this issue](https://github.com/cilium/cilium/issues/23838).
TLDR: `sudo chown -R root:root /opt/cni/bin` for all nodes.

## After the k8s cluster is up and running
暗号鍵の入ったファイルを用意して、`kubectl apply -f key.yaml`を実行する。
Sealed SecretsそのものはArgoCDでDeployする。
https://argo-cd.readthedocs.io/en/stable/ をみながらArgoCDをDeployする。
k8upのCRDも適用する(Helm Chartに含まれていないため)。
以下は新規導入用。既存クラスタの更新ではConfigMap/Secretを保全し、各リリースの移行手順に従う。

```shell
k label node --all rack=rack0
k apply -f argocd/kube-system/node-local-dns.yaml
k create namespace argocd
k apply --server-side --force-conflicts -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.5.7/manifests/install.yaml
k apply -f https://github.com/k8up-io/k8up/releases/download/k8up-4.8.3/k8up-crd.yaml --server-side
# cert-manager
k apply --server-side --force-conflicts -f https://github.com/cert-manager/cert-manager/releases/download/v1.21.3/cert-manager.yaml
```

To prevent cilium resources from being detected by argoCD, edit the argocd configmap:
```shell
k edit cm -n argocd argocd-cm
```
paste this
```yaml
data:
  resource.exclusions: |
    - apiGroups:
        - cilium.io
      kinds:
        - CiliumIdentity
      clusters:
        - "*"
```


できたら `argo-webui.yaml`を適用してweb UIにアクセスする。
```shell
k apply -f argocd/argo-webui.yaml
```

初期パスワードは以下のコマンドで取得できる:
```shell
argocd admin initial-password -n argocd
argocd admin initial-password -n argocd
```
app-of-appsをDeployして作業完了。

- search ip
```shell
kubectl api-resources  -oname |while read r;
do 
     echo -n "$r ----> ";
     kubectl get $r -A -o yaml | egrep '\d+\.\d+\.\d+\.\d+';
     echo "" ;
done
```
 