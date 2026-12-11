[English](README.md) | **日本語**

# CD Player

macOS でオーディオCDを再生する、メニューバーだけの小さなアプリです。

![CD Player](docs/screenshot.png)

## 機能

- **メニューバーだけで動きます。** Dock にもウィンドウにも出ません。操作はすべて、メニューバーの項目から開く小さなパネルで行います。
- **オーディオCDを自動で見つけます。** CDを入れると曲が並び、取り出すと待ち受けに戻ります。
- **メニューバーに時間を出します。** 再生中は `▶ 1:23`、一時停止中は `❚❚ 1:23`、止まっているときはディスクのアイコンだけを出します。
- **Liquid Glass のパネル**には、曲名、ディスク名、シークバー、前の曲・再生/一時停止・次の曲、音量、曲リスト、取り出しがあります。
- **キーボードのメディアキーを横取りします。** CDが入っているあいだは、⏯ ⏭ ⏮ でミュージックではなく CD Player を操作できます。CDがないときは、キーはいつもどおり Spotify やミュージックに届きます。
- **効果音**として、再生と一時停止のときに小さな2音の「ポロン」が鳴ります。
- **再生中（Now Playing）の表示**に対応しています。コントロールセンターに表示され、ヘッドホンのボタンでも操作できます。

### 操作

| やりたいこと | 操作 |
| --- | --- |
| パネルを開く | メニューバーの項目をクリック |
| メニューを開く | メニューバーの項目を右クリック（または control＋クリック） |
| 再生 / 一時停止 | 再生ボタン、スペース（パネルを開いているとき）、⏯ |
| 前の曲 / 次の曲 | ボタン、← / →（パネルを開いているとき）、⏮ / ⏭ |
| 曲を選んで再生 | 曲リスト（リストのアイコン）を開いて曲をクリック |
| 終了 | ⌘Q、または右クリックメニューの **Quit CD Player** |

右クリックメニューには、次の2つの切り替えがあります。

- **Sound Effects**：再生・一時停止の効果音のオン・オフです。
- **Capture Media Keys**：オン（最初の設定）にすると、CDが入っているあいだキーボードのメディアキーで CD Player を操作できます。CDを入れたまま Spotify などをキーで操作したいときはオフにします。

## 動作環境

- macOS 13 Ventura 以降。Liquid Glass の見た目になるのは macOS 26 以降で、それより前のバージョンではすりガラス風の表示になります。動作を確かめたのは、今のところ最新の macOS だけです。
- オーディオCDを読める光学ドライブ（内蔵、または Apple USB SuperDrive などの外付け）

## インストール

### ダウンロードする

