# Exastro 登録内容と登録手順（ログ採取 Conductor）

Exastro IT Automation 2.10.1 のワークスペースに、ログ採取 Conductor 一式を登録した記録です（2026-12-02 登録）。
画面で操作したものと REST API で登録したものを分けて書きます。API で登録したものには、同じ登録を `curl` で再現する方法を付けます。

## 目次

- [1. 登録したもの一覧](#1-登録したもの一覧)
- [2. 登録の順序](#2-登録の順序)
- [3. ブラウザで設定したもの](#3-ブラウザで設定したもの)
  - [3.1 パラメータシート「ログ採取設定」](#31-パラメータシートログ採取設定)
  - [3.2 パラメータシート「ログ格納先サーバ」](#32-パラメータシートログ格納先サーバ)
  - [3.3 Conductor「ログ採取」](#33-conductorログ採取)
  - [3.4 Conductor の実行](#34-conductor-の実行)
- [4. API で設定したもの](#4-api-で設定したもの)
  - [4.0 API の共通事項（URL・認証）](#40-api-の共通事項url認証)
  - [4.1 ロールパッケージの登録・更新](#41-ロールパッケージの登録更新)
  - [4.2 Movement の登録](#42-movement-の登録)
  - [4.3 Movement とロールの紐付け](#43-movement-とロールの紐付け)
  - [4.4 代入値自動登録設定](#44-代入値自動登録設定)
  - [4.5 オペレーションの登録](#45-オペレーションの登録)
  - [4.6 パラメータシートへの値の登録](#46-パラメータシートへの値の登録)
  - [4.7 登録結果・実行結果の確認](#47-登録結果実行結果の確認)
- [5. 登録しなかったもの・API で失敗したもの](#5-登録しなかったものapi-で失敗したもの)
- [6. 実行履歴](#6-実行履歴)

---

## 1. 登録したもの一覧

| # | メニュー | 登録内容 | 方法 | 件数 |
|---|---------|---------|------|-----:|
| 1 | パラメータシート作成 > パラメータシート定義・作成 | ログ採取設定（`log_collect_setting`） | ブラウザ | 1 |
| 2 | パラメータシート作成 > パラメータシート定義・作成 | ログ格納先サーバ（`log_store_server`） | ブラウザ | 1 |
| 3 | Ansible-LegacyRole > ロールパッケージ管理 | `log_collect`（登録1回・更新3回） | API | 1 |
| 4 | Ansible-LegacyRole > Movement一覧 | ログ採取_01 / ログ採取_02 | API | 2 |
| 5 | Ansible-LegacyRole > Movement-ロール紐付 | 01 → gatherings、02 → building | API | 2 |
| 6 | Ansible-LegacyRole > 代入値自動登録設定 | ログ採取設定 3項目 × 代入順序 1〜10、ログ格納先サーバ 1項目 | API | 31 |
| 7 | 基本コンソール > オペレーション一覧 | ログ採取_動作確認 | API | 1 |
| 8 | 入力用 > ログ採取設定 | exastro-sv の2行（動作確認用） | API | 2 |
| 9 | 入力用 > ログ格納先サーバ | exastro-sv の1行（動作確認用） | API | 1 |
| 10 | Conductor > Conductor編集/作業実行 | Conductor「ログ採取」（Start → 01 → 02 → End） | ブラウザ | 1 |
| 11 | Conductor > Conductor編集/作業実行 | Conductor の作業実行 | ブラウザ | 4回 |

機器一覧（`exastro-sv`）は以前から登録されていたものを使っています。今回は登録・変更していません。

## 2. 登録の順序

後の手順が前の手順の登録内容を参照するので、この順に登録します。

```mermaid
flowchart TD
    A["① パラメータシート作成（ブラウザ）<br/>ログ採取設定・ログ格納先サーバ"] --> D
    B["② ロールパッケージ登録（API）"] --> C["③ Movement 登録（API）"]
    C --> C2["④ Movement-ロール紐付（API）"]
    C2 --> D["⑤ 代入値自動登録設定（API）"]
    D --> E["⑥ Conductor 作成（ブラウザ）"]
    E --> F["⑦ オペレーション登録（API）"]
    F --> G["⑧ パラメータシートへ値を登録（API）"]
    G --> H["⑨ Conductor 実行（ブラウザ）"]
```

- 代入値自動登録設定（⑤）は、パラメータシート（①）と、Movement に紐付けたロールの変数（④）の両方が必要です。
- パラメータシートへの値の登録（⑧）は、オペレーション（⑦）が必要です。

---

## 3. ブラウザで設定したもの

### 3.1 パラメータシート「ログ採取設定」

メニュー: **パラメータシート作成 > パラメータシート定義・作成**

**パラメータシート作成情報**

| 項目 | 設定値 |
|------|--------|
| パラメータシート名 | ログ採取設定 |
| パラメータシート名(REST) | `log_collect_setting` |
| 作成対象 | パラメータシート（ホスト/オペレーションあり）（初期値のまま） |
| 表示順序 | 1 |
| ホストグループ利用有無 | 利用しない（初期値のまま） |
| バンドル利用有無 | **利用する**（チェックを入れる） |
| 対象メニューグループ | 入力用 / 代入値自動登録用 / 参照用（初期値のまま） |

**項目**（「項目追加」で3項目にする）

| 項目 | 項目の名称 | 項目の名称(REST) | 入力方式 | 最大バイト数 / 範囲 | 必須 | 一意制約 |
|-----|-----------|-----------------|---------|-------------------|:---:|:---:|
| 1 | 対象ログファイル | `target_log_file` | 文字列(単一行) | 4096 | ✅ | – |
| 2 | ログ格納先 | `log_store_dir` | 文字列(単一行) | 4096 | ✅ | – |
| 3 | 保管期間（日） | `retention_days` | 整数 | 最小値 1 / 最大値 3650 | ✅ | – |

入力したら「作成」を押し、確認ダイアログで「OK」を押します。
**パラメータシート作成 > パラメータシート作成履歴** でステータスが「完了」になったことを確認します。

### 3.2 パラメータシート「ログ格納先サーバ」

メニュー: **パラメータシート作成 > パラメータシート定義・作成**

Movement2 の作業対象ホスト（exastro-sv）を決めるためのシートです。Exastro v2 では作業対象ホストを直接登録できません。パラメータシートに行を登録したホストが、そのシートの値を代入する Movement の作業対象になります。

| 項目 | 設定値 |
|------|--------|
| パラメータシート名 | ログ格納先サーバ |
| パラメータシート名(REST) | `log_store_server` |
| 作成対象 | パラメータシート（ホスト/オペレーションあり） |
| 表示順序 | 2 |
| ホストグループ利用有無 | 利用しない |
| バンドル利用有無 | 利用しない |
| 対象メニューグループ | 入力用 / 代入値自動登録用 / 参照用 |

| 項目 | 項目の名称 | 項目の名称(REST) | 入力方式 | 最大バイト数 | 正規表現 | 初期値 | 必須 |
|-----|-----------|-----------------|---------|------------:|---------|-------|:---:|
| 1 | 格納ディレクトリの権限 | `store_dir_mode` | 文字列(単一行) | 4 | `^0[0-7]{3}$` | `0750` | ✅ |

### 3.3 Conductor「ログ採取」

メニュー: **Conductor > Conductor編集/作業実行**

1. 右側の Movement 一覧から「ログ採取_01_ログ存在確認・格納」と「ログ採取_02_ログ配置・世代管理」をキャンバスへドラッグする
2. ノードをつなぐ: Start → ログ採取_01 → ログ採取_02 → End
3. Conductor 名称に「ログ採取」と入力し、「登録」→ 確認ダイアログで登録する

| 項目 | 設定値 |
|------|--------|
| Conductor名称 | ログ採取 |
| ノード | Start → ログ採取_01_ログ存在確認・格納 → ログ採取_02_ログ配置・世代管理 → End |
| 各 Movement ノードの個別オペレーション | 指定しない |
| スキップ | しない |
| 通知 | なし |

登録後の Conductor クラスID: `cd65da02-69b0-49c6-ae5e-11ed689f8d35`

### 3.4 Conductor の実行

メニュー: **Conductor > Conductor編集/作業実行**（Conductor「ログ採取」を開いた状態）

1. 「作業実行」を押す
2. 「オペレーション選択」で「ログ採取_動作確認」を選び、「選択決定」を押す
3. 「作業実行」を押す（即時実行）
4. Movement2 の作業状態確認画面で、ログの最後に「取得したログファイル」「格納に失敗したログファイル」が出ていることを確認する

12/2 は API での実行に失敗したため画面で実行しました。正しい API は [5章](#5-登録しなかったものapi-で失敗したもの) に書いています（12/3 に確認済み）。

---

## 4. API で設定したもの

12/2 は、ブラウザでログインした画面上から、画面のアクセストークンを使って同じ REST API を呼びました（`fetch` で `maintenance/all` に POST）。
以下は、その API を端末の `curl` で呼ぶ形に書き直したものです。リクエストの本文は、実際に送ったものと同じです。

### 4.0 API の共通事項（URL・認証）

#### URL

```
{ITA_URL}/api/{Organization ID}/workspaces/{Workspace ID}/ita/menu/{メニューのREST名}/maintenance/all/
```

| 操作 | メソッド | パス（`/ita` より後） |
|------|---------|----------------------|
| 一覧を取得 | POST | `/menu/{メニュー}/filter/`（本文 `{}` で全件） |
| 登録・更新・廃止 | POST | `/menu/{メニュー}/maintenance/all/` |
| 項目の定義を確認 | GET | `/menu/{メニュー}/info/` |
| プルダウンの選択肢を確認 | GET | `/menu/{メニュー}/info/pulldown/` |

`maintenance/all` の本文は配列で、1要素が1行です。`type` に `Register`（登録）/ `Update`（更新）/ `Discard`（廃止）/ `Restore`（復活）を指定します。

```json
[{"type": "Register", "parameter": {"列のREST名": "値"}}]
```

#### 環境変数

```bash
export ITA_URL="http://<Exastroのホスト>:<ポート>"   # 例: 画面の URL の「/myorg/...」より前
export ITA_ORG="myorg"
export ITA_WS="dev1"
export ITA_API="${ITA_URL}/api/${ITA_ORG}/workspaces/${ITA_WS}/ita"
```

#### 認証

どちらかを使います。パスワードやトークンはファイルに書かず、端末で変数に入れてください。

**A. Basic 認証**（いちばん簡単）

```bash
read -r -p "user: " ITA_USER; read -r -s -p "password: " ITA_PASS; echo
AUTH=(-u "${ITA_USER}:${ITA_PASS}")
```

**B. Bearer 認証**（リフレッシュトークンからアクセストークンを取る）

リフレッシュトークンは Exastro の画面（ユーザー名のメニュー > トークン払い出し）で取得します。

```bash
read -r -s -p "refresh token: " REFRESH_TOKEN; echo
ACCESS_TOKEN=$(curl -s -X POST "${ITA_URL}/auth/realms/${ITA_ORG}/protocol/openid-connect/token" \
  -d "client_id=_${ITA_ORG}-api" -d "grant_type=refresh_token" -d "refresh_token=${REFRESH_TOKEN}" \
  | jq -r .access_token)
AUTH=(-H "Authorization: Bearer ${ACCESS_TOKEN}")
```

> 12/2 の作業は画面のアクセストークン（B と同じ Bearer 方式）で実施しました。A と B のトークン取得の手順は、端末からはまだ試していません。初回は 4.7 の確認 API で認証が通るか確かめてから登録してください。

#### 共通の呼び出し関数

```bash
ita() {  # 使い方: ita <パス> [JSON本文]   本文があれば POST、なければ GET
  if [ -n "${2:-}" ]; then
    curl -s "${AUTH[@]}" -H "Content-Type: application/json" -X POST "${ITA_API}$1" -d "$2"
  else
    curl -s "${AUTH[@]}" "${ITA_API}$1"
  fi
}
```

成功すると `"message": "SUCCESS"` が返り、`data.Register` / `data.Update` に件数が入ります。

### 4.1 ロールパッケージの登録・更新

メニュー: **Ansible-LegacyRole > ロールパッケージ管理**（`role_package_list`）

ロールの zip は、zip の直下に `roles/` が来るように作ります。

```bash
cd legacy_role
zip -rq ../log_collect_role_package.zip roles -x '*.DS_Store'
cd ..
PKG_B64=$(base64 -i log_collect_role_package.zip | tr -d '\n')
```

**登録**（初回）。ファイルは `file` の中に Base64 で入れます。

```bash
ita /menu/role_package_list/maintenance/all/ "$(jq -n --arg f "$PKG_B64" '[{
  type: "Register",
  parameter: {
    role_package_name: "log_collect",
    zip_format_role_package_file: "log_collect_role_package.zip",
    description: "ログ採取Conductor用（log_collect_gatherings / log_collect_building）",
    discard: "0"
  },
  file: { zip_format_role_package_file: $f }
}]')"
```

**更新**（ロールを直したとき）。`item_no` と `last_update_date_time` に今の値を入れる必要があるので、先に一覧から取ります（12/2 は 3回更新しました）。

```bash
CUR=$(ita /menu/role_package_list/filter/ '{}' \
  | jq '.data[].parameter | select(.role_package_name=="log_collect")')

ita /menu/role_package_list/maintenance/all/ "$(jq -n --arg f "$PKG_B64" --argjson c "$CUR" '[{
  type: "Update",
  parameter: {
    item_no: $c.item_no,
    role_package_name: "log_collect",
    zip_format_role_package_file: "log_collect_role_package.zip",
    description: $c.description,
    last_update_date_time: $c.last_update_date_time,
    discard: "0"
  },
  file: { zip_format_role_package_file: $f }
}]')"
```

登録後の項番: `771827ab-0fb9-49b5-855a-91022f4d9c17`

### 4.2 Movement の登録

メニュー: **Ansible-LegacyRole > Movement一覧**（`movement_list_ansible_role`）

| 項目（REST名） | ログ採取_01 | ログ採取_02 |
|---------------|------------|------------|
| Movement名（`movement_name`） | ログ採取_01_ログ存在確認・格納 | ログ採取_02_ログ配置・世代管理 |
| オーケストレータ（`orchestrator`） | Ansible Legacy Role | Ansible Legacy Role |
| ホスト指定形式（`host_specific_format`） | IP | IP |
| WinRM接続（`winrm_connection`） | False | False |
| 実行環境（`ansible_agent_execution_environment`） | `~[Exastro standard] default` | 同左 |
| ヘッダーセクション（`header_section`） | 下記 | 下記 |

```bash
HEADER=$'- hosts: all\n  remote_user: "{{ __loginuser__ }}"\n  gather_facts: no\n  become: yes\n'

ita /menu/movement_list_ansible_role/maintenance/all/ "$(jq -n --arg h "$HEADER" '
  def mv($name; $rem): {type: "Register", parameter: {
    movement_name: $name, orchestrator: "Ansible Legacy Role",
    host_specific_format: "IP", winrm_connection: "False",
    ansible_agent_execution_environment: "~[Exastro standard] default",
    header_section: $h, remarks: $rem, discard: "0"}};
  [ mv("ログ採取_01_ログ存在確認・格納"; "対象ホストのログ存在確認→Conductorディレクトリへログと変数ファイルを格納（ロール log_collect_gatherings）"),
    mv("ログ採取_02_ログ配置・世代管理"; "exastro-svの格納先へ配置・前回分zip化・保管期間超過削除（ロール log_collect_building）") ]')"
```

登録後の MovementID: 01 = `92d85a7b-b130-47b2-b379-ea36e09f596d` / 02 = `e02486cb-2f92-43a3-bfed-6a1380bb4c97`

### 4.3 Movement とロールの紐付け

メニュー: **Ansible-LegacyRole > Movement-ロール紐付**（`movement_role_link`）

ロールは「ロールパッケージ名:ロール名」の形で指定します。

| Movement | ロール | インクルード順序 |
|----------|-------|:---:|
| ログ採取_01_ログ存在確認・格納 | `log_collect:log_collect_gatherings` | 1 |
| ログ採取_02_ログ配置・世代管理 | `log_collect:log_collect_building` | 1 |

```bash
ita /menu/movement_role_link/maintenance/all/ '[
  {"type":"Register","parameter":{"movement":"ログ採取_01_ログ存在確認・格納","role_package_name_role_name":"log_collect:log_collect_gatherings","include_order":"1","discard":"0"}},
  {"type":"Register","parameter":{"movement":"ログ採取_02_ログ配置・世代管理","role_package_name_role_name":"log_collect:log_collect_building","include_order":"1","discard":"0"}}
]'
```

指定できる値は `ita /menu/movement_role_link/info/pulldown/` で確認できます。

### 4.4 代入値自動登録設定

メニュー: **Ansible-LegacyRole > 代入値自動登録設定**（`subst_value_auto_reg_setting_ansible_role`）

| No | パラメータシート項目（`menu_group_menu_item`） | 項目の代入順序（`column_substitution_order`） | 登録方式 | Movement | 変数（`variable_name`） | 代入順序（`substitution_order`） |
|----|---------------------------------|:---:|:---:|---------|--------|:---:|
| 1〜10 | 代入値自動登録用:ログ採取設定:パラメータ/対象ログファイル | 1〜10 | Value型 | ログ採取_01 | VAR_target_log_files | 1〜10 |
| 11〜20 | 代入値自動登録用:ログ採取設定:パラメータ/ログ格納先 | 1〜10 | Value型 | ログ採取_01 | VAR_log_store_dirs | 1〜10 |
| 21〜30 | 代入値自動登録用:ログ採取設定:パラメータ/保管期間（日） | 1〜10 | Value型 | ログ採取_01 | VAR_retention_days | 1〜10 |
| 31 | 代入値自動登録用:ログ格納先サーバ:パラメータ/格納ディレクトリの権限 | – | Value型 | ログ採取_02 | VAR_store_dir_mode | – |

- 「ログ採取設定」はバンドルを使うので、項目の代入順序（1行目、2行目…）ごとに1件ずつ紐付けます。1ホストあたり10行まで使えるよう、1〜10 を登録しました。11行目以降を使うときは、11〜 を3項目分追加します。
- `variable_name` は「Movement名:変数名」の形で指定します。

**ログ採取_01（30件）**

```bash
MV1="ログ採取_01_ログ存在確認・格納"
ita /menu/subst_value_auto_reg_setting_ansible_role/maintenance/all/ "$(jq -n --arg mv "$MV1" '
  [ range(1; 11) as $n
    | (["対象ログファイル","VAR_target_log_files"], ["ログ格納先","VAR_log_store_dirs"], ["保管期間（日）","VAR_retention_days"]) as [$item, $var]
    | {type: "Register", parameter: {
        menu_group_menu_item: ("代入値自動登録用:ログ採取設定:パラメータ/" + $item),
        column_substitution_order: ($n | tostring),
        registration_method: "Value型",
        movement: $mv,
        variable_name: ($mv + ":" + $var),
        substitution_order: ($n | tostring),
        discard: "0"}} ]')"
```

**ログ採取_02（1件）**

```bash
MV2="ログ採取_02_ログ配置・世代管理"
ita /menu/subst_value_auto_reg_setting_ansible_role/maintenance/all/ "$(jq -n --arg mv "$MV2" '[{
  type: "Register", parameter: {
    menu_group_menu_item: "代入値自動登録用:ログ格納先サーバ:パラメータ/格納ディレクトリの権限",
    registration_method: "Value型",
    movement: $mv,
    variable_name: ($mv + ":VAR_store_dir_mode"),
    discard: "0"}}]')"
```

> 12/2 は、1件だけ先に登録して形式を確かめてから、残りの 29件をまとめて登録しました。上の例は 30件をまとめて登録します。

### 4.5 オペレーションの登録

メニュー: **基本コンソール > オペレーション一覧**（`operation_list`）

```bash
ita /menu/operation_list/maintenance/all/ '[
  {"type":"Register","parameter":{"operation_name":"ログ採取_動作確認","scheduled_date_for_execution":"2026/12/02 00:00:00","remarks":"ログ採取Conductorの動作確認用","discard":"0"}}
]'
```

### 4.6 パラメータシートへの値の登録

メニュー: **入力用 > ログ採取設定**（`log_collect_setting`）/ **入力用 > ログ格納先サーバ**（`log_store_server`）

オペレーションは「実施予定日時_オペレーション名」の形で指定します（例 `2026/12/02 00:00_ログ採取_動作確認`）。正しい値は `ita /menu/log_collect_setting/info/pulldown/` の `operation_name_select` で確認できます。
バンドルの行番号は `input_order` で指定します。

```bash
OP="2026/12/02 00:00_ログ採取_動作確認"

# ログ格納先サーバ（Movement2 の作業対象ホストになる）
ita /menu/log_store_server/maintenance/all/ "$(jq -n --arg op "$OP" '[
  {type:"Register", parameter:{host_name:"exastro-sv", operation_name_select:$op, store_dir_mode:"0750", discard:"0"}}]')"

# ログ採取設定（1行 = 1ログファイル）
ita /menu/log_collect_setting/maintenance/all/ "$(jq -n --arg op "$OP" '[
  {type:"Register", parameter:{host_name:"exastro-sv", operation_name_select:$op, input_order:"1", target_log_file:"/var/log/dnf.log",  log_store_dir:"/var/log_collect", retention_days:"30", discard:"0"}},
  {type:"Register", parameter:{host_name:"exastro-sv", operation_name_select:$op, input_order:"2", target_log_file:"/var/log/messages", log_store_dir:"/var/log_collect", retention_days:"30", discard:"0"}}]')"
```

### 4.7 登録結果・実行結果の確認

12/2 も登録のたびに、次の API で結果を確認しました。

```bash
# パラメータシートの作成状況（ブラウザで作成した後に「完了」になったか）
ita /menu/menu_creation_history/filter/ '{}' | jq -r '.data[].parameter | [.menu_name, .status] | @tsv'

# 登録した Movement・ロール紐付・代入値自動登録設定
ita /menu/movement_list_ansible_role/filter/ '{}' | jq -r '.data[].parameter | [.movement_id, .movement_name] | @tsv'
ita /menu/movement_role_link/filter/ '{}' | jq -r '.data[].parameter | [.movement, .role_package_name_role_name] | @tsv'
ita /menu/subst_value_auto_reg_setting_ansible_role/filter/ '{}' | jq '.data | length'   # 31 になる

# Movement の実行結果（新しい順）
ita /menu/execution_list_ansible_role/filter/ '{}' \
  | jq -r '.data | map(.parameter) | sort_by(.last_update_date_time) | reverse | .[:4][] | [.execution_no, .movement_name, .status] | @tsv'
```

---

## 5. 登録しなかったもの・API で失敗したもの

| 操作 | API | 結果 | 対応 |
|------|-----|------|------|
| 作業対象ホストの登録 | `target_host_ansible_role/maintenance/all/` | 499「対象のメニューに対するRegisterの操作の権限がありません」 | 登録していない。Exastro v2 では作業対象ホストを直接登録できないため、パラメータシート「ログ格納先サーバ」を追加して決めるようにした |
| Conductor の実行 | `/driver/conductor/execute/` | 404 | パスが間違っていた。ブラウザで実行した（[3.4](#34-conductor-の実行)） |

API で Conductor を実行する場合は、次の形です（2026-12-03 に dev1 で実行できることを確認済み。成功すると `data.conductor_instance_id` が返ります）。

```bash
ita /menu/conductor_class_edit/conductor/execute/ '{
  "conductor_class_name": "ログ採取",
  "operation_name": "ログ採取_動作確認",
  "schedule_date": ""
}'
```

パラメータシートの作成（`create/define/execute/`）と Conductor の作成にも API がありますが、本文の形式が複雑なため、今回はブラウザで作成しました。

## 6. 実行履歴

いずれもオペレーション「ログ採取_動作確認」、作業対象は exastro-sv です。

| 実行時刻（世代名） | Conductor インスタンス | 結果 | 備考 |
|-------------------|----------------------|------|------|
| 20261202_153334 | 9bec6457-eefb-4069-b482-b594a2fae579 | 01・02 完了 | 初回。元のディレクトリ構成のまま配置（旧仕様） |
| 20261202_153450 | 74a3eccb-e4bf-4909-b030-020b2332cb1d | 01・02 完了 | 前回分を zip 化 |
| 20261202_154123 | – | 完了 | 作業記録にない実行（画面から手動で実行したものと思われる） |
| 20261202_155155 | 82c8e726-a400-4780-8f28-84b8a83af443 | 01・02 完了 | 「ファイルだけ格納」に改修後 |
| 20261202_160111 | 2ae16fd6-1d76-4e04-8781-b2a98ed08662 | 01・02 完了 | zip 検証NG時の処理を追加した後 |
