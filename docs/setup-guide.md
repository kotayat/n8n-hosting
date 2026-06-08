# セットアップガイド

このドキュメントでは、n8nをAWSにデプロイするための詳細な手順を説明します。

> **⚠️ セキュリティに関する重要な警告**  
> このプロジェクトは開発・テスト環境、または個人利用を想定した最小構成です。本番環境での使用にあたっては、[README.md](../README.md#️-セキュリティに関する重要な注意事項)のセキュリティセクションを必ず確認し、適切なセキュリティ対策を実施してください。

## 📋 目次

1. [前提条件](#前提条件)
2. [AWS環境の準備](#aws環境の準備)
3. [Terraformの実行](#terraformの実行)
4. [デプロイ後の設定](#デプロイ後の設定)
5. [動作確認](#動作確認)
6. [セキュリティ強化（推奨）](#セキュリティ強化推奨)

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
- **重要**: [セキュリティ強化（推奨）](#セキュリティ強化推奨)セクションを確認して実施

## セキュリティ強化（推奨）

デプロイ直後の構成は最小限のセキュリティ対策しか含まれていません。以下の対策を実施することを強く推奨します。

### 1. n8n管理画面のセキュリティ

#### 強力なパスワードの設定

初回ログイン時に、以下の基準を満たすパスワードを設定してください：

- 最低16文字以上
- 英大文字、英小文字、数字、記号を含む
- 辞書にない単語を使用

#### 二要素認証の有効化

n8nの設定から二要素認証を有効化：

1. n8n管理画面にログイン
2. Settings → Security
3. Two-Factor Authentication を有効化

### 2. AWS WAFの導入

ALBの前段にWAFを配置して、不正アクセスを防ぎます：

```terraform
# aws/modules/compute/waf.tf を新規作成

resource "aws_wafv2_web_acl" "this" {
  name  = "n8n-${var.environment_tag}-waf-apne1"
  scope = "REGIONAL"

  default_action {
    allow {}
  }

  # レート制限ルール
  rule {
    name     = "rate-limit"
    priority = 1

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = 2000  # 5分間で2000リクエストまで
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "rate-limit"
      sampled_requests_enabled   = true
    }
  }

  # AWS Managed Rules - コアルールセット
  rule {
    name     = "aws-managed-core"
    priority = 2

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        vendor_name = "AWS"
        name        = "AWSManagedRulesCommonRuleSet"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "aws-managed-core"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "n8n-waf"
    sampled_requests_enabled   = true
  }
}

# ALBとWACLの関連付け
resource "aws_wafv2_web_acl_association" "this" {
  resource_arn = aws_lb.this.arn
  web_acl_arn  = aws_wafv2_web_acl.this.arn
}
```

### 3. IP制限の追加

特定のIPアドレスからのみアクセスを許可する場合：

```terraform
# aws/modules/compute/waf.tf に追加

resource "aws_wafv2_ip_set" "allowed_ips" {
  name               = "n8n-${var.environment_tag}-allowed-ips"
  scope              = "REGIONAL"
  ip_address_version = "IPV4"

  addresses = [
    "203.0.113.0/24",  # オフィスのIPアドレス範囲
    "198.51.100.42/32" # 特定のIPアドレス
  ]
}

# WAF ACLに追加
rule {
  name     = "ip-whitelist"
  priority = 0  # 最優先

  action {
    allow {}
  }

  statement {
    ip_set_reference_statement {
      arn = aws_wafv2_ip_set.allowed_ips.arn
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "ip-whitelist"
    sampled_requests_enabled   = true
  }
}
```

### 4. 暗号化の有効化

#### RDSの暗号化

```terraform
# aws/modules/compute/rds.tf

resource "aws_kms_key" "rds" {
  description             = "KMS key for n8n RDS encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
}

resource "aws_db_instance" "this" {
  # ... 既存の設定 ...
  
  storage_encrypted = true
  kms_key_id       = aws_kms_key.rds.arn
}
```

#### EFSの暗号化

```terraform
# aws/modules/compute/efs.tf

resource "aws_kms_key" "efs" {
  description             = "KMS key for n8n EFS encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
}

resource "aws_efs_file_system" "this" {
  # ... 既存の設定 ...
  
  encrypted  = true
  kms_key_id = aws_kms_key.efs.arn
}
```

### 5. プライベートサブネットへの移行

RDSをプライベートサブネットに配置：

```terraform
# aws/modules/network/subnet.tf に追加

resource "aws_subnet" "private" {
  count             = length(var.availability_zones)
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 4, count.index + 8)
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "n8n-${var.environment_tag}-subnet-private-${count.index + 1}-${var.availability_zones[count.index]}"
  }
}

# NATゲートウェイの追加
resource "aws_eip" "nat" {
  domain = "vpc"
}

resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.this.id
  }
}

resource "aws_route_table_association" "private" {
  count          = length(aws_subnet.private)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}
```

### 6. CloudWatch Logsの保持期間延長

```terraform
# aws/modules/compute/ecs.tf

resource "aws_cloudwatch_log_group" "this" {
  name              = "n8n-${var.environment_tag}-log-group-apne1"
  retention_in_days = 30  # 3日から30日に変更
}
```

### 7. VPC Flow Logsの有効化

```terraform
# aws/modules/network/vpc.tf に追加

resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "n8n-${var.environment_tag}-vpc-flow-logs"
  retention_in_days = 30
}

resource "aws_iam_role" "flow_logs" {
  name = "n8n-${var.environment_tag}-vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "vpc-flow-logs.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "flow_logs" {
  name = "n8n-${var.environment_tag}-vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents",
        "logs:DescribeLogGroups",
        "logs:DescribeLogStreams"
      ]
      Resource = "*"
    }]
  })
}

resource "aws_flow_log" "this" {
  iam_role_arn    = aws_iam_role.flow_logs.arn
  log_destination = aws_cloudwatch_log_group.flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.this.id
}
```

### 8. バックアップ戦略の強化

```terraform
# aws/modules/compute/rds.tf

resource "aws_db_instance" "this" {
  # ... 既存の設定 ...
  
  backup_retention_period = 7  # 1日から7日に延長
  backup_window          = "12:00-13:00"
  
  # 削除保護を有効化（本番環境推奨）
  deletion_protection = true
  
  # スナップショットを取得してから削除
  skip_final_snapshot       = false
  final_snapshot_identifier = "n8n-${var.environment_tag}-final-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"
}
```

### セキュリティチェックリスト

実装後に以下を確認してください：

- [ ] n8n管理画面に16文字以上の強力なパスワードを設定
- [ ] n8nの二要素認証を有効化
- [ ] AWS WAFを導入（レート制限、マネージドルール）
- [ ] IP制限を設定（必要に応じて）
- [ ] RDSの暗号化を有効化
- [ ] EFSの暗号化を有効化
- [ ] RDSをプライベートサブネットに移行
- [ ] CloudWatch Logsの保持期間を延長
- [ ] VPC Flow Logsを有効化
- [ ] RDSバックアップ保持期間を7日以上に設定
- [ ] RDS削除保護を有効化
- [ ] IAMユーザーにMFAを設定
- [ ] AWS Cost Explorerでコストアラートを設定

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
