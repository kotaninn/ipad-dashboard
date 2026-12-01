# iPad Dashboard

iPadを部屋の情報ボードとして使うための、常時表示ダッシュボードです。
時計・天気・為替を表示し、AWS（S3 + CloudFront）で配信しています。

<!-- スクリーンショットを docs/screenshot.png に置いたら下の行を有効にする -->
<!-- ![screenshot](docs/screenshot.png) -->

## 機能

| 項目 | 内容 | データ取得元 |
|---|---|---|
| 時計 | 時刻・日付・曜日（1秒ごとに更新） | 端末の時刻 |
| 天気 | 現在の天気・最高/最低気温・降水確率・3時間ごとの予報（10分ごとに更新） | [Open-Meteo](https://open-meteo.com/)（APIキー不要） |
| 為替 | USD/JPY・EUR/JPY（30分ごとに更新） | [Frankfurter](https://frankfurter.dev/)（ECB参考レート） |
| 予定 | Googleカレンダー | 今後追加予定 |

## 構成

```
iPad (Safari / ホーム画面に追加)
   │ HTTPS
   ▼
CloudFront ──(OAC)──▶ S3 (非公開バケット / index.html)
   │
   └─ ブラウザから直接 Open-Meteo / Frankfurter API を呼び出し
```

- S3バケットはパブリックアクセスをすべてブロックし、CloudFrontのOAC（Origin Access Control）経由でのみ読み取りを許可
- 長時間つけっぱなしにするため、6時間ごとにページを自動で再読み込み
- 古いiPadのSafariでも動くように、ビルド不要の素のHTML/JavaScriptで実装

## インフラ（Terraform）

AWSのリソースはすべて `infra/` の Terraform コードで管理しています。

| リソース | 内容 |
|---|---|
| S3バケット | シドニーリージョン（ap-southeast-2）。パブリックアクセスはすべてブロック |
| CloudFront | HTTPSで配信。`PriceClass_200`（日本を含む地域のエッジのみ）でコストを抑制 |
| OAC | CloudFrontからS3へのリクエストにSigV4で署名 |
| バケットポリシー | このディストリビューションからの `s3:GetObject` だけを許可 |
| index.html | `cache_control = max-age=300` で、キャッシュ削除なしでも5分以内に更新が反映される |

Terraform は AWS CloudShell から実行しています（理由は「詰まったこと」を参照）。

```bash
cd infra
terraform init
terraform plan    # 変更内容を確認
terraform apply   # 反映（index.html を変更した場合も再アップロードされる）
```

天気を表示する場所は `index.html` 内の `LAT` / `LON` で変更できます。

## 詰まったこと

**CloudFrontで AccessDenied が出続けた**
バケットポリシー・OAC・暗号化設定をコンソールで順に確認しても原因がわからず、CloudShellからCLIで実際の状態を確認したところ、S3上のファイル名が `Index.html`（大文字）になっていた。
S3のキーは大文字・小文字を区別し、さらにOAC構成では存在しないオブジェクトへのアクセスが 404 ではなく 403（AccessDenied）として返るため、権限の問題に見えていた。

**コンソールでの手作業からTerraformへ移行**
最初はコンソールで手作業で構築したが、設定ミス（ファイル名やリージョンの選択）に気づきにくかったため、Terraformで作り直した。`plan` で差分を確認してから反映できるようになり、構成がコードとして残るようになった。

**組織のルール（SCP）でバケット作成が拒否された**
大学から提供されたAWSアカウントで構築しているため、組織のSCPによる制限があった。`terraform apply` が `explicit deny in a service control policy` で失敗したので、次の手順で原因を切り分けた。
1. `aws sts get-caller-identity` で、PCから実行したときの主体（自分で作ったIAMユーザー）と、コンソールの主体（大学が用意したロール）が違うことを確認
2. CloudShell（大学のロール）からテスト用バケットを作成して成功 →「IAMユーザーからの操作が拒否されている」と判断
3. 同じロールでも東京リージョンでは拒否、シドニーでは成功 →「リージョンも制限されている」と判断

SCPの中身はメンバーアカウントからは見られないため、仮説を立てて1つずつ検証した。最終的に、TerraformをCloudShellから実行し、リージョンをシドニーにすることで構築できた。

**為替APIの取得に失敗した**
APIのURLが新しいドメインに移転しており、旧URLからのリダイレクトをブラウザがブロックしていた。新しいURLに変更して解決。

## 今後の予定

- [ ] Lambda + EventBridge で定期取得し、リアルタイムの為替・株価を表示（APIキーは SSM Parameter Store で管理）
- [ ] Googleカレンダーの予定を表示
- [x] インフラを Terraform でコード化
- [ ] デプロイを GitHub Actions で自動化（OIDCでアクセスキーを使わずに認証）
