# プロジェクト構造

このドキュメントでは、リポジトリのディレクトリ構造とファイルの役割を説明します。

## ディレクトリ構造

```
n8n-hosting/
├── README.md                          # プロジェクト概要とクイックスタートガイド
├── LICENSE                            # MITライセンス
├── .gitignore                         # Git除外設定
│
├── docs/                              # ドキュメント
│   ├── setup-guide.md                 # 詳細なセットアップ手順
│   ├── manual-operation.md            # 手動での起動・停止手順
│   └── ARCHITECTURE.md                # このファイル - プロジェクト構造説明
│
└── aws/                               # AWS Terraform設定
    ├── environments/                  # 環境別の設定
    │   └── prd/                       # 本番環境
    │       ├── main.tf                # モジュールの呼び出し
    │       ├── locals.tf              # ローカル変数（ドメイン名など）
    │       ├── provider.tf            # AWSプロバイダー設定
    │       ├── backend.tf             # Terraformステート管理（S3）
    │       └── terraform.tfvars.example  # 変数のサンプル
    │
    └── modules/                       # 再利用可能なTerraformモジュール
        ├── domain/                    # Route53ドメイン管理
        │   ├── route53_record.tf      # ホストゾーン
        │   ├── variables.tf           # 入力変数
        │   └── outputs.tf             # 出力値
        │
        ├── network/                   # ネットワークリソース
        │   ├── vpc.tf                 # VPC
        │   ├── subnet.tf              # サブネット
        │   ├── igw.tf                 # インターネットゲートウェイ
        │   ├── route_tables.tf        # ルートテーブル
        │   ├── variables.tf           # 入力変数
        │   └── outputs.tf             # 出力値
        │
        └── compute/                   # コンピューティングリソース
            ├── ecs.tf                 # ECS Cluster, Service, Task Definition
            ├── efs.tf                 # EFS (永続ストレージ)
            ├── rds.tf                 # RDS PostgreSQL
            ├── alb.tf                 # Application Load Balancer
            ├── acm.tf                 # SSL/TLS証明書
            ├── route53_record.tf      # DNSレコード (ALB)
            ├── lambda.tf              # Lambda自動スケジューラー
            ├── variables.tf           # 入力変数
            ├── outputs.tf             # 出力値
            └── lambda/                # Lambdaソースコード
                └── ecs_scheduler.zip  # ECS/RDSスケジューラー
```

## 主要ファイルの説明

### ルートディレクトリ

| ファイル | 説明 |
|---------|------|
| `README.md` | プロジェクト概要、アーキテクチャ図、セットアップ手順の概要 |
| `LICENSE` | MITライセンス |
| `.gitignore` | Git管理対象外のファイル（.terraform、*.tfstate、認証情報など） |

### docs/

| ファイル | 説明 |
|---------|------|
| `setup-guide.md` | 初回デプロイの詳細手順（AWS CLI設定、SES設定、Terraform実行など） |
| `manual-operation.md` | ECS/RDSの手動起動・停止方法 |
| `ARCHITECTURE.md` | このファイル - プロジェクト構造とファイルの役割 |

### aws/environments/prd/

本番環境のTerraform設定。複数環境を管理する場合は `dev/`、`stg/` などを追加可能。

| ファイル | 説明 |
|---------|------|
| `main.tf` | モジュールの呼び出しと設定 |
| `locals.tf` | ローカル変数（ドメイン名、VPC CIDR、メールアドレスなど） |
| `provider.tf` | AWSプロバイダーの設定（リージョン、タグなど） |
| `backend.tf` | Terraformステートファイルの保存先（S3） |
| `terraform.tfvars.example` | 変数のサンプルファイル |

### aws/modules/domain/

Route53でドメインを管理するためのモジュール。

- **route53_record.tf**: 既存のホストゾーンを取得（data source）
- **outputs.tf**: ホストゾーンIDを出力

### aws/modules/network/

VPC、サブネット、ルーティングを定義。

- **vpc.tf**: VPCの作成
- **subnet.tf**: パブリックサブネット（複数AZ）
- **igw.tf**: インターネットゲートウェイ
- **route_tables.tf**: ルートテーブル

