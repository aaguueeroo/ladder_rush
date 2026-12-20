# Store listing

The texts for App Store Connect and the Google Play Console, word for word from the store-presence spec's Copy. `dart run tool/check_listing.dart` checks every limit; run it after any change.

**App name** (both stores): Parkour Rush

**Subtitle** (iOS, 30 at most): Climb high, dodge flower pots

**Promotional text** (iOS, 170 at most):
Climb from a Corner House to the Sky Palace, one swipe at a time. Level up your skills, reach every roof, unlock new gear, then climb again in a new season.

**Keywords** (iOS, 100 at most, no spaces after commas, words from the name and subtitle left out because Apple already indexes them):
endless,runner,arcade,climber,tower,skyscraper,building,jump,swipe,casual,offline,upgrade,rocket

**Short description** (Google Play, 80 at most):
Leap from window to window, dodge falling pots and climb to every roof.

**Description** (both stores, 4,000 at most):

```
Climb a whole city, one swipe at a time.

Parkour Rush is a quick, one-thumb arcade climber. Three columns of windows, one brave climber and a roof to reach. Swipe left or right to leap across, swipe up to jump a gap, swipe down to duck under pigeons. How high can you go?

FIVE BUILDINGS, ONE ROOF AT A TIME
• Start on a little Corner House and work your way up to the Sky Palace
• Each building brings something new: pigeons, a window washer's cradle, gusts of wind, neon signs, power lines
• Reach the roof to clear a building and open the next one

LEVEL UP AS YOU GO
• Spend your coins on four skills: Stamina to keep your grip, Strength to jump longer gaps, Agility to dodge pigeons, Income to earn more coins
• Fall, level up, climb higher
• Skills start again on every new building, so each one is a fresh challenge

NEW STAGES, NEW SEASONS
• Clear the Sky Palace to clear the stage, then climb the city again in autumn, winter and on a rainy night
• Taller buildings and faster climbs, stage after stage, and the stages never run out
• Clear stages to unlock gear that's yours for good: the Rocket, the Spare helmet and the Glider

DODGE THE CITY
• Shutters swing open, air conditioners stick out and balconies block your way
• Neighbours drop flower pots, and pigeons fly right at your head
• Every hazard warns you first, so you always get a fair chance
• Dodge at the last moment for close calls, and chain them into a combo for bonus coins
• Fell? A Second Wind can put you back on the wall

MAKE IT YOURS
• Unlock climbers, from the Window Washer to the Astronaut
• Three missions at a time to rank up, and a daily reward that grows all week
• A new Weekly Climb every week: one endless building, the same for everyone

PLAY YOUR WAY
• Short climbs, made for the bus stop or a coffee break
• Plays offline
• Compare your Weekly Climb with the world on the leaderboard
• Optional Supporter Pack: free bonuses, 2,000 coins and the Gold Climber

Free to play. Tap CLIMB and see how high you get.
```

While rewarded videos are off (`AdsConfig.enabled = false`), the description has no ads line. When they are turned on, put these two bullets back in place of the Supporter Pack bullet:

```
• No forced ads: videos only play when you choose a bonus
• Optional Supporter Pack: no videos, 2,000 coins and the Gold Climber
```

**What's new** (version 1.0.0, both stores):
The first climb! Five buildings from a Corner House to the Sky Palace, endless stages in four seasons, climbers to unlock and a daily reward. See you at the top.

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
