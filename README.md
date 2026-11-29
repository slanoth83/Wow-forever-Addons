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

## Huomioita

- Addonit on tehty WoW Foreverin clientille, eikä niitä ole testattu muilla versioilla.
- Hinnat tulevat omista AH-skannauksistasi; Merchant's Favor -määrät perustuvat pelaajien raportteihin.
- Palaute ja bugit: GitHubin **Issues**-välilehti.