CD Player は無料です。[Releases](https://github.com/nakagaw/cd-player/releases) から `CDPlayer-<バージョン>.zip` をダウンロードしてください。Apple シリコンと Intel のどちらの Mac でも動きます。

このアプリは Apple の公証（notarization）を受けていないので、初めて開くときに macOS に止められます。次の手順で開いてください。

1. ダウンロードした zip を展開して、**CDPlayer.app** をアプリケーションフォルダに移します。
2. アプリを開きます。「開発元を確認できません」という警告が出たら、**完了**を押します。
3. **システム設定 ＞ プライバシーとセキュリティ** を開き、下のほうにある CDPlayer についての表示で **このまま開く** を押します。
4. もう一度アプリを開いて、確認のダイアログで開くことを選びます。

この手順が必要なのは最初の1回だけです。ターミナルを使う場合は、手順2〜4の代わりに次のコマンドで隔離の印を外せます。

```bash
xattr -dr com.apple.quarantine /Applications/CDPlayer.app
```

新しいバージョンに入れ替えたときは、アクセシビリティの許可をもう一度出す必要があることがあります（次の節を参照）。

### アクセシビリティを許可する（メディアキーを使う場合）

⏯ ⏭ ⏮ のキーを、macOS がミュージックに渡す前に受け取るには、アクセシビリティの許可が必要です。

1. CDを入れます。初回は macOS が許可を求めます。
2. **システム設定 ＞ プライバシーとセキュリティ ＞ アクセシビリティ** で **CD Player** をオンにします。パネルに出る **Open** ボタンからも、この画面を開けます。
3. これで完了です。アプリの再起動は不要で、数秒で許可が反映されます。

CD Player が見るのはメディアキー（再生・次・前）のイベントだけで、ほかのキー入力は読みません。許可したくない場合は **Capture Media Keys** をオフにしてください。パネルでの操作と、コントロールセンターからの操作はそのまま使えます。

## ソースからビルドする

Swift 5.9 以降が必要です。Xcode か Command Line Tools（`xcode-select --install`）を入れてください。

```bash
git clone https://github.com/<your-name>/cd-player.git
cd cd-player
./build-app.sh
open build/CDPlayer.app
```

`build-app.sh` は、SwiftPM でリリースビルドを作り、`build/CDPlayer.app` にまとめます。あわせて `Assets/AppIcon.png` からアプリアイコン（`.icns`）を作り、Lucide のアイコンをアプリに入れます。

`Assets/AppIcon.png` は `scripts/make-icon.swift` で描いています。描き直すときは次を実行します。

```bash
swift scripts/make-icon.swift
```

### 署名

macOS は、アクセシビリティの許可をアプリの署名にひも付けて覚えています。ビルドのたびに署名が変わると、作り直すたびに許可をやり直すことになります。スクリプトは、次の順で署名に使う証明書を選びます。

1. 環境変数 `CODESIGN_IDENTITY` があれば、それを使う
2. キーチェーンにある最初の **Apple Development** か **Developer ID Application** の証明書
3. どちらもなければ、アドホック署名（`-`）

```bash
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./build-app.sh
```

### バンドル ID

バンドル ID は、macOS がアプリを見分けるための名前です。macOS はこの名前で、アプリの設定を保存したり、アクセシビリティなどの許可を覚えたりします。`build-app.sh` の先頭にある `BUNDLE_ID` で決めていて、初期値は `com.heyyo.cdplayer` です。フォークして自分でビルドする場合は、次のように変えられます。

```bash
BUNDLE_ID=io.github.your-name.cdplayer ./build-app.sh
```

バンドル ID を変えると、macOS は別のアプリとして扱います。アクセシビリティの許可も、もう一度必要です。

### 配布用の zip を作る

```bash
./scripts/make-release.sh
```

Apple シリコンと Intel の両方で動くアプリをアドホック署名で作り、`dist/CDPlayer-<バージョン>.zip` に書き出します。アドホック署名にしているのは、個人の証明書を配布物に入れないためです。この zip を GitHub のリリースに添付します。バージョンは `build-app.sh` の先頭で決めています。

## 仕組み

- **オーディオCDをファイルとして読む。** macOS はオーディオCDを `/Volumes/<ディスク名>/` にマウントし、各トラックを仮想の AIFF ファイル（`1 Audio Track.aiff` など）として見せます。隠しファイルの `.TOC.plist` もあります。CD Player はこのボリュームを見つけて、`AVAudioPlayer` でトラックを再生します。CDの出し入れは `NSWorkspace` のマウント通知で追いかけています。
- **メディアキー。** `CGEventTap` で、システム定義のメディアキーのイベントを見ています。CDが入っていて横取りがオンのときは、⏯ ⏭ ⏮ を CD Player で処理してイベントを捨てます。こうすると、macOS がミュージックを起動しません。それ以外のときは、イベントをそのまま通します。
- **再生中の表示。** `MPNowPlayingInfoCenter` と `MPRemoteCommandCenter` で今の曲を知らせ、コントロールセンターやヘッドホンからの操作を受け付けます。
- **メニューバーの表示。** `▶ 1:23` はアイコンと数字を1枚のテンプレート画像として描いています。そのため、アイコンと数字の位置がそろい、ライトとダークのどちらのメニューバーにもなじみます。
- **効果音。** 「ポロン」はコードで合成し、CDとは別の `AVAudioEngine` で鳴らします。そのため、CDの再生を止めることはありません。

### ファイル構成

```
Sources/CDPlayer/
  CDPlayerApp.swift          起動処理と AppDelegate
  CDPlayerModel.swift        CDの検出と再生
  StatusBarController.swift  メニューバーの項目、パネル（ポップオーバー）、右クリックメニュー
  MenuBarView.swift          パネルの画面（SwiftUI）
  MenuBarLabelImage.swift    メニューバーの「▶ 1:23」の画像
  MediaKeyTap.swift          メディアキーの横取り（CGEventTap）
  NowPlaying.swift           再生中の情報とリモートコマンド
  SoundEffects.swift         再生・一時停止の効果音の合成
  Lucide.swift               Lucide アイコンの読み込みとガラスの部品
Assets/
  AppIcon.png                アプリアイコン（scripts/make-icon.swift で生成）
  Icons/                     Lucide の SVG アイコンとライセンス
scripts/
  make-icon.swift            アプリアイコンを描くスクリプト
  make-release.sh            配布用の zip を作るスクリプト
build-app.sh                 ビルドとパッケージのスクリプト
```

## クレジット

- アイコン：[Lucide](https://lucide.dev)（ISC License）。`Assets/Icons/LICENSE-lucide.txt` を参照してください。
- アプリアイコン：オリジナルです。`scripts/make-icon.swift` がコードで描いています。

## ライセンス

[MIT](LICENSE)
