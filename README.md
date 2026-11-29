# WoW Forever addons – Slanoth83

Kauppa- ja hinta-addoneita **World of Warcraft: Foreveriin** (client 1.60, interface 16001).

## Asennus

1. Lataa addonit: **Code → Download ZIP**.
2. Pura zip.
3. Kopioi haluamasi addonikansiot (esim. `WritPrice`, `WaylaidCrates` …) kansioon
   `World of Warcraft\_forever_\Interface\AddOns\`
   Kansion nimen pitää olla sama kuin sen sisällä olevan `.toc`-tiedoston nimi.
4. Käynnistä peli uudelleen ja tarkista hahmovalikon **AddOns**-listasta, että addonit ovat päällä.

Jokaisessa addonissa on `?`-nappi tai komento, joka näyttää ohjeet.

## Addonit

| Addon | Mitä tekee | Komento |
|---|---|---|
| **WritPrice** | Skannaa AH:sta kaikki Craftsman's Writit ja näyttää, mikä tilaus on halvin tehdä (writ + tavara tai materiaalit). Toimituspaikka, manner, lento­matka, pudotuslaatikko omalle writille, myy vai pidä -vertailu, tilaustavaroiden merkintä ja hohto repussa. | `/writ` |
| **WaylaidCrates** | Mikä Waylaid Crate antaa Merchant's Favorin halvimmalla. Kaikki täyttövaihtoehdot, itse valmistaminen, pudotuslaatikko ja myy vai pidä -vertailu. | `/crate` |
| **MarketHistory** | Tallentaa WritPricen ja WaylaidCratesin skannaamat hinnat pysyvästi. Tooltipissa markkinahinta ja ero 3 / 7 / 30 päivän keskiarvoon, historiaikkuna ja hintagraafi (Graph-nappi AH:n vieressä). | `/mh` |
| **HerbPrice** | Pieni ikkuna, jossa yrttien ja malmien AH-hinnat kalleimmasta halvimpaan. Kuvake vaihtaa yrtit / malmit, näkymät: kaikki, tämän alueen, top 5 ja top 10. Oma AH-skannaus tai Auctionatorin hinnat. | `/hp` |

WritPrice, WaylaidCrates ja MarketHistory toimivat parhaiten yhdessä, mutta jokainen addon toimii myös yksin.

## Kuvat ja käyttö

### WritPrice – halvimmat Craftsman's Writ -tilaukset

![WritPrice](images/writprice.png)

1. Avaa ammatti-ikkunasi kerran, niin addon oppii writtien materiaalit.
2. Avaa Auction House ja paina **Scan AH** (tai Writs-nappi AH:n vieressä).
3. Välilehdet Journeyman / Expert / Artisan. **Total** = writ + halvempi tapa (osta tavara tai sen materiaalit). Vihreä rivi = halvin tilaus. **Turn-in zone** ja **Flight** kertovat, minne writ viedään ja kuinka kaukana lähin lentomestari on.
4. **Pudotuslaatikko** (alhaalla): raahaa writ repusta laatikkoon → tilaustavaran ja materiaalien hinnat, toimituspaikka, manner ja **myy vai pidä** -vertailu (AH:n 5 % + deposit huomioitu, ehdotus vasta 10 hopean säästöstä).
5. Repussa writin tilaustavarat saavat käärö-merkin, ja omien writtiesi tavarat hohtavat vaaleansinisenä.
6. Rivin klikkaus hakee writin (vasen) tai tavaran (oikea) AH:sta. `?`-nappi avaa koko ohjeen.

### WaylaidCrates – halvin Merchant's Favor

![WaylaidCrates](images/waylaidcrates.png)

1. Avaa Auction House, valitse välilehti ja paina **Scan AH** (All = kaikki laatikot).
2. **Per favor** = halvin täyttö / favor, kun laatikko on jo sinulla. **+crate / favor** = myös laatikon ostaminen AH:sta. Vihreä rivi = halvin favor, jota hahmosi voi käyttää.
3. Favorin väri kertoo laatikon laadun (valkoinen 5/10/15, vihreä 10/20/30). **(craft)** = itse valmistaminen on halvempaa (avaa ammatti-ikkunat kerran).
4. **Pudotuslaatikko**: raahaa laatikko repusta → kaikki täyttövaihtoehdot hintoineen ja myy vai pidä -vertailu.
5. **Mine** näyttää vain repussasi olevat laatikot.

### MarketHistory – hintahistoria, tooltip ja graafi

Tallentaa WritPricen ja WaylaidCratesin skannaamat hinnat pysyvästi omaan tiedostoonsa.
- Tavaroiden tooltipissa markkinahinta ja ero 3 / 7 / 30 päivän keskiarvoon (punainen + = kalliimpi kuin yleensä, vihreä − = halvempi).
- **Graph**-nappi AH:n vieressä piirtää valitun tavaran hintakäyrän (raahaa tavara graafiin tai shift-klikkaa sitä).
- `/mh` avaa historiaikkunan, kolikkokuvake minimapissa.

### HerbPrice – yrttien ja malmien hinnat

<img src="images/herbprice.png" alt="HerbPrice" align="right" height="420">

- Kapea ikkuna: yrtit kalleimmasta halvimpaan, hiiri rivin päällä näyttää nimen, hinnan lähteen ja missä yrtti kasvaa.
- Vasemman yläkulman kuvake vaihtaa **yrtit / malmit**.
- Näkymänappi: **All → This zone → Top 5 → Top 10** (oikea klikkaus takaisin).
- Hinnat: oma AH-skannaus (skannausnappi näkyy AH:n ollessa auki) tai Auctionatorin viimeisin skannaus.
- Rivin klikkaus hakee yrtin AH:sta.

<br clear="right">

## Huomioita

- Addonit on tehty WoW Foreverin clientille, eikä niitä ole testattu muilla versioilla.
- Hinnat tulevat omista AH-skannauksistasi; Merchant's Favor -määrät perustuvat pelaajien raportteihin.
- Palaute ja bugit: GitHubin **Issues**-välilehti.
