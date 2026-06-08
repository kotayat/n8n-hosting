# GitHubへの公開ガイド

このドキュメントでは、n8n-hostingプロジェクトをGitHubのパブリックリポジトリに公開する手順を説明します。

## 公開前のチェックリスト

### ✅ 機密情報の確認

以下のファイルに機密情報が含まれていないか確認してください：

- [ ] `aws/environments/prd/locals.tf` - ドメイン名がサンプル値になっているか
- [ ] `aws/environments/prd/backend.tf` - S3バケット名がサンプル値になっているか
- [ ] `*.tfvars` ファイルが含まれていないか（.gitignoreで除外済み）
- [ ] `.terraform/` ディレクトリが含まれていないか（.gitignoreで除外済み）
- [ ] `*.tfstate` ファイルが含まれていないか（.gitignoreで除外済み）

### ✅ ドキュメントの確認

- [ ] README.mdが適切に記述されているか
- [ ] セットアップガイドが完成しているか
- [ ] LICENSEファイルが含まれているか
- [ ] CONTRIBUTINGガイドが含まれているか

### ✅ コードの確認

```bash
# Terraformのフォーマットチェック
cd /home/kotayat/n8n-hosting
terraform fmt -check -recursive

# フォーマット修正（必要な場合）
terraform fmt -recursive
```

## GitHubへのプッシュ手順

### 1. Gitリポジトリの初期化

```bash
cd /home/kotayat/n8n-hosting

# Gitリポジトリを初期化
git init

# .gitignoreの確認
cat .gitignore

# すべてのファイルをステージング
git add .

# 初回コミット
git commit -m "Initial commit: n8n self-hosted infrastructure on AWS"
```

### 2. GitHubにリポジトリを作成

1. [GitHub](https://github.com)にログイン
2. 右上の「+」→「New repository」をクリック
3. リポジトリ名: `n8n-hosting` (または任意の名前)
4. 説明: `n8n self-hosted infrastructure on AWS using Terraform`
5. Public を選択
6. **「Initialize this repository with a README」のチェックを外す**（既にREADME.mdがあるため）
7. 「Create repository」をクリック

### 3. リモートリポジトリを追加してプッシュ

GitHubで表示されるコマンドを実行：

```bash
# リモートリポジトリを追加
git remote add origin https://github.com/yourusername/n8n-hosting.git

# デフォルトブランチ名を確認・変更
git branch -M main

# プッシュ
git push -u origin main
```

### 4. リポジトリの設定

#### トピックの追加

GitHubリポジトリページで以下のトピックを追加：
- `n8n`
- `aws`
- `terraform`
- `ecs`
- `rds`
- `infrastructure-as-code`
- `self-hosted`
- `workflow-automation`

#### About セクションの設定

- **Description**: `🚀 n8n self-hosted infrastructure on AWS using Terraform. Minimal cost setup with ECS Fargate + RDS PostgreSQL.`
- **Website**: (n8nの公式サイトまたはデモサイト)
- **Topics**: 上記のトピックを設定

#### GitHub Pages の有効化（オプション）

ドキュメントをGitHub Pagesで公開する場合：

1. Settings → Pages
2. Source: `Deploy from a branch`
3. Branch: `main` / `docs`
4. Save

## 公開後の作業

### README.mdのリンク修正

GitHubのリポジトリURLを反映：

```markdown
git clone https://github.com/yourusername/n8n-hosting.git
```

この部分を実際のURLに置き換えてください。

### タグ付け

バージョン管理のためにタグを付ける：

```bash
git tag -a v1.0.0 -m "Initial release: n8n hosting infrastructure"
git push origin v1.0.0
```

### Releaseの作成

1. GitHubリポジトリページで「Releases」→「Create a new release」
2. Tag: `v1.0.0`
3. Title: `v1.0.0 - Initial Release`
4. Description:
```markdown
## 🎉 Initial Release

n8n self-hosted infrastructure on AWS using Terraform.

### Features
- ECS Fargate + RDS PostgreSQL setup
- Minimal cost configuration
- Auto scaling with Lambda scheduler
- SSL/TLS support with ACM
- Comprehensive documentation

### Requirements
- Terraform >= 1.12.0
- AWS CLI configured
- Route53 domain

See [README.md](README.md) for setup instructions.
```

### README.mdにバッジを追加

```markdown
[![GitHub release](https://img.shields.io/github/v/release/yourusername/n8n-hosting)](https://github.com/yourusername/n8n-hosting/releases)
[![GitHub stars](https://img.shields.io/github/stars/yourusername/n8n-hosting)](https://github.com/yourusername/n8n-hosting/stargazers)
[![GitHub issues](https://img.shields.io/github/issues/yourusername/n8n-hosting)](https://github.com/yourusername/n8n-hosting/issues)
```

## コミュニティとの連携

### Issue テンプレートの作成

`.github/ISSUE_TEMPLATE/bug_report.md`:

```markdown
---
name: Bug report
about: Create a report to help us improve
title: '[BUG] '
labels: bug
assignees: ''
---

**Describe the bug**
A clear and concise description of what the bug is.

**To Reproduce**
Steps to reproduce the behavior:
1. Run terraform apply
2. See error

**Expected behavior**
A clear and concise description of what you expected to happen.

**Environment:**
 - Terraform version: [e.g. 1.12.0]
 - AWS Region: [e.g. ap-northeast-1]
 - n8n version: [e.g. 2.15.0]

**Additional context**
Add any other context about the problem here.
```

### Pull Request テンプレートの作成

`.github/pull_request_template.md`:

```markdown
## Description
Please include a summary of the change and which issue is fixed.

Fixes # (issue)

## Type of change
- [ ] Bug fix
- [ ] New feature
- [ ] Documentation update
- [ ] Breaking change

## Checklist:
- [ ] I have tested my changes
- [ ] I have updated the documentation
- [ ] My code follows the style guidelines of this project
- [ ] I have added tests that prove my fix is effective or that my feature works
```

## メンテナンス

### 定期的な更新

- n8nの新バージョンリリース時に `container_image` を更新
- Terraformプロバイダーの更新
- ドキュメントの改善
- セキュリティパッチの適用

### コミュニティからのフィードバック

- Issueへの対応
- Pull Requestのレビュー
- Discussionsでの質問対応

## セキュリティ

### SECURITY.mdの作成

`.github/SECURITY.md`:

```markdown
# Security Policy

## Supported Versions

| Version | Supported          |
| ------- | ------------------ |
| 1.0.x   | :white_check_mark: |

## Reporting a Vulnerability

Please do not report security vulnerabilities through public GitHub issues.

Instead, please report them to [your-email@example.com].

You should receive a response within 48 hours. If for some reason you do not,
please follow up via email to ensure we received your original message.
```

## まとめ

このガイドに従って、n8n-hostingプロジェクトをGitHubに公開し、コミュニティと共有しましょう！

質問や問題がある場合は、GitHubのIssuesやDiscussionsを活用してください。
