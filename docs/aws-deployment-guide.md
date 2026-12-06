# AWS デプロイ手順書（Terraform）

タスク管理アプリを、AWS（Amazon のクラウド）に置いて動かすための手順書です。AWS も Terraform も初めての人が、上から順に読めば同じことができるように書いています。

- 対象：このリポジトリ（task-app）の `terraform/` フォルダ
- 進め方：講義の指示に合わせて、**段階的に**作る

| 段階 | 作るもの | 確かめること | 状態 |
| --- | --- | --- | --- |
| 1 | EC2 サーバー1台（Java 25・Nginx） | SSH で入れる、`java -version` が 25、ポート 80 で Nginx の初期画面 | 済み（2026-12-06） |
| 2 | RDS（PostgreSQL 18.7） | EC2 からだけつながる、パソコンからはつながらない | 済み（2026-12-06） |
| 3 | アプリを置く（デプロイ） | ブラウザでアプリが使える、RDS に保存される、再起動しても残る | 済み（2026-12-06） |

---

## 1. 言葉の解説

### AWS・クラウド

| 言葉 | 意味 | たとえ |
| --- | --- | --- |
| AWS | Amazon が貸しているコンピューター（クラウド） | Amazon のパソコンを借りる |
| デプロイ | 作ったアプリを、使える場所に置いて動かすこと | お店を開店する |
| マネジメントコンソール | AWS をブラウザの画面で操作するところ | 窓口で手続きする |
| AWS CLI | AWS をコマンドで操作する道具 | 電話で手続きする |
| リージョン | AWS のデータセンターがある地域（東京・シドニーなど） | お店の支店 |

### IaC と Terraform

| 言葉 | 意味 | たとえ |
| --- | --- | --- |
| IaC（Infrastructure as Code） | サーバーなどの構成を、文字の設計図で管理すること | 家の設計図。同じ図面なら何度でも同じ家が建つ |
| Terraform | 設計図（`.tf` ファイル）を読んで、AWS に本物を作る・消す道具 | 設計図どおりに建ててくれる工務店 |
| プロバイダ（provider） | Terraform が AWS などと話すための部品 | 通訳さん |
| tfstate | Terraform が「今、何を作ったか」を覚えておく記録 | 工事の台帳 |

IaC のよいところ：画面を手でいじると「何をしたか」が残りませんが、設計図なら **Git で記録・レビュー**でき、**1つのコマンドで作り直し・消す**ことができます。

### ネットワークとサーバー（`terraform/` で作るもの）

| 言葉 | 意味 | たとえ | ファイル |
| --- | --- | --- | --- |
| サーバー | ほかのコンピューターに、サービスを届けるコンピューター | お店 | — |
| EC2 | AWS から借りる、インターネット上のパソコン | 貸し店舗 | `ec2.tf` |
| VPC | AWS の中の、自分専用のネットワーク | 塀で囲った自分の土地 | `vpc.tf` |
| パブリックサブネット | インターネットとつながる区画 | 大通りに面した区画 | `vpc.tf` |
| インターネットゲートウェイ | VPC とインターネットの出入り口 | 塀の門 | `vpc.tf` |
| ルートテーブル | 通信の行き先の道案内（「外へは門へ」） | 案内板 | `vpc.tf` |
| セキュリティグループ | サーバーの入り口の見張り番（ファイアウォール） | 入り口の警備員 | `security_groups.tf` |
| ポート番号 | サーバーのドアの番号（22＝SSH、80＝Web 画面、8080＝Spring Boot） | お店のドアの番号 | `security_groups.tf` |

### 認証

| 言葉 | 意味 | たとえ |
| --- | --- | --- |
| ルートユーザー | AWS アカウントの持ち主。何でもできる。ふだんは使わない | 社長 |
| IAM ユーザー | アカウントの中に作る作業用のユーザー | 社員証を持った社員 |
| ロール | 「この役割の人は、これができる」という名札。期限つきで借りる | 腕章 |
| アクセスキー | プログラムが AWS に入るための ID とパスワード。消すまで使える | 家の合鍵 |
| `aws login` | ブラウザのログインを使い、期限つきの認証情報をパソコンに渡す | ホテルのカードキー |

