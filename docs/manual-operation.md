# n8n 手動起動・停止手順書

## 概要

このドキュメントでは、n8nのECSサービスとRDSインスタンスを手動で起動・停止する方法を説明します。

> **注意**: 環境タグ（`environment_tag`）を変更している場合は、リソース名の `prd` 部分を適宜読み替えてください。

### 自動スケジュール（参考）

Lambda関数によるEventBridgeスケジュールを設定している場合の例：

| 操作 | 対象 | 平日 (JST) | 土日 (JST) |
|------|------|-----------|-----------|
| 起動 | RDS | 17:50 | 7:50 |
| 起動 | ECS | 18:00 | 8:00 |
| 停止 | ECS | 2:00 | 2:00 |
| 停止 | RDS | 2:05 | 2:05 |

### リソース名一覧

デフォルト設定（`environment_tag = "prd"`）の場合のリソース名：

| リソース | 名前 |
|----------|------|
| Lambda 関数 | `n8n-prd-lambda-ecs-scheduler` |
| ECS クラスター | `n8n-prd-ecs-cluster-apne1` |
| ECS サービス | `n8n-prd-ecs-service-apne1` |
| RDS インスタンス | `n8n-prd-rds-apne1` |

---

## 前提条件

- AWS CLI がインストール・設定済みであること
- 対象の AWS アカウントに対して適切な IAM 権限を持っていること

---

## 方法 1: Lambda 関数を直接実行する

Lambda 関数に渡す JSON ペイロードで `action`（`start` / `stop`）と `target`（`ecs` / `rds`）を指定します。

### 起動

> **注意**: RDS は起動完了まで数分かかるため、必ず **RDS → ECS** の順で起動してください。

```bash
# 1. RDS を起動
aws lambda invoke \
  --function-name n8n-prd-lambda-ecs-scheduler \
  --payload '{"action": "start", "target": "rds"}' \
  --cli-binary-format raw-in-base64-out \
  /dev/stdout

# 2. RDS が available になるまで待機（約5〜10分）
aws rds wait db-instance-available \
  --db-instance-identifier n8n-prd-rds-apne1

# 3. ECS を起動
aws lambda invoke \
  --function-name n8n-prd-lambda-ecs-scheduler \
  --payload '{"action": "start", "target": "ecs"}' \
  --cli-binary-format raw-in-base64-out \
  /dev/stdout
```

### 停止

> **注意**: 停止時は **ECS → RDS** の順で行ってください。

```bash
# 1. ECS を停止
aws lambda invoke \
  --function-name n8n-prd-lambda-ecs-scheduler \
  --payload '{"action": "stop", "target": "ecs"}' \
  --cli-binary-format raw-in-base64-out \
  /dev/stdout

# 2. ECS タスクが停止するまで少し待つ（約1〜2分）
aws ecs wait services-stable \
  --cluster n8n-prd-ecs-cluster-apne1 \
  --services n8n-prd-ecs-service-apne1

# 3. RDS を停止
aws lambda invoke \
  --function-name n8n-prd-lambda-ecs-scheduler \
  --payload '{"action": "stop", "target": "rds"}' \
  --cli-binary-format raw-in-base64-out \
  /dev/stdout
```

---

## 方法 2: AWS CLI で直接操作する

Lambda を介さず、AWS CLI で ECS / RDS を直接操作する方法です。

### ECS サービスの起動・停止

```bash
# 起動（desiredCount を 1 に設定）
aws ecs update-service \
  --cluster n8n-prd-ecs-cluster-apne1 \
  --service n8n-prd-ecs-service-apne1 \
  --desired-count 1

# 停止（desiredCount を 0 に設定）
aws ecs update-service \
  --cluster n8n-prd-ecs-cluster-apne1 \
  --service n8n-prd-ecs-service-apne1 \
  --desired-count 0
```

### RDS インスタンスの起動・停止

```bash
# 起動
aws rds start-db-instance \
  --db-instance-identifier n8n-prd-rds-apne1

# 停止
aws rds stop-db-instance \
  --db-instance-identifier n8n-prd-rds-apne1
```

---

## 方法 3: AWS マネジメントコンソールから操作する

### ECS

1. [ECS コンソール](https://ap-northeast-1.console.aws.amazon.com/ecs/v2/clusters) を開く
2. クラスター `n8n-prd-ecs-cluster-apne1` を選択
3. サービス `n8n-prd-ecs-service-apne1` を選択
4. 「サービスを更新」をクリック
5. 「必要なタスク」を `1`（起動）または `0`（停止）に変更して更新

### RDS

1. [RDS コンソール](https://ap-northeast-1.console.aws.amazon.com/rds/home) を開く
2. DB インスタンス `n8n-prd-rds-apne1` を選択
3. 「アクション」メニューから「起動」または「停止」を選択

---

## 状態確認コマンド

```bash
# ECS サービスの状態確認
aws ecs describe-services \
  --cluster n8n-prd-ecs-cluster-apne1 \
  --services n8n-prd-ecs-service-apne1 \
  --query 'services[0].{Status:status,DesiredCount:desiredCount,RunningCount:runningCount}'

# RDS インスタンスの状態確認
aws rds describe-db-instances \
  --db-instance-identifier n8n-prd-rds-apne1 \
  --query 'DBInstances[0].DBInstanceStatus'

# Lambda 実行ログの確認（直近5件）
aws logs filter-log-events \
  --log-group-name /aws/lambda/n8n-prd-lambda-ecs-scheduler \
  --limit 5 \
  --query 'events[].message' \
  --output text
```

---

## トラブルシューティング

| 症状 | 原因・対処 |
|------|-----------|
| RDS 起動が `InvalidDBInstanceStateFault` | 既に起動中または停止処理中。`describe-db-instances` でステータスを確認し、完了を待ってから再試行 |
| ECS タスクが起動しない | RDS が `available` になっていない可能性。RDS の起動完了を確認してから ECS を起動 |
| Lambda がタイムアウト | Lambda のタイムアウトは 30 秒。API 呼び出し自体は非同期のため通常は問題ないが、ネットワーク接続を確認 |
