# セットアップガイド

このドキュメントでは、n8nをAWSにデプロイするための詳細な手順を説明します。

## 📋 目次

1. [前提条件](#前提条件)
2. [AWS環境の準備](#aws環境の準備)
3. [Terraformの実行](#terraformの実行)
4. [デプロイ後の設定](#デプロイ後の設定)
5. [動作確認](#動作確認)

## 前提条件

### 必要なツール

- **AWS CLI** v2.x 以上
- **Terraform** v1.12.0 以上
- **Git** (リポジトリのクローン用)

### AWSアカウント要件

- IAM権限（EC2、ECS、RDS、Lambda、Route53、ACM、Secrets Manager等を作成できる権限）
- Route53でドメインを管理している、またはドメインをRoute53に移行可能
- （オプション）AWS SESでメール送信を行う場合は、SES認証情報

## AWS環境の準備

### 1. AWS CLIの設定

```bash
# AWS CLIのインストール確認
aws --version

# 認証情報の設定
aws configure
```

以下の情報を入力：
- **AWS Access Key ID**: IAMユーザーのアクセスキー
- **AWS Secret Access Key**: シークレットアクセスキー
- **Default region name**: `ap-northeast-1` (東京リージョン)
- **Default output format**: `json`

### 2. Route53ドメインの準備

既存のドメインをRoute53で管理している場合は、ホストゾーンIDをメモしておきます。

```bash
# ホストゾーンの一覧取得
aws route53 list-hosted-zones
```

新規にドメインを登録する場合は、Route53コンソールから登録してください。

### 3. （オプション）SES SMTP認証情報の準備

n8nからメール通知を送信する場合、AWS SESのSMTP認証情報が必要です。

#### SES SMTP認証情報の作成

1. [SESコンソール](https://console.aws.amazon.com/ses/)を開く
2. 「SMTP Settings」を選択
3. 「Create SMTP Credentials」をクリック
4. IAMユーザー名を入力して作成
5. **SMTP Username**と**SMTP Password**をメモ

#### Secrets Managerへの登録

```bash
aws secretsmanager create-secret \
  --name n8n-prd-ses-smtp-credentials \
  --description "n8n SES SMTP credentials" \
  --secret-string '{"username":"YOUR_SMTP_USERNAME","password":"YOUR_SMTP_PASSWORD"}' \
  --region ap-northeast-1
```

> **注意**: `YOUR_SMTP_USERNAME`と`YOUR_SMTP_PASSWORD`を実際の値に置き換えてください。

#### 送信元メールアドレスの検証

SESサンドボックス環境から抜けていない場合は、送信元メールアドレスを検証する必要があります。

```bash
aws ses verify-email-identity \
  --email-address noreply@your-domain.example.com \
  --region ap-northeast-1
```

検証メールが届くので、リンクをクリックして検証を完了してください。

### 4. S3バケットの作成（Terraformステート管理用）

Terraformの状態ファイルをS3で管理する場合（推奨）：

```bash
# バケット名は一意である必要があります
aws s3 mb s3://your-unique-bucket-name-terraform-state --region ap-northeast-1

# バージョニングを有効化
aws s3api put-bucket-versioning \
  --bucket your-unique-bucket-name-terraform-state \
  --versioning-configuration Status=Enabled
```

## Terraformの実行

### 1. リポジトリのクローン

```bash
git clone https://github.com/yourusername/n8n-hosting.git
cd n8n-hosting
```

### 2. 設定ファイルの編集

#### `aws/environments/prd/locals.tf`

```terraform
locals {
  environment_tag    = "prd"
  vpc_cidr           = "10.0.0.0/20"
  public_domain_name = "n8n.your-domain.com"  # ← あなたのドメインに変更
  ses_from_email     = "noreply@your-domain.com"  # ← 送信元メールアドレスに変更
}
```

#### `aws/environments/prd/backend.tf`

S3バケットを作成した場合：

```terraform
terraform {
  backend "s3" {
    bucket       = "your-unique-bucket-name-terraform-state"  # ← バケット名に変更
    key          = "terraform.tfstate"
    region       = "ap-northeast-1"
    use_lockfile = true
  }
}
```

ローカルで管理する場合は、`backend.tf`をコメントアウトまたは削除してください。

### 3. Terraformの初期化

```bash
cd aws/environments/prd
terraform init
```

### 4. プランの確認

```bash
terraform plan
```

作成されるリソースを確認し、問題がないことを確認してください。

### 5. リソースのデプロイ

```bash
terraform apply
```

`yes`を入力してデプロイを開始します。完了まで10〜15分程度かかります。

## デプロイ後の設定

### 1. DNS設定の確認

デプロイ完了後、ALBのDNS名がRoute53に登録されているか確認：

```bash
aws route53 list-resource-record-sets \
  --hosted-zone-id YOUR_HOSTED_ZONE_ID \
  --query "ResourceRecordSets[?Name=='n8n.your-domain.com.']"
```

### 2. SSL証明書の検証

ACMで自動的に証明書が作成されますが、DNS検証が必要です。通常、Terraformが自動でDNSレコードを作成するため、数分待つと検証が完了します。

```bash
# 証明書の状態確認
aws acm list-certificates --region ap-northeast-1
```

### 3. ECSタスクの起動

デフォルトでは`desired_count = 0`に設定されているため、手動で起動します：

```bash
aws ecs update-service \
  --cluster n8n-prd-ecs-cluster-apne1 \
  --service n8n-prd-ecs-service-apne1 \
  --desired-count 1
```

タスクの起動を確認：

```bash
aws ecs describe-services \
  --cluster n8n-prd-ecs-cluster-apne1 \
  --services n8n-prd-ecs-service-apne1 \
  --query 'services[0].{RunningCount:runningCount,DesiredCount:desiredCount}'
```

## 動作確認

### 1. n8nへのアクセス

ブラウザで `https://n8n.your-domain.com` にアクセスします。

初回アクセス時にセットアップ画面が表示されるので、管理者アカウントを作成してください。

### 2. ログの確認

問題が発生した場合は、CloudWatch Logsでログを確認：

```bash
aws logs tail n8n-prd-log-group-apne1 --follow
```

### 3. データベース接続の確認

n8nのセットアップ完了後、ワークフローを作成して保存できることを確認してください。

## トラブルシューティング

### ECSタスクが起動しない

**原因**: RDSが起動していない、セキュリティグループの設定ミス

**対処**:
```bash
# RDSの状態確認
aws rds describe-db-instances \
  --db-instance-identifier n8n-prd-rds-apne1 \
  --query 'DBInstances[0].DBInstanceStatus'

# RDSを起動
aws rds start-db-instance --db-instance-identifier n8n-prd-rds-apne1
```

### SSL証明書の検証が完了しない

**原因**: DNSレコードが正しく設定されていない

**対処**:
1. Route53でDNS検証用のCNAMEレコードが作成されているか確認
2. 数分待ってから再度確認

### n8nにアクセスできない

**原因**: ALBのターゲットグループにヘルスチェックが通っていない

**対処**:
```bash
# ターゲットグループの状態確認
aws elbv2 describe-target-health \
  --target-group-arn $(aws elbv2 describe-target-groups \
    --names n8n-prd-tg-apne1 \
    --query 'TargetGroups[0].TargetGroupArn' \
    --output text)
```

## 次のステップ

- [手動での起動・停止方法](manual-operation.md)を確認
- Lambda自動スケジューラーを有効化（必要に応じて）
- n8nのワークフローを作成して動作確認

## リソースの削除

テスト環境などで不要になった場合：

```bash
cd aws/environments/prd

# ECSタスクを停止
aws ecs update-service \
  --cluster n8n-prd-ecs-cluster-apne1 \
  --service n8n-prd-ecs-service-apne1 \
  --desired-count 0

# Terraformでリソースを削除
terraform destroy
```

> **警告**: `terraform destroy`を実行すると、RDSデータベースを含むすべてのリソースが削除されます。必要に応じてスナップショットを取得してください。