---

## 2. 準備（1回だけ）

### 2-1. 道具を入れる

| 道具 | 版（2026-12-03） | 入れ方 |
| --- | --- | --- |
| AWS CLI | 2.43.1 | `winget install --id Amazon.AWSCLI --exact` |
| Terraform | 1.17.2 | `winget install --id Hashicorp.Terraform --exact` |
| jq（JSON から必要なところを取り出す） | 1.8.2 | `winget install --id jqlang.jq --exact` |
| Docker | 29.9.3 | もともと入っている |

入れたあとは、VS Code を一度閉じて開き直す（新しい道具を見つけられるように）。

### 2-2. AWS に認証する（`aws login`）

このアカウントは、AWS の新しい「プロジェクト」のしくみ（Builder ID で入る、無料プラン）です。

- プロジェクト「Idea Incubator」は**シドニー（`ap-southeast-2`）**に作られていて、地域は変えられない
- IAM ユーザーを作ろうとすると、有料プランへの切り替えをすすめられるので、**IAM ユーザーとアクセスキーは作らない**
- 代わりに `aws login` を使う（アクセスキーを作らないので、もれる心配が少ない）

```
aws login --region ap-southeast-2
```

1. ブラウザが開くので、「Idea Incubator」のカードを押す（右下の「×」は押さない）
2. ターミナルで地域を聞かれたら Enter（`ap-southeast-2`）
3. 「AI のコーディング道具に AWS の設定をするか」と聞かれたら `n`

出力の形を講義と同じ `json` にそろえる：

```
aws configure set output json
```

確かめる：

```
aws sts get-caller-identity
aws configure list
aws configure get output
```

`AccountFullAccessRole` と出れば OK。**時間がたつと期限が切れる**ので、「Your session has expired」と出たら `aws login --region ap-southeast-2` をやり直す。

講義の動画は、IAM ユーザーのアクセスキーを `aws configure` に入れる方法。目的（パソコンから AWS を操作できるようにする）は同じ。

### 2-3. SSH の鍵を作る

サーバーに入るための鍵。AWS のアクセスキーとは別物。

```
ssh-keygen -t ed25519 -f $env:USERPROFILE\.ssh\taskapp-aws -C taskapp-aws
```

- `taskapp-aws`：秘密の鍵（パソコンから出さない）
- `taskapp-aws.pub`：公開の鍵（Terraform が AWS に渡す）

### 2-4. 自分の家のネットの住所を書く

```
cd terraform
copy terraform.tfvars.example terraform.tfvars
(Invoke-RestMethod https://checkip.amazonaws.com).Trim()
```

出てきた住所を、`terraform.tfvars` の `my_ip` に書く。**このファイルは Git に入れない**（`.gitignore` 済み）。

---

## 3. 段階1：EC2 サーバー

### 3-1. 構成

```
自分の家（my_ip）
   │ インターネット
   ▼
[インターネットゲートウェイ]（門）
   │ ルートテーブル：外へは門へ
   ▼
VPC 10.0.0.0/16（シドニー）
 ├ パブリックサブネット1（ap-southeast-2a）
 │   └ セキュリティグループ：my_ip/32 からの 22・80・8080 だけ通す
 │       └ EC2（t3.micro・Amazon Linux 2023・Java 25・Nginx）
 └ パブリックサブネット2（ap-southeast-2b）：今は空。段階2の RDS が2つの区画を必要とするため
```

講義の最初の案（ALB・ECS・NAT ゲートウェイ・RDS・S3・CloudFront）は、個人の課題には重たく、月に数千円以上かかるので使わない。

