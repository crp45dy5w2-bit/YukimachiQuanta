<p align="center"><img src="docs/icon.png" width="128" alt="Yukimachi quanta. のアイコン"></p>

<h1 align="center">Yukimachi quanta.</h1>

<p align="center">真空の海にエネルギーを注いで、素粒子が生まれるところを見るシミュレーター（macOS 14 以降）</p>

## できること

- **注ぐ**：海を長押しすると、エネルギーがたまる（0.9 秒で 10 倍）。はなすと、その量でつくれる粒が、確率で出てくる。押すだけなら、つまみのエネルギーで注ぐ
- **過程を見る**：対生成、クォークのひもとジェット、崩壊、対消滅。時間は ×¼ にできる
- **山をさがす**：くりかえすと、エネルギーごとの「粒になった割合」に、ρ・φ・J/ψ・Υ・Z の山が見えてくる
- **エネルギーのゆくえ**：注いだぶんが、重さ・動き・光・ひもに、どう分かれているか
- **図鑑** 36 種、目あて 15、磁場、写真の撮影、海だけの全画面、昼と夜

キー：return 注ぐ、R くりかえす、S さぐる、M 磁場、N 名札、↑↓ エネルギーの微調整、←→ 時間、P 撮影、B 図鑑、F 全画面

## ほんとうのところと、見やすくしているところ

- お手本は、電子と陽電子の衝突実験。粒の重さ・電気・おもなこわれかたは、知られている値をもとにした、おおよそのもの（資料との照合はしていない）。エネルギー・運動量・電気・陽子の仲間の数・電子などの仲間の数は、どの反応でも保存する。磁場は、運動量の向きだけを変える
- 起こりやすさは、ならしてある。細い山は太く、高い山は低く。ヒッグス粒子は、ほんとうよりずっと出やすい
- 寿命は、順番だけをのこして、目で追える長さにしている。動きは平面
- 真空の泡（粒と反対の粒が、ちらっと出て消える点）は、計算の中の見かたを絵にしたもの。じっさいに見えるわけではない
- 勉強や研究の数値には使わないこと

## ビルド

Xcode で `YukimachiQuanta.xcodeproj` を開いて実行する。配布用の zip は `./Tools/package_free.sh` でつくる。`-demo 0`（まっさら）か `-demo 1`（見本）をつけて開くと、記録は読み書きしない。

姉妹アプリ：[Yukimachi](https://github.com/crp45dy5w2-bit/Yukimachi)（書く）、[Yukimachi Bunko](https://github.com/crp45dy5w2-bit/YukimachiBunko)（読む）、[Yukimachi Timer](https://github.com/crp45dy5w2-bit/YukimachiTimer)（はかる）、[Yukimachi Monitor](https://github.com/crp45dy5w2-bit/YukimachiMonitor)（見る）、[Yukimachi Chord](https://github.com/crp45dy5w2-bit/YukimachiChord)（弾く）、[Yukimachi Tantei](https://github.com/crp45dy5w2-bit/YukimachiTantei)（さがす）、[Yukimachi Kissa](https://github.com/crp45dy5w2-bit/YukimachiKissa)（話す）、[Yukimachi Kamenoko](https://github.com/crp45dy5w2-bit/YukimachiKamenoko)（眺める）、[Yukimachi Yozora](https://github.com/crp45dy5w2-bit/YukimachiYozora)（見上げる）、[Yukimachi micro.](https://github.com/crp45dy5w2-bit/YukimachiMicro)（のぞく）、[Yukimachi cosmos.](https://github.com/crp45dy5w2-bit/YukimachiCosmos)（見届ける）、[Yukimachi atom.](https://github.com/crp45dy5w2-bit/YukimachiAtom)（くっつける）、[Yukimachi Law](https://github.com/crp45dy5w2-bit/YukimachiLaw)（引く）

## ライセンス

MIT License

---

<p align="center"><sub>POWERED BY CLAUDE CODE</sub></p>
