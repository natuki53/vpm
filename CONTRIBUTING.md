# natuki53 · VPM の管理

## 配布ページを編集する

Node.js と PowerShell 7.4 以降を使います。リポジトリのルートで次のコマンドを実行します。

```sh
node dev.mjs
```

[ローカルプレビュー](http://127.0.0.1:5173/vpm/) を開き、[index.html](index.html) を編集します。保存するとページが自動更新されます。終了は Ctrl+C です。

ツール一覧の `dist/index.json` がない場合は、起動時に GitHub Releases から生成します。一覧を更新するときは別のターミナルで `pwsh -File ./build.ps1` を実行します。`dist/` はビルドで上書きされます。プレビューでも VCC / ALCOM の登録先とコピーされる URL は本番用です。

## ツールを追加する

1. natuki53 の公開リポジトリに、`v1.2.3` のような正式版の GitHub Release を用意します。
2. `<パッケージID>-<バージョン>.zip` を添付します。ZIP 直下の `package.json` には `name`、`displayName`、`version` を含め、ID とバージョンをファイル名に合わせます。
3. [packages.json](packages.json) に ID とリポジトリ名の組を追加します。例は以下の通りです。

```json
{
  "com.natuki.natuavatarchecker": "natuAvatarChecker",
  "com.natuki.example": "Example"
}
```

4. PowerShell 7.4 以降で `./test.ps1` と `./build.ps1` を実行し、`dist/index.json` を確認します。例の Example は説明用です。公開済みのツールだけを登録してください。
5. [README の一覧](README.md#packages) にリンクを追加し、変更を main に反映します。GitHub Actions の **Update VPM listing** が一覧と配布ページを更新します。

## 更新の仕組み

- 公開された ZIP の SHA-256 と依存関係を登録します。登録対象は `packages.json` に明記したリポジトリです。
- 過去の正式版を一覧に残し、下書きとプレリリースは除外します。ID やバージョンの不一致、ZIP の欠落、チェックサムの不一致がある場合は公開を中止します。公開済みのタグと ZIP は維持してください。
- main へのプッシュ、毎時 17 分（UTC）の定期処理、手動実行で確認し、配布内容が変わったときだけ Pages にデプロイします。反映を急ぐ場合は Actions から手動で実行できます。
- 公開先は `natuki53/vpm` の GitHub Pages です。Pages のソースを GitHub Actions にして、Actions 変数 `VPM_PUBLISH_ENABLED` が `true` の間だけ配布処理を有効にします。