| ファイル | 中身 |
| --- | --- |
| `main.tf` | Terraform と AWS プロバイダの設定（シドニー） |
| `variables.tf` | 変えられる値（地域、名前、サーバーの大きさ、家の住所、公開の鍵の場所） |
| `vpc.tf` | VPC・インターネットゲートウェイ・パブリックサブネット2つ・ルートテーブル |
| `security_groups.tf` | EC2：22（SSH）・80（Nginx）を、家の住所からだけ（8080 は段階3で外した）。RDS：5432 を EC2 からだけ（段階2） |
| `ec2.tf` | EC2 1台。起動時に Java 25（Amazon Corretto）と Nginx を入れる |
| `outputs.tf` | サーバーの住所・SSH のコマンド・URL・RDS の住所・RDS のパスワード（画面には出さない） |
| `rds.tf` | RDS（段階2）：パスワード・DB サブネットグループ・RDS 本体 |
| `terraform.tfvars.example` | `terraform.tfvars` の見本 |

サーバーの大きさは、無料プランで使えるものを AWS に聞いて決めた（講義の t2.micro は、このアカウントの一覧になかった）：

```
aws ec2 describe-instance-types --filters Name=free-tier-eligible,Values=true --query "InstanceTypes[].InstanceType" --output text
```

### 3-2. 作る

```
cd terraform
terraform init
terraform fmt
terraform validate
terraform plan -out=stage1.tfplan
```

`plan` は「何を作るか」を見せるだけで、何も作らない。中身を確かめてから作る：

```
terraform apply stage1.tfplan
```

段階1では 14 個できる（VPC・ゲートウェイ・サブネット2つ・ルートテーブルと貼り付け2つ・セキュリティグループと入口3つ・出口1つ・鍵・EC2）。最後に住所と URL が出る。

### 3-3. 確かめる

1〜2 分待って、Java と Nginx が入ってから：

```
ssh -i $env:USERPROFILE\.ssh\taskapp-aws ec2-user@（EC2 の住所）
```

サーバーの中で：

```
java -version
systemctl is-active nginx
```

結果（2026-12-06）：

| 確かめたこと | 結果 |
| --- | --- |
| SSH で入れる | OK |
| `java -version` | 25.0.5.1（Amazon Corretto） |
| Nginx | active（1.30.8） |
| パソコンのブラウザで `http://（EC2 の住所）` | 「Welcome to nginx!」が出た |
| セキュリティグループ | 22・80・8080 とも、家の住所（/32）からだけ |

---

## 4. 段階2：RDS（PostgreSQL）

### 4-1. 構成

```
自分の家 ──✕──→ RDS（外からの住所がないので、届かない）

自分の家 ──22──→ EC2 ──5432──→ RDS（PostgreSQL 18.7）
                  （EC2 の名札を持つサーバーからだけ通す）
```

| 作るもの | 中身 |
| --- | --- |
| パスワード（`random_password`） | Terraform が 24 文字を作る。tfstate にだけ残る（Git に入れない） |
| DB サブネットグループ | RDS を置く区画のまとまり。段階1のサブネット2つ（RDS は、ちがう場所の区画を2つ以上必要とする） |
| RDS 用のセキュリティグループ | 5432 番を、**EC2 のセキュリティグループを持つサーバーからだけ**通す。住所ではなく名札で許すので、EC2 の住所が変わっても直さなくてよい |
| RDS 本体 | PostgreSQL 18.7（要件定義書 13.4 と同じ版）、db.t4g.micro、ディスク 20GB（暗号化）、1台、外からの住所なし（`publicly_accessible = false`）、自動バックアップなし（練習用） |

版とサイズは、AWS に聞いて決めた：

```
aws rds describe-db-engine-versions --engine postgres --query "DBEngineVersions[].EngineVersion" --output text
```

講義の動画では、ユーザー名とパスワードを人が考えて `terraform.tfvars` に書いている。ここでは、パスワードを Terraform に作らせて、ファイルには書かない。パスワードを見るとき：

```
terraform output -raw db_password
```

### 4-2. 作る

```
terraform init -upgrade      # パスワードを作る部品（random）を足したので
terraform plan -out=stage2.tfplan
terraform apply stage2.tfplan
```

