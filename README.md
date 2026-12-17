# exastro-playbook

Exastro IT Automation (ITA) v2.x の Ansible Legacy Role で使う、ログ採取用のロール一式です。

Linux ホストのログファイルを採取し、ログ格納先サーバ（`exastro-sv`）へ世代管理しながら保管します。2つの Movement を Conductor でつないで実行します。

## 構成

```
legacy_role/
└── roles/
    ├── log_collect_gatherings/   # Movement1: 対象ホストのログを確認して Conductorディレクトリへ取得
    │   ├── defaults/main.yml
    │   └── tasks/
    │       ├── main.yml
    │       └── stage_logs.yml
    └── log_collect_building/     # Movement2: exastro-sv へ配置・前回分zip化・保管期間管理
        ├── defaults/main.yml
        └── tasks/
            ├── main.yml
            └── store_logs.yml
```

## 処理の流れ

```
Conductor
  ├─ Movement1: log_collect_gatherings（作業対象: ログ採取対象ホスト）
  │    1. 入力チェック（3リストの行数、同じ格納先での同名ファイル）
  │    2. 対象ログの存在確認（1つでも無ければ一覧を出して異常終了）
  │    3. ログを Conductorディレクトリへ fetch
  │    4. ファイル名・格納先・保管期間を書いた変数ファイルを出力
  │
  └─ Movement2: log_collect_building（作業対象: exastro-sv）
       1. Movement1 が出力した変数ファイルを読み込む
       2. 格納先ディレクトリを用意する（無ければ作成）
       3. <格納先>/<実行時刻>/<ホスト名>/ を作成する
       4. 前回分の実行時刻ディレクトリを zip 化する（検証OKなら元ディレクトリを削除）
       5. ログファイルを配置する
       6. 格納できたか確認する（失敗分は記録し、異常終了にはしない）
       7. 保管期間を過ぎたディレクトリ・zip を削除する
       8. 結果を出力する
```

Movement 間のデータ受け渡しには、Exastro の予約変数 `__conductor_workflowdir__`（Conductor インスタンス単位の共有ディレクトリ）を使います。

```
{{ __conductor_workflowdir__ }}/log_collect/
├── files/<ホスト名>/<元の絶対パス>   # 取得したログ本体
└── vars/<ホスト名>.yml               # Movement2 が読む変数ファイル
```

### 格納先のレイアウト

```
<ログ格納先>/<実行時刻 YYYYMMDD_HHMMSS>/<ホスト名>/<ファイル名>
例) /var/log_collect/20261202_151200/web01/messages
```

- 元のディレクトリ構成は残さず、ファイルだけを置きます。同じ格納先に同名ファイルがあると上書きになるため、Movement1 の時点で検出して異常終了させます。
- 前回分の実行時刻ディレクトリは、次の実行時に `<実行時刻>.zip` に圧縮します。zip 化は対象ホストの Python 標準ライブラリ（`python -m zipfile`）で行うため、外部コレクションは要りません。
- 保管期間は、ディレクトリ名の日時と今回の実行時刻の差で判定します。同じ格納先に異なる保管期間の行がある場合は、最も長い保管期間を使います。

## 変数（パラメータシート）

### Movement1: パラメータシート「ログ採取設定」

ホスト単位・バンドルON。1行が1ログファイルに対応し、3つのリストは代入順序で同じ順に並べます。

| 変数名 | 内容 | デフォルト値 |
| --- | --- | --- |
| `VAR_target_log_files` | 対象ログファイル（絶対パス） | `[/var/log/messages]` |
| `VAR_log_store_dirs` | ログ格納先（exastro-sv 上の絶対パス） | `[/var/log_collect]` |
| `VAR_retention_days` | 保管期間（日） | `[30]` |

### Movement2: パラメータシート「ログ格納先サーバ」

ホスト単位・バンドルOFF。このシートに `exastro-sv` を登録すると、Movement2 の作業対象ホストになります。

| 変数名 | 内容 | デフォルト値 |
| --- | --- | --- |
| `VAR_store_dir_mode` | 格納ディレクトリの権限 | `"0750"` |

`defaults/main.yml` のうち `log_collect_ts_*` で始まる変数はロール内部の固定値で、代入値自動登録の対象外です。

## ロールパッケージ「ログ収集自動化」（2026-12 追加）

HW_NW 障害ログとアプリケーション/サービス障害ログを、syslog サーバへ世代管理しながら保管するロール一式です。上の「ログ採取」一式とは別の Conductor で使います。

