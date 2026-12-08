# Hinnahoiatus – iPhone'i rakendus

Rakendus näitab Nord Pooli börsihinda (andmed tulevad Eleringist) ja saadab teavituse, kui hind läheb üle sinu valitud piiri.

## Mida rakendus teeb

- **Praegune hind** suure värvilise kaardina: roheline on odav, oranž keskmine ja punane üle piiri.
- **Graafik** tänase ja homse päeva kohta, kus on näha ka hoiatuse piir ja praegune hetk.
- **Kallid ajad**: järjestikused kallid perioodid liidetakse üheks vahemikuks.
- **Odavaim aeg**: odavaim 1–4 h aken, näiteks pesumasina, sauna või auto laadimise jaoks.
- **Hoiatused**: teavitus tuleb hinna tõusmise hetkel või 15 min, 30 min või 1 h enne seda.
  Päev-ette hinnad on ette teada, seega pannakse teavitused iPhone'is kirja kohe ja need tulevad
  õigel ajal ka siis, kui rakendus on kinni.
- **Homsete hindade kokkuvõte**: pärastlõunal, kui homsed hinnad avaldatakse.
- **Seaded**: hoiatuse piir (s/kWh), käibemaks 24% sees või mitte, müüja marginaal ja piirkond (EE, LV, LT, FI).

## Paigaldamine oma iPhone'i

Vaja on Maci, millel on **Xcode 16 või uuem** (tasuta App Store'ist), ja iPhone'i, millel on iOS 17 või uuem.

1. Paki zip lahti ja ava fail `HinnaHoiatus.xcodeproj`.
2. Vali vasakult projekt **HinnaHoiatus**, seejärel target **HinnaHoiatus** ja vahekaart **Signing & Capabilities**.
3. Vali **Team** alt oma Apple ID. Kui seda pole, vali *Add an Account…* ja logi sisse. Tasuta Apple ID sobib.
4. Kui Xcode ütleb, et bundle identifier on juba kasutusel, muuda väljal **Bundle Identifier**
   väärtus unikaalseks, näiteks `ee.sinunimi.hinnahoiatus`.
5. Ühenda iPhone kaabliga, vali see Xcode'i ülaribalt seadmeks ja vajuta ▶︎ (Run).
6. Esimesel korral küsib iPhone luba:
   - lülita sisse **Seaded → Privaatsus ja turvalisus → Arendaja režiim** (Developer Mode) ja taaskäivita telefon;
   - usalda arendajat: **Seaded → Üldine → VPN ja seadmehaldus →** sinu Apple ID → *Usalda*.
7. Ava rakendus, vajuta „Lülita hoiatused sisse" ja luba teavitused.

> **Tasuta Apple ID puhul** aegub rakendus 7 päeva pärast. Siis ühenda telefon uuesti ja vajuta Xcode'is ▶︎.
> Tasulise Apple Developer konto (99 $/a) puhul kehtib rakendus aasta ja selle saab TestFlighti kaudu ka teistele jagada.

## Paigaldamine Windowsi arvutiga

Rakenduse saab ehitada ainult macOS-is, seega teeb seda GitHubi pilve-Mac. Windowsis allkirjastab Sideloadly rakenduse sinu Apple ID-ga ja paneb selle telefoni.

1. Loo konto aadressil github.com ja tee uus repositoorium (**New repository**), näiteks `hinnahoiatus`.
2. Vali **uploading an existing file** ja lohista sinna **kõik selle kausta sisu**, ka kaust `.github`. Seejärel vajuta **Commit changes**.
3. Ava vahekaart **Actions** ja vali vasakult **Ehita IPA**. Kui ehitus juba ei käi, vajuta **Run workflow**. See võtab umbes 5 minutit.
4. Ava lõpetatud ehitus ja laadi alt **Artifacts** jaotisest alla `HinnaHoiatus-ipa`. Paki zip lahti, seest tuleb `HinnaHoiatus.ipa`.
5. Paigalda Windowsi:
   - **iTunes Apple'i lehelt** (apple.com/itunes), mitte Microsoft Store'ist;
   - **Sideloadly** (sideloadly.io).
6. Ühenda iPhone kaabliga ja vajuta telefonis *Usalda*. Lohista `HinnaHoiatus.ipa` Sideloadlysse, sisesta oma Apple ID ja vajuta **Start**.
7. Lülita iPhone'is sisse **Seaded → Privaatsus ja turvalisus → Arendaja režiim** ja taaskäivita telefon.
   Seejärel ava **Seaded → Üldine → VPN ja seadmehaldus →** sinu Apple ID → *Usalda*.

Tasuta Apple ID puhul tuleb seda iga 7 päeva järel korrata: ühenda telefon ja vajuta Sideloadlys uuesti **Start**.
Teise võimalusena saab Sideloadlys sisse lülitada automaatse uuendamise, mis töötab siis, kui arvuti ja telefon on samas Wi-Fi võrgus.

## Kuidas see töötab

| Fail | Sisu |
|---|---|
| `PriceService.swift` | Laeb hinnad: `https://dashboard.elering.ee/api/nps/price` (EUR/MWh, ilma km-ta). Saab hakkama nii 15-minutiliste kui ka tunnihindadega. |
| `PriceAnalysis.swift` | Kallid plokid, odavaim aken ja vormindus. |
| `Notifier.swift` | Kohalikud teavitused ja homse päeva kokkuvõte. |
| `BackgroundRefresh.swift` | Taustal uuendamine umbes kell 14:15, kui homsed hinnad on tavaliselt avaldatud. |
| `PriceStore.swift` | Rakenduse olek ja vahemälu. |
| `ContentView.swift`, `PriceChartCard.swift`, `SettingsView.swift` | Kasutajaliides. |

**Hinna arvutus:** `(börsihind / 10 + marginaal) × 1,24`, kui käibemaks on sees. Tulemus on s/kWh.
Võrgutasu ja elektriaktsiisi ei arvestata, sest need ei sõltu kellaajast nii nagu börsihind.

### Teadaolevad piirangud

- Taustal uuendamise aja otsustab iOS. Kui rakendust pole mitu päeva avatud või aku säästurežiim on sees,
  võib homsete hindade laadimine hilineda. Rakenduse avamine laeb hinnad alati kohe ja paneb hoiatused uuesti kirja.
- Taustatööd saab Xcode'is testida nii: peata rakendus debuggeris ja käivita
  ```
  e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"ee.hinnahoiatus.refresh"]
  ```

## Edasiarenduse ideed

- Avakuva ja lukustuskuva vidin (WidgetKit) praeguse hinna ja tänase graafikuga.
- Suhteline piir, näiteks hoiatus, kui hind on 50% üle päeva keskmise.
- Võrgupaketi (päeva- ja öötariifi) lisamine, et näha kogu kWh hinda.
