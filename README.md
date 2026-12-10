# Thrash It 📸🔥

Een iPhone-app om elke dag even door je foto's te swipen.
**Links = weggooien, rechts = bewaren.** Sessies van 30, met een dagelijkse reeks (streak).

## Wat de app doet

- **Swipen**: elke kaart is een foto, screenshot, burst of video van max. 5 seconden.
  Tik op een foto om hem schermvullend te zien en in te zoomen.
- **Sessies van 30** (instelbaar: 10/20/30/50) met voortgangsbalk, en een 🔥-reeks + weekoverzicht.
  Een sessie telt mee voor je reeks als je hem helemaal afmaakt.
- **Ongedaan maken** (↩︎) tijdens de sessie: niets is definitief tot het einde.
- **Controle aan het eind**: je ziet een raster van alles wat weggaat. Eén tik redt een foto.
  Een mis-tik raakt dus maar één foto, en je selectie raakt nooit kwijt.
- **Veilig verwijderen**: alles gaat naar **Recent verwijderd** in de Foto's-app (de normale iOS-manier),
  30 dagen terug te zetten. iOS vraagt één keer per sessie om bevestiging.
  Annuleer je dat? Dan blijven de foto's in de wachtrij staan (zie de banner op het beginscherm).
- **Onthouden**: alles wat je bewaart komt nooit meer voorbij. Dit wordt onbeperkt bewaard,
  in een bestand dat ook in je iPhone-backup zit. Zet je een foto terug uit Recent verwijderd,
  dan onthoudt de app die ook als "bewaren".
- **Dagelijkse herinnering** (optioneel): een melding op een vast tijdstip, maar niet als je die dag al klaar bent.

### Bijna dezelfde foto's (series)

Foto's die binnen een paar seconden na elkaar zijn gemaakt (standaard 3 seconden, instelbaar 1–10)
komen als **één kaart** met een stapeltje erachter. Bursts werken net zo.

- **Swipe rechts of tik** → het scherm *Kies de beste*: blader groot door de foto's, knijp of dubbeltik
  om in te zoomen (scherpte checken), en zet bij elke foto *Bewaren* of *Weg*. De beste is al voorgeselecteerd
  (bij een burst de foto die de iPhone zelf koos, anders je favoriet of de eerste).
  Eén knop: "Bewaar 1, gooi 4 weg".
- **Swipe links** → de hele serie weg.

Screenshots en video's worden nooit samengevoegd.

## Op de iPhone zetten

Je hebt een **Mac met Xcode** nodig (gratis in de App Store).

1. Open `ThrashIt.xcodeproj` in Xcode.
2. Klik links op het project **ThrashIt** → target **ThrashIt** → tab **Signing & Capabilities**.
3. Kies bij **Team** je Apple ID (Xcode › Settings › Accounts om er een toe te voegen).
   Krijg je een fout over de bundle identifier? Verander `app.thrashit.photos` in iets unieks,
   bijvoorbeeld `nl.jouwnaam.thrashit`.
4. Sluit de iPhone aan met een kabel, kies hem bovenin als apparaat en druk op ▶︎ (Run).
5. Op de iPhone, de eerste keer:
   - **Instellingen › Privacy en beveiliging › Ontwikkelaarsmodus** aanzetten (iPhone herstart).
   - **Instellingen › Algemeen › VPN en apparaatbeheer** → je Apple ID → **Vertrouw**.
6. Open de app en kies **Volledige toegang** tot foto's.

**Let op:** met een gratis Apple ID werkt de app **7 dagen**, daarna moet je hem opnieuw installeren
via stap 4 (je keuzes en reeks blijven bewaard). Met een betaald Apple Developer-account (€99/jaar) werkt hij een jaar,
en kun je hem ook via TestFlight installeren zonder kabel.

## Techniek

- SwiftUI + PhotoKit, iOS 17+, geen externe libraries.
- `ThrashIt/Model`: sessielogica, groeperen van series, opslag van keuzes (`decisions.json` in Application Support).
- `ThrashIt/Services`: foto-bibliotheek, laden van beeld/video, herinneringen.
- `ThrashIt/Views`: alle schermen.
- GitHub Actions bouwt de app bij elke push op een Mac (`.github/workflows/ios-build.yml`).