段階2では 5 個できる。RDS は作るのに 5〜10 分かかる。

### 4-3. 確かめる

EC2 に入って、PostgreSQL の道具（`psql`）を入れ、RDS につなぐ：

```
ssh -i $env:USERPROFILE\.ssh\taskapp-aws ec2-user@（EC2 の住所）
sudo dnf install -y postgresql18
psql -h（RDS の住所） -U taskboard -d taskboard
```

結果（2026-12-06）：

| 確かめたこと | 結果 |
| --- | --- |
| EC2 から RDS へ | つながった（`psql 18.7`、データベース `taskboard`、ユーザー `taskboard`） |
| パソコンから RDS の 5432 番へ | つながらない（RDS の住所は VPC の中の 10.0.x.x） |
| `terraform plan` | No changes（設計図と AWS の中身が一致） |

### 4-4. 途中で止めてしまったとき（`terraform import`）

`apply` を途中で止めると、AWS では作られているのに、Terraform の記録（tfstate）にのっていないことがある。そのままだと `terraform destroy` でも消えず、お金がかかり続ける。

1. AWS に何があるか見る：`terraform state list` と `aws rds describe-db-instances`
2. 作成中なら、終わるまで待つ：`aws rds wait db-instance-available --db-instance-identifier taskapp-db`
3. 記録に取りこむ：`terraform import aws_db_instance.main taskapp-db`
4. `terraform plan` で差を見る。取りこんだ RDS はパスワードを読み出せないので、同じパスワードの設定し直しが出る。`apply` すると No changes になる

---

## 5. 段階3：アプリを置く（デプロイ）

### 5-1. 構成

```
自分のブラウザ ──80──→ EC2
                        ├ Nginx（80）
                        │   ├ 画面のファイル（/opt/taskapp/web）をそのまま返す
                        │   └ /api/ で始まる依頼 → Spring Boot（127.0.0.1:8080）へ中継
                        └ Spring Boot（EC2 の中からだけ。サービスとして動く）
                              │ 5432
                              ▼
                            RDS（PostgreSQL 18.7）
```

- 画面と API が**同じ入り口（ポート 80）**なので、CORS（ちがう住所どうしの通信の制限）の問題が起きない。アプリのコードは変えていない
- Spring Boot は `application.properties` のまま 127.0.0.1:8080 で待つ。外からは Nginx 経由でだけ届くので、セキュリティグループの 8080 は外した
- RDS の住所・ユーザー・パスワードは、EC2 の中の `/etc/taskapp.env`（root だけが読める）に置く。Git には入れない。講義の動画は `application-prod.yml` にパスワードを書いているが、ここではファイルに書かない
- 最初の起動で、Flyway が RDS にテーブルと最初の3つのリストを作る

| ファイル（`deploy/`） | 中身 |
| --- | --- |
| `deploy.ps1` | デプロイのスクリプト（ビルド → 送る → 設定 → 起動 → 確認） |
| `taskapp.service` | Spring Boot をサービス（systemd）にする設定。起動時に自動で動き、止まったら動かし直す。Java のメモリは 384MB まで |
| `nginx/taskapp.conf` | Nginx の設定（`/api/` の中継と、画面のファイルの場所）。Amazon Linux の Nginx が最初から読みこむ `/etc/nginx/default.d/` に置く |

### 5-2. デプロイする

リポジトリのフォルダで、PowerShell から：

```
.\deploy\deploy.ps1
```

| 順番 | スクリプトがすること |
| --- | --- |
| 1 | 画面（`npm run build`）とバックエンド（`mvnw package`）をビルドする |
| 2 | Terraform の記録から、EC2 の住所・RDS の住所・パスワードを読む（パスワードは画面に出さない） |
| 3 | `.jar`・画面のファイル・設定ファイルを、`scp` で EC2 に送る。RDS の設定は、パスワードを含むので SSH の入力で渡す |
| 4 | EC2 で設定を置き、Spring Boot（サービス）と Nginx を動かし直す |
| 5 | EC2 の中から、Spring Boot・Nginx 経由の API・画面が 200 を返すか確かめる |