### aws/modules/compute/

n8nアプリケーションを実行するためのリソース。

| ファイル | 主なリソース |
|---------|------------|
| `ecs.tf` | ECS Cluster, Task Definition, Service, セキュリティグループ |
| `efs.tf` | EFS (n8nの永続データ用) |
| `rds.tf` | RDS PostgreSQL (データベース) |
| `alb.tf` | Application Load Balancer, ターゲットグループ, リスナー |
| `acm.tf` | SSL/TLS証明書（自動DNS検証） |
| `route53_record.tf` | ALBへのAレコード |
| `lambda.tf` | ECS/RDS自動起動・停止スケジューラー、EventBridge Rule |

## モジュール間の依存関係

```
main.tf (environments/prd)
  │
  ├─→ domain module
  │     └─→ outputs: zone_id
  │
  ├─→ network module
  │     └─→ outputs: vpc_id, public_subnets
  │
  └─→ compute module
        ├─→ depends on: domain.zone_id, network.vpc_id, network.public_subnets
        └─→ outputs: alb_dns_name, ecs_cluster_name, rds_endpoint
```

## 環境変数のカスタマイズ

### locals.tf の主要変数

```terraform
locals {
  environment_tag    = "prd"                    # 環境識別子（リソース名に付加）
  vpc_cidr           = "10.0.0.0/20"            # VPCのIPレンジ
  public_domain_name = "n8n.example.com"        # n8nのドメイン名（要変更）
  ses_from_email     = "noreply@example.com"    # 送信元メールアドレス（要変更）
}
```

### main.tf の主要設定

```terraform
module "compute" {
  # ...
  container_image    = "n8nio/n8n:2.15.0"      # n8nのDockerイメージ
  desired_count      = 0                        # ECSタスク数（0=手動起動が必要）
  enable_alb         = false                    # ALBを有効化するか（通常はtrue）
}
```

## リソース命名規則

すべてのリソースは以下の形式で命名されます：

```
n8n-{environment_tag}-{resource_type}-{region}
```

例：
- ECSクラスター: `n8n-prd-ecs-cluster-apne1`
- RDSインスタンス: `n8n-prd-rds-apne1`
- Lambda関数: `n8n-prd-lambda-ecs-scheduler`

## 拡張方法

### 新しい環境を追加

```bash
cp -r aws/environments/prd aws/environments/dev
cd aws/environments/dev
# locals.tfのenvironment_tagを"dev"に変更
# backend.tfのkeyを"n8n/dev/terraform.tfstate"に変更
```

### ECSタスクのリソースを増やす

`aws/modules/compute/ecs.tf` の Task Definition を編集：

```terraform
resource "aws_ecs_task_definition" "this" {
  cpu    = "512"   # 変更: 256 → 512
  memory = "1024"  # 変更: 512 → 1024
  # ...
}
```

### Auto Scalingの追加

`aws/modules/compute/ecs.tf` に以下を追加：

```terraform
resource "aws_appautoscaling_target" "ecs" {
  max_capacity       = 4
  min_capacity       = 1
  resource_id        = "service/${aws_ecs_cluster.this.name}/${aws_ecs_service.this.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

resource "aws_appautoscaling_policy" "ecs_cpu" {
  name               = "n8n-${var.environment_tag}-ecs-cpu-scaling"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs.service_namespace

  target_tracking_scaling_policy_configuration {
    target_value = 75.0
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
  }
}
```

## セキュリティ考慮事項

### 機密情報の管理

以下は `.gitignore` で除外されています：

- `*.tfvars` (変数ファイル)
- `*.tfstate` (ステートファイル)
- `.terraform/` (プロバイダーキャッシュ)
- `.env` (環境変数)

### Secrets Manager

以下の認証情報はAWS Secrets Managerで管理：

- RDS PostgreSQL: `n8n-prd-rds-apne1` (Terraformが自動生成)
- SES SMTP: `n8n-prd-ses-smtp-credentials` (手動で事前作成が必要)

### セキュリティグループ

- ECS: ALBからのみアクセス可能
- RDS: ECSからのみアクセス可能
- ALB: インターネットからHTTPS (443)のみ
