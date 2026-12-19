# Store listing

The texts for App Store Connect and the Google Play Console, word for word from the store-presence spec's Copy. `dart run tool/check_listing.dart` checks every limit; run it after any change.

**App name** (both stores): Parkour Rush

**Subtitle** (iOS, 30 at most): Climb high, dodge flower pots

**Promotional text** (iOS, 170 at most):
Leap between three columns of windows, dodge flower pots and pigeons, and climb from the street to the stars. Short climbs, one thumb, and a new best always in reach.

**Keywords** (iOS, 100 at most, no spaces after commas, words from the name and subtitle left out because Apple already indexes them):
endless,runner,arcade,climber,tower,building,jump,swipe,casual,offline,one thumb,pigeon,skyscraper

**Short description** (Google Play, 80 at most):
Leap from window to window, dodge falling pots and climb an endless building.

**Description** (both stores, 4,000 at most):

```
Climb an endless building, one swipe at a time.

Parkour Rush is a quick, one-thumb arcade climber. Three columns of windows, one brave climber and a whole city in the way. Swipe left or right to leap across, swipe up to jump over bare wall, swipe down to duck under pigeons. How high can you go?

DODGE THE CITY
• Shutters swing open, air conditioners stick out and balconies block your way
• Neighbours drop flower pots, and pigeons fly right at your head
• Every hazard warns you first, so you always get a fair chance

CLIMB HIGHER
• Rise from the street through Downtown, Skyline, Sunset Heights and Night Tower, all the way to the Stratosphere
• Dodge at the last moment for close calls, and chain them into a combo for bonus coins
• Grab a helmet, a coin magnet or a rocket that blasts you up the wall
• Fell? A Second Wind can put you back on the wall

MAKE IT YOURS
• Spend coins on upgrades that make power-ups last longer
• Unlock climbers, from the Window Washer to the Astronaut
• Three missions at a time to rank up, and a daily reward that grows all week

PLAY YOUR WAY
• Short climbs, made for the bus stop or a coffee break
• Plays offline
• Compare your best on the world leaderboard
• Optional Supporter Pack: free bonuses, 2,000 coins and the Gold Climber

Free to play. Tap CLIMB and see how high you get.
```

While rewarded videos are off (`AdsConfig.enabled = false`), the description has no ads line. When they are turned on, put these two bullets back in place of the Supporter Pack bullet:

```
• No forced ads: videos only play when you choose a bonus
• Optional Supporter Pack: no videos, 2,000 coins and the Gold Climber
```

**What's new** (version 1.0.0, both stores):
The first climb! Three columns of windows, six zones, climbers to unlock and a daily reward. See you at the top.

**Category:** Games › Arcade (iOS primary category Games, subcategory Arcade; Google Play category Arcade).

## Age rating answers

Not part of the spec's Copy: the answers that follow from what the game contains, for the App Store age rating and the Google Play (IARC) questionnaire. Expected result: 4+ on iOS, PEGI 3 / Everyone on Google Play.

| Question | Answer |
|:--|:--|
| Violence (cartoon, fantasy, realistic) | None: the climber slips and falls off the wall, with no injury shown |
| Fear, horror, mature or suggestive themes | None |
| Sexual content, nudity, profanity, crude humour | None |
| Alcohol, tobacco, drugs | None |
| Simulated gambling, real gambling, contests | None (the daily reward is a fixed calendar, no random prizes) |
| Medical or treatment information | None |
| Unrestricted web access | No (the only link opens the privacy policy in the browser) |
| User-generated content, chat, sharing with other players | No (the world leaderboard shows Game Center / Play Games names, managed by those services) |
| Shares the user's location | No |
| Ads | No while rewarded videos are off (`AdsConfig.enabled = false`); once they are on: Yes, optional rewarded videos (Google AdMob) |
| In-app purchases | Yes: one optional non-consumable, the Supporter Pack |
| Made for kids / Families programme | No: the target audience is general (13+ for the ads' audience settings); the game content itself is suitable for all ages |
| Digital purchases of random items (loot boxes) | No |