```
legacy_role/roles/
├── get_hw_nw_log/        # syslogサーバ上の対象ログを格納先へ配置し、前回分zip化・保管期間超過の削除・保管数チェック
├── get_app_service_log/  # main.yml で接続先の OS を判定し rhel_ / win_ を読み込む。ログと変数ファイルを Conductorディレクトリへ
│   └── tasks/{main,rhel_get_app_service_log,win_get_app_service_log}.yml
└── put_log/              # 変数ファイルを読み、syslogサーバへ配置。前回分zip化・保管期間超過の削除・保管数チェック
```

| Conductor | Movement（ロール） |
|---|---|
| 【ログ収集自動化】HW_NW障害ログ取得 | ログ収集_HW_NW障害ログ取得（get_hw_nw_log） |
| 【ログ収集自動化】アプリケーション_サービス障害ログ取得（RHEL） | 【RHEL】…障害ログ取得（get_app_service_log）→ ログ収集_障害ログ格納（put_log） |
| 【ログ収集自動化】アプリケーション_サービス障害ログ取得（WIN） | 【WIN】…障害ログ取得（get_app_service_log、WinRM）→ ログ収集_障害ログ格納（put_log） |

- 格納先: `<格納先ディレクトリパス>/<YYYYMMDDHHMMSS>/<ホスト名>/<ファイル名>`
- パラメータシート: HW_NW障害ログ収集設定（取得対象ログファイルパス・格納先ディレクトリパス・保管期間日数）、アプリケーション_サービス障害ログ収集設定（取得対象ログファイルパス・格納先ディレクトリパス）、ログ収集_syslogサーバ設定（保管期間日数。put_log の作業対象ホストもこのシートで決まる）
- 一部のログが無い・格納に失敗した場合は一覧に出して正常終了。1つも無い場合は異常終了。
- アプリ側の RHEL 用と WIN 用は同じパラメータシートを使うため、RHEL ホストと Windows ホストの行は別のオペレーションに登録する。
- win_get_app_service_log.yml は未検証（構文チェックのみ）。

### OASE からオペレーション名なしで起動する場合（set_log_params、2026-12 追加）

OASE のアクションでオペレーション名を指定せず、「イベント連携」と「利用パラメータシート」で起動するときに使います。OASE が利用パラメータシートに登録できるのはイベントごとに1行だけなので、その1行の値を、後続ロールが使う「1行=1ログ」のリスト変数に展開します。

```
legacy_role/roles/
└── set_log_params/   # 改行（またはカンマ）区切りのログパスを VAR_target_log_file_paths などのリストにする
```

| Movement（インクルード順序） | ロール |
|---|---|
| HW_NW 用 | 1: set_log_params → 2: get_hw_nw_log |
| アプリ（RHEL / WIN）用 | 1: set_log_params → 2: get_app_service_log（格納は次の Movement の put_log） |

- 変数: `VAR_evlink_log_paths`（1行に1パス）、`VAR_evlink_store_dir`、`VAR_evlink_retention_days`
- 値の出どころ: データシート「ログ収集対象定義」（定義名・ログパス・格納先・保管期間日数）を、OASE が行を登録するシート「ログ収集_イベント受付」のプルダウン（参照項目）から代入値自動登録で渡す。
- get_hw_nw_log・get_app_service_log・put_log は変更なし（set_fact が defaults より優先されるため）。
- put_log の Movement には、syslog サーバの行を持つオペレーションを Conductor の個別オペレーションで指定する。

## 使い方

Exastro に登録した内容（パラメータシート・Movement・代入値自動登録設定・Conductor）と、API での登録方法は [docs/exastro_registration.md](docs/exastro_registration.md) にまとめています。

1. 2つのロールを zip にまとめ、Exastro の「Ansible Legacy Role」→「ロールパッケージ管理」に登録します。
2. Movement を2つ作成し、それぞれに `log_collect_gatherings` と `log_collect_building` を紐付けます。
3. パラメータシート「ログ採取設定」「ログ格納先サーバ」を作成し、代入値自動登録設定で上の変数に紐付けます。
4. Conductor で Movement1 → Movement2 の順につなぎ、Conductor から実行します。

本ロールは Conductor からの実行が前提です。Movement を単体で実行すると `__conductor_workflowdir__` が未定義になり、異常終了します。

## 冪等性について

- Movement1 は、ログと変数ファイルの内容が前回と同じなら `changed` になりません。
- Movement2 は実行のたびに新しい世代を作る処理なので、2回目の実行でも `changed` が出ます。個々のタスクは `creates` や `state` 指定により、二重に実行しても壊れないようにしています。

## 動作環境

- Exastro IT Automation v2.x（Ansible Legacy Role）
- 対象ホスト: Linux（Python 3）
- 使用モジュール: `ansible.builtin` のみ
