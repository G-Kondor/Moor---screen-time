# Moor – Screen Time

<img src="docs/screenshots/9-splash.png" width="200" align="right">

**Kevesebb görgetés. Több önfegyelem.** Natív iOS app, amely napi időkeretet szab a közösségi appoknak, és be is tartatja. SwiftUI, iOS 26+, teljesen fekete-fehér.

| Ma | Zárva | Várakozás | Szabályok | Zárt órák |
|---|---|---|---|---|
| ![](docs/screenshots/2-ma.png) | ![](docs/screenshots/3-zarva.png) | ![](docs/screenshots/5-varakozas.png) | ![](docs/screenshots/6-szabalyok.png) | ![](docs/screenshots/7-zart-orak.png) |

A képek a szimulátorban, mintaadatokkal készültek.

## Szabályok

- **Napi keret** az összes kiválasztott appra együtt, és ha kell, apponként külön. Egy app kerete nem lehet nagyobb a teljesnél.
- **Applista kapcsolókkal**: az EU-ban, iOS 26.4-től a telefonon lévő közösségi appok, máshol a legismertebb öt, amelyeket egyszer ki kell pipálni az Apple választójában.
- **Fokozatos terv** (választható): a napi keret minden nap szűkül, amíg el nem éri a célt. A javaslat 2,5 óráról 30 perc, 30 nap alatt, napi egy tanáccsal.
- **Zárt órák** reggel és este: a kiválasztott appok ilyenkor meg sem nyílnak. Az iMessage mindig nyitva marad.
- **Feloldás** csak kérésre, 1 óra múlva, 30 percre. Mindkét szám a kódban van rögzítve: [`Strictness`](Shared/Rules.swift).
- **Lazítani** (több idő, kevesebb app, rövidebb zárt órák) szintén csak 1 óra múlva lehet. Szigorítani azonnal.
- Az óra átállítása nem segít: a Moor bekapcsolva tartja az automatikus időt.

## Amit az iOS nem enged lezárni

- A Beállítások > Képernyőidő alatt a Moor hozzáférése visszavonható. Saját magát felügyelő felnőttnél ezt egy app nem tudja letiltani.
- A Moor csak az appokat zárja, a Safariban megnyitott weboldalakat nem.

## Felépítés

| Mappa | Szerep |
|---|---|
| `Shared` | Szabálymotor, közös tárolás, zárolás és időzítés |
| `Moor` | Az app felülete |
| `MoorMonitor` | Háttérben fut az időkeretek és zárt órák határán |
| `MoorShield`, `MoorShieldAction` | A zárolt app helyén látható képernyő és a gombjai |
| `MoorReport` | A mai használat; ezt az Apple csak ennek a bővítménynek mutatja meg |
| `MoorTests` | A szabálymotor tesztjei |

Új fájlokat az Xcode magától felvesz. A projektfájlt a `Tools/make_project.py` állítja elő; csak új targethez kell.

## App Store

Az `AppStore` mappában van az adatlap szövege angolul és magyarul, a képek, az ellenőröknek szóló jegyzet és a Family Controls kérelem szövege. A képeket a `Tools/make_screens.sh` készíti el. Az [adatvédelmi tájékoztató](docs/privacy.md) és a [segítség](docs/support.md) oldalra az app is hivatkozik.

## Nyelv és logók

Az app a telefon nyelvét követi: angol az alap, magyar fordítással (`Shared/Localizable.xcstrings`).

A kiválasztott appok valódi ikonját az iOS rajzolja ki, a Moor szürkeárnyalatossá teszi. Az üres képernyő és a mintaadatok logói a [Simple Icons](https://simpleicons.org) készletből valók (CC0); a márkajelek a tulajdonosaiké.

## Futtatás

Nyisd meg a `Moor.xcodeproj` fájlt, válaszd ki az iPhone-t, és Run. Wi-Fin át is megy, ha a telefon már párosítva van.

Mintaadatok a szimulátorban: `-demo open`, `locked`, `waiting`, `rules`, `plan`, `hours`, `apps`, `classic`, `report`, `empty`, `splash` vagy `welcome` indítási argumentum.

TestFlighthoz és App Store-hoz az Apple külön jóváhagyása kell: Family Controls (Distribution), az app és mind a négy bővítmény azonosítójára.