もうビルドしてあるときは `.\deploy\deploy.ps1 -SkipBuild`。画面のファイルは毎回 `/opt/taskapp/releases/web-（日時）` に置き、`/opt/taskapp/web` をそこに向け直す。

### 5-3. 確かめる

結果（2026-12-06）：

| 確かめたこと | 結果 |
| --- | --- |
| ブラウザで `http://（EC2 の住所）` | アプリのボードが出た |
| カードの追加・移動・削除 | できた。EC2 から `psql` で見ると、RDS に入っている |
| 外から 8080 | 届かない（8080 のドアを外した。Spring Boot も EC2 の中からだけ受け付ける） |
| EC2 を再起動 | Spring Boot と Nginx が自動で起動し、カードも残っていた |

ブラウザで、前に見た「Welcome to nginx!」が出るときは、ブラウザが覚えている古い画面。**Ctrl ＋ F5** で読み直す。

---

## 6. お金

- このアカウントは無料プラン（2027-06-01 まで、クレジット 100 ドル）。使った分はクレジットから引かれる
- 段階1でお金が減るのは、EC2 と、外から見える住所（パブリック IPv4）だけ。VPC・サブネット・ゲートウェイ・セキュリティグループは無料
- 使わないときは、消す（下の 5）。設計図があるので、`terraform apply` でいつでも同じものを作り直せる
- RDS（段階2）は EC2 よりクレジットの減りが速い（つけっぱなしで、月に十数ドルぶんくらいの見込み）。使わない日は消す

## 7. 消す

```
cd terraform
terraform plan -destroy
terraform destroy
```

`terraform destroy` は、設計図で作ったものを**全部**消す。消す前に、何が消えるかの一覧を必ず確かめる。

## 8. 困ったとき

| 症状 | 原因 | 直し方 |
| --- | --- | --- |
| `Your session has expired` | `aws login` の期限切れ | `aws login --region ap-southeast-2` |
| SSH やブラウザでつながらなくなった | 家のネットの住所が変わった（ルーターの再起動など） | `terraform.tfvars` の `my_ip` を書き換えて `terraform plan` → `apply` |
| `aws login` で地域のエラー | プロジェクトの地域とちがう | `--region ap-southeast-2` を付ける |
| `plan` で、変えていない EC2 の `user_data` が変わると出る | `.tf` ファイルの改行が CRLF（Windows 式）になった | `.gitattributes` で `*.tf` を LF に固定する（済み）。そのまま `apply` すると EC2 が再起動して住所が変わる |
| `apply` を途中で止めた | 記録にのっていないものがある | 4-4 の `terraform import` |
| ブラウザに「Welcome to nginx!」が出る | ブラウザが古い画面を覚えている | Ctrl ＋ F5 |
| デプロイで `set: command not found` | PowerShell が、EC2 に渡す文字の先頭に目に見えない印（BOM）を付けた | スクリプトで取り除いている（済み） |
| アプリが動かない | Spring Boot の起動に失敗した | EC2 で `sudo journalctl -u taskapp -n 100` を見る |
| PowerShell で `-out=…` がエラー | PowerShell が `=` のあとを分けてしまう | `"-out=stage1.tfplan"` のように引用符でかこむ |

## 9. Git に入れないもの

| もの | 理由 |
| --- | --- |
| `terraform/terraform.tfvars` | 家のネットの住所 |
| `*.tfstate`・`*.tfplan` | 作ったものの記録。RDS のパスワードも入っている |
| `terraform/.terraform/` | ダウンロードした部品 |
| `~/.ssh/taskapp-aws`・`~/.aws/` | 鍵と認証情報（リポジトリの外にある） |
| EC2 の `/etc/taskapp.env` | RDS のパスワード（EC2 の中にだけある） |

`terraform/.terraform.lock.hcl`（プロバイダの版の固定）は Git に入れる。
