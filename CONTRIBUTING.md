# コントリビューションガイド

n8n-hostingプロジェクトへのコントリビューションをありがとうございます！

## コントリビューションの方法

### Issue報告

バグや改善提案がある場合は、[Issues](../../issues)から報告してください。

**バグ報告には以下を含めてください:**
- 問題の詳細な説明
- 再現手順
- 期待される動作と実際の動作
- 環境情報（Terraformバージョン、AWSリージョンなど）
- 可能であればエラーログ

**機能リクエストには以下を含めてください:**
- 機能の説明
- ユースケース
- 可能であれば実装案

### Pull Request

1. このリポジトリをフォーク
2. 新しいブランチを作成 (`git checkout -b feature/amazing-feature`)
3. 変更をコミット (`git commit -m 'Add some amazing feature'`)
4. ブランチにプッシュ (`git push origin feature/amazing-feature`)
5. Pull Requestを作成

## 開発ガイドライン

### コーディング規約

#### Terraform

- **命名規則**: リソース名は `n8n-{environment_tag}-{resource_type}-{region}` の形式
- **インデント**: 2スペース
- **変数**: すべての変数に `description` を記述
- **モジュール**: 再利用可能な単位でモジュール化
- **コメント**: 複雑なロジックにはコメントを追加

例：
```terraform
# ECS Cluster for n8n
resource "aws_ecs_cluster" "this" {
  name = "n8n-${var.environment_tag}-ecs-cluster-apne1"

  setting {
    name  = "containerInsights"
    value = "disabled"
  }

  tags = {
    Name = "n8n-${var.environment_tag}-ecs-cluster-apne1"
  }
}
```

#### ドキュメント

- Markdown形式で記述
- 見出しは階層的に使用
- コードブロックには言語を指定
- 日本語と英語の両方のドキュメントを歓迎

### テスト

Pull Requestを作成する前に、以下を確認してください：

```bash
# Terraformのフォーマット確認
terraform fmt -check -recursive

# Terraform検証
cd aws/environments/prd
terraform init
terraform validate

# プラン確認（実際にリソースは作成しない）
terraform plan
```

### コミットメッセージ

わかりやすいコミットメッセージを心がけてください。

良い例：
```
Add: RDS backup retention configuration
Fix: ECS task definition memory allocation
Update: Lambda scheduler to support custom schedules
Docs: Add troubleshooting section to setup guide
```

悪い例：
```
update
fix bug
changes
```

## プロジェクト構造の理解

新しい機能を追加する前に、[ARCHITECTURE.md](ARCHITECTURE.md)を読んでプロジェクト構造を理解してください。

## セキュリティ

セキュリティ上の問題を発見した場合は、公開せずにメンテナーに直接連絡してください。

## 質問

質問がある場合は、[Discussions](../../discussions)を使用してください。

## ライセンス

このプロジェクトに貢献することで、あなたの貢献がMITライセンスの下でライセンスされることに同意したことになります。
