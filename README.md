# Roblox Furigana

Robloxの会話やボタンで、漢字の上に小さく読みを表示するLuauモジュールです。
「生（なま）」と「生（せい）」のように、書き手が文脈に合わせて読みを指定できます。

## まず試す

Demo.rbxlx を Roblox Studio で開き、プレイを押します。空の検証用ワールドで画面表示だけを試す構成です。

## 手動でセットアップする

1. Roblox Studio の空のベースプレートで、ReplicatedStorage に ModuleScript を作成します。名前を Furigana にして、内容を Furigana.luau で置き換えます。
2. StarterPlayer → StarterPlayerScripts に LocalScript を作成し、Demo.client.luau を貼り付けます。
3. プレイを開始します。中央のカードをタップすると、２種類の注釈付き文章と、ふりがななしの文章が順番に表示されます。

## 手持ちの画面に組み込む

TextLabel または TextButton の子に LocalScript を置く例です。

~~~luau
local ruby = require(game:GetService("ReplicatedStorage"):WaitForChild("Furigana"))
local label = script.Parent
label.RichText = false
label.Text = "明日（あした）は晴（は）れ"
ruby.bind(label, true, false)
~~~

一度登録するとテキストや画面サイズの変更に追従します。第２引数で折り返しを有効にします。第３引数は狭い表示向けの compact 指定です。
漢字の直後に全角か半角の括弧でひらがなを書きます。連続する漢字はひとまとまりです。自動で読みを推測する機能はありません。
ReadingRuby という子要素名と MaxVisibleGraphemes はモジュールが使用します。固定サイズのラベルで上下に余裕を設けてください。RichText、文字送りとの併用は対象外です。

## 検証

Luau CLI で luau tests.luau を実行すると、括弧、改行、絵文字、読みなしの場合を確認できます。画面描画は別途 Studio のプレイで確認してください。縦横の画面で、ルビの重なり、改行、タップ後の表示、通常文に戻ったときの残像を確認します。
不具合の報告には、個人情報を除いた例文と、画面サイズ・文字サイズ・再現手順を添えてください。

## English

A standalone Luau module for Japanese reading guides above kanji in Roblox UI.
Place Furigana.luau in ReplicatedStorage as a ModuleScript named Furigana.
Run Demo.client.luau as a LocalScript in StarterPlayerScripts. Tap the card to cycle through samples.
Use explicit hiragana readings in parentheses after kanji. Disable RichText. Run luau tests.luau for parser checks.


## License / ライセンス

[MIT](LICENSE) © 2026 magicpalm1985-art
