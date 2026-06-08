# n8n Self-Hosted on AWS

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Terraform](https://img.shields.io/badge/Terraform-≥1.12-623CE4?logo=terraform)](https://www.terraform.io/)
[![AWS](https://img.shields.io/badge/AWS-ap--northeast--1-FF9900?logo=amazon-aws)](https://aws.amazon.com/)

n8nをAWS上でセルフホスティングするためのTerraform設定です。最小コストで運用できる構成を提供します。

> **n8nとは？** [n8n](https://n8n.io/)は、ワークフロー自動化ツールです。ZapierやMake（旧Integromat）のようなノーコード/ローコードの統合プラットフォームで、オープンソースでセルフホスティングが可能です。

## 📋 概要

このプロジェクトは、n8nをAWS ECS Fargate + RDS PostgreSQLで構成するためのTerraform IaCコードです。以下の特徴があります：

- **最小コスト**: ECS Fargateの最小構成（0.25 vCPU / 0.5GB）とRDS t4g.microインスタンス
- **自動スケジューリング**: Lambda + EventBridgeによる起動/停止の自動化
- **セキュア**: VPC内の閉域構成、SSL/TLS対応、Secrets Managerによる認証情報管理
- **スケーラブル**: EFSによる永続ストレージ、Auto Scalingによる柔軟なリソース管理

## 🏗️ アーキテクチャ

```
┌─────────────────────────────────────────────────────────────┐
│                          Internet                            │
└────────────────────────┬────────────────────────────────────┘
                         │
                    Route 53 (DNS)
                         │
                         ▼
                 Application Load Balancer
                    (HTTPS:443)
                         │
          ┌──────────────┴──────────────┐
          │                             │
    ┌─────▼─────┐               ┌──────▼──────┐
    │  ECS Task │               │  ECS Task   │
    │  (n8n)    │               │  (n8n)      │
    │  Fargate  │               │  Fargate    │
    └─────┬─────┘               └──────┬──────┘
          │                             │
          └──────────────┬──────────────┘
                         │
              ┌──────────┼──────────┐
              │          │          │
              ▼          ▼          ▼
          ┌──────┐  ┌──────┐  ┌──────┐
          │  EFS │  │ RDS  │  │Secret│
          │      │  │(PG)  │  │Manager│
          └──────┘  └──────┘  └──────┘
```

### 主要コンポーネント

- **ECS Fargate**: n8nコンテナの実行環境
- **RDS PostgreSQL**: データベース（ワークフロー、実行履歴など）
- **EFS**: 永続データストレージ（バイナリデータ、設定ファイル）
- **ALB**: HTTPSトラフィックのロードバランシング
- **Lambda**: ECS/RDSの自動起動/停止スケジューラー
- **Route53**: カスタムドメインのDNS管理
- **ACM**: SSL/TLS証明書の管理

## 💰 推定コスト

常時稼働した場合の月額コストの目安（東京リージョン）：

| サービス | リソース | 月額（概算） |
|---------|---------|------------|
| ECS Fargate | 0.25 vCPU, 0.5GB RAM | $3-5 |
| RDS PostgreSQL | db.t4g.micro | $13-15 |
| EFS | 5GB | $1.50 |
| ALB | 基本料金 + データ転送 | $16-20 |
| Route53 | ホストゾーン1個 | $0.50 |
| **合計** | | **$34-42** |

> **💡 コスト削減のヒント**: Lambda スケジューラーを使用して非稼働時間（夜間・休日）にECS/RDSを停止することで、月額コストを$15-20程度まで削減可能です。

## 🚀 セットアップ

### 前提条件

- AWS CLIがインストール・設定済み
- Terraform >= 1.12.0 がインストール済み
- Route53でドメインを管理している（または管理可能）
- AWS SES SMTP認証情報（メール通知を使用する場合）

### 1. リポジトリのクローン

```bash
git clone https://github.com/yourusername/n8n-hosting.git
cd n8n-hosting
```

### 2. AWS認証情報の設定

```bash
aws configure
# AWS Access Key ID、Secret Access Key、リージョン（ap-northeast-1）を設定
```

### 3. SES SMTP認証情報の登録（オプション）

メール通知機能を使用する場合、AWS Secrets Managerに認証情報を登録：

```bash
aws secretsmanager create-secret \
  --name n8n-prd-ses-smtp-credentials \
  --secret-string '{"username":"SMTP_USERNAME","password":"SMTP_PASSWORD"}' \
  --region ap-northeast-1
```

### 4. 環境変数の設定

`aws/environments/prd/locals.tf` を編集し、以下の値を環境に合わせて変更：

```terraform
locals {
  environment_tag    = "prd"
  vpc_cidr           = "10.0.0.0/20"
  public_domain_name = "your-domain.example.com"  # ← 自分のドメインに変更
  ses_from_email     = "noreply@your-domain.example.com"  # ← 変更
}
```

### 5. S3バックエンドの設定（オプション）

Terraformの状態ファイルをS3に保存する場合、事前にバケットを作成：

```bash
aws s3 mb s3://your-terraform-state-bucket --region ap-northeast-1
```

`aws/environments/prd/backend.tf` のバケット名を変更：

```terraform
terraform {
  backend "s3" {
    bucket = "your-terraform-state-bucket"  # ← 変更
    key    = "terraform.tfstate"
    region = "ap-northeast-1"
  }
}
```

ローカルで管理する場合は、`backend.tf` の内容をコメントアウトまたは削除してください。

### 6. Terraformの実行

```bash
cd aws/environments/prd

# 初期化
terraform init

# プラン確認
terraform plan

# リソース作成
terraform apply
```

### 7. n8nへのアクセス

デプロイ完了後、設定したドメイン（例: `https://your-domain.example.com`）でn8nにアクセスできます。

初回アクセス時に管理者アカウントを作成してください。

## 📚 ドキュメント

- [詳細なセットアップガイド](docs/setup-guide.md) - 初回セットアップの詳細手順
- [手動での起動・停止手順](docs/manual-operation.md) - Lambda経由またはCLIでの手動操作方法
- [プロジェクト構造とアーキテクチャ](docs/ARCHITECTURE.md) - ファイル構成と拡張方法

## 🔧 カスタマイズ

### ECSタスクのリソース変更

`aws/modules/compute/ecs.tf` で以下の値を変更：

```terraform
resource "aws_ecs_task_definition" "this" {
  cpu    = "512"   # 0.25, 0.5, 1, 2, 4 vCPUから選択
  memory = "1024"  # CPUに応じて選択可能なメモリサイズが異なる
  # ...
}
```

### RDSインスタンスタイプの変更

`aws/modules/compute/rds.tf` で変更：

```terraform
resource "aws_db_instance" "this" {
  instance_class = "db.t4g.small"  # db.t4g.micro, db.t4g.small など
  # ...
}
```

### 自動スケジュールの変更

`aws/modules/compute/lambda.tf` のEventBridge ruleを編集：

```terraform
resource "aws_cloudwatch_event_rule" "start_weekday" {
  schedule_expression = "cron(50 8 ? * MON-FRI *)"  # UTC時刻
  # ...
}
```

## 🛠️ トラブルシューティング

### ECSタスクが起動しない

1. CloudWatch Logsでエラーを確認：
```bash
aws logs tail n8n-prd-log-group-apne1 --follow
```

2. セキュリティグループの設定を確認
3. RDSが起動しているか確認

### データベース接続エラー

- RDSのセキュリティグループがECSからのアクセスを許可しているか確認
- Secrets Managerの認証情報が正しいか確認
- RDSが`available`状態になっているか確認

## � よくある質問 (FAQ)

<details>
<summary><strong>Q: 月額コストを削減する方法は？</strong></summary>

A: Lambda自動スケジューラーを使用して、非稼働時間（夜間・休日）にECS/RDSを停止することで、月額$15-20程度まで削減可能です。詳細は[setup-guide.md](docs/setup-guide.md)を参照してください。
</details>

<details>
<summary><strong>Q: 独自ドメインなしでも使用できますか？</strong></summary>

A: はい。ALBのDNS名を直接使用することも可能ですが、HTTPS証明書の取得が複雑になります。Route53でドメインを管理することを推奨します。
</details>

<details>
<summary><strong>Q: 複数環境（dev/stg/prd）を構築できますか？</strong></summary>

A: はい。`aws/environments/` 配下に環境ごとのディレクトリを作成することで、複数環境を管理できます。詳細は[ARCHITECTURE.md](docs/ARCHITECTURE.md)を参照してください。
</details>

<details>
<summary><strong>Q: n8nのバージョンを更新するには？</strong></summary>

A: `aws/environments/prd/main.tf` の `container_image` を更新して `terraform apply` を実行してください。
```terraform
module "compute" {
  # ...
  container_image = "n8nio/n8n:2.16.0"  # バージョンを変更
}
```
</details>

<details>
<summary><strong>Q: RDSのバックアップは取られていますか？</strong></summary>

A: はい。デフォルトで1日間のバックアップ保持が設定されています。`aws/modules/compute/rds.tf` で変更可能です。
</details>

## 🌟 使用技術

- **IaC**: Terraform
- **クラウド**: AWS (ECS Fargate, RDS, EFS, ALB, Lambda, Route53, ACM, Secrets Manager)
- **アプリケーション**: n8n (Docker)
- **データベース**: PostgreSQL 16

## �🗑️ リソースの削除

```bash
cd aws/environments/prd
terraform destroy
```

> **⚠️ 注意**: RDSのスナップショットを取得してからdestroyすることを推奨します。

## 📄 ライセンス

MIT License

## 🤝 コントリビューション

Issue、Pull Requestを歓迎します！
