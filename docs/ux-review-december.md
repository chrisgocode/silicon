# SILICON · UI and UX review · 29 December 2026

Six independent reviewers looked at 57 pictures, two screen recordings and the code: Apple defaults, stability and motion, wrapping and alignment, words, play and feel, composition and readability. Their 84 findings overlap. This is the merged list after checking each one against code or picture. The reviewed version is commit `4100d56`. All findings were approved and are changed on the branch `feature/return-modal`, see the [review of the result](pixel-panels-review.md). The list keeps the state before that change.

Marks: **P** seen in a picture, **C** confirmed in the code, **U** likely but not seen. The number in brackets says how many of the six reviewers found it.

## A. Apple defaults

1. Six white Apple switches: auto orders, preferences, player card. P (2)
2. Part and design details open as Apple's rounded sheet, the only page that does. P (3)
3. Apple's spinner in saves, over the portrait and on the sign-in row. P (1)
4. Research plan and Machine log use Apple's list look. P (1)
5. Apple's round scroll bar in Build and on long pages. P (1)
6. Pressed buttons fade the way Apple's do. The tab highlight lags about 0.3 s behind its page. P (2)
7. The name field has no style of its own when focused. The launch screen is Xcode's generated one, so it probably flashes black before violet. The measure page (test builds only) has Apple's bar. C, launch U (1)

## B. Pages that are not settled

8. Profile and Saves & account: the game disappears, the screen is empty for about a quarter of a second, then the page slides up. P (2)
9. Pages open in four different ways: slide, sheet, instant cut, replaced contents. The game's Reduce Motion setting does not reach the slides. P/C (2)
10. Lab: opening a project closes the one above it, so the tapped row jumps. At the last row Start opens behind the tab bar. C (2)
11. Skills: after the first skill, "Rearrange" appears and pushes the detail card down 44 points, partly behind the tab bar. P (3)
12. Saves & account: buttons change places when the sign-in state changes. "Delete account" ends up where "Erase" was. P (1)
13. Recoverable saves shows three different contents within a moment. The first one, "No cloud copies", is untrue. P/C (1)
14. Sign out, delete, erase and restore replace the whole page with a question, while other questions use the game's own dialog. P (3)
15. "Review saves" and "Retry save" push the counters aside. The return clock pushes the Operations total. P (1)
16. The room changes scale when Build opens. P (1)
17. The return window slides up together with its dark background. C (1)
18. The Lab button on Machine can wrap to two lines with a long project, which resizes the picture. C (2)

## C. Wrapping and alignment

19. Build tiles: a name with two lines ("Voltage regulators") pushes its rows out of line with the tile beside it. On a small iPhone this affects six names. P/C (1)
20. The "Not saved" box cuts through the stage name and the goal. P (1)
21. Button widths are ragged on account, edit, confirm and return pages. P (2)
22. Every group of pages has a different margin, from 12 to 32 pixels. P (1)
23. "Choose one" is not centred over its two skills. Labels on Choose profile float between the cards. P (1)
24. Small iPhone (375 × 667): the skill board needs 9 points more than there is, so players would get a plain list. U, calculated (1)
25. Largest accessibility text: "Parallelis/m" breaks inside the word, the three counters have different sizes, tab symbols are cut off. P (2)
26. Long machine messages shrink to fit. C (1)

## D. Words

27. "160Oc" reads as "1600c", because O and 0 look alike in the font. A gap before every unit is needed. P (1)
28. Design details say everything twice and show "7500000000000 Operations per second", which is the whole machine's rate. P (4)
29. Stage page: seven names, a 30-digit number and the goal repeated from the screen before. P (3)
30. Review saves: "Keep In the cloud, from iPhone", "Proposed", "Adjusted", "unconfirmed". P (4)
31. One thing has several names: OPS/S, Ops/s, "a second" and "Operations per second"; Overclock and boost; save, machine, copy and archive. C (1)
32. "Can be learned", "Learned", four times "Choose one", "Free slot", "Only you can see this", "Net Cycles", "No unsent decisions" and similar can go. P (1)
33. "Needs the skill above" is wrong for half of the board. C (1)
34. Automatic skills never say how often they act, and "Faster rhythm" only says "more often". C (1)
35. Deleting an account mentions rankings, which the app does not have. C (1)

The proposed new wordings are in the last section.

## E. Play and feel

36. Buying gives a short frame inside the machine picture and no vibration. The tile and counters only swap numbers. Starting research and learning a skill show nothing, because their effect plays on a picture that is not on screen. C (1)
37. A part that is too expensive does not say how long it will take. The button is grey and does nothing. C (1)
38. Only Skills has a badge. Build and Lab never say that something can be bought or that a slot is free. C (1)
39. Lab rows show only a name and a level. Effect, price and time need a tap each, and all six share one flask. P (3)
40. Skills: you cannot see on the board which skills you can afford. After spending, too expensive ones stay lit. P (2)
41. The return window, "stage reached" and Insight messages appear only on Machine. Players in Build, Lab or Skills miss them. C (3)
42. Overclock can be started only from Machine, and nothing on screen says that it means 3×. C (1)
43. Designs opens on an empty list with a sentence instead of the upcoming designs. P (2)
44. The Skills page names the wrong goal while it is locked. C (1)
45. The bar beside "Lv 4" leads to a doubling, but only the detail page says so. P (1)
46. Rows in the return window cannot be tapped, except for built designs. C (1)
47. Rearranging skills: a refused tap gives no reason, although the reason is stored. C, a defect (1)
48. Lab: a project at its highest level offers a level that does not exist. C, a defect (1)

## F. Look and readability

49. Disabled buttons look active. "Edit profile" is bright gold and does nothing. P (2)
50. "Keep …" and "Check the time again" look like text although they are buttons. P (3)
51. Delete, Erase and Sign out look like Sync now. The confirm button for a deletion is gold. P (2)
52. A guest who erases the machine is not told that it is gone for good. The clear warning exists but is not shown. C, a defect (1)
53. Profile, Player card, Settings and Preferences are four pages that are two thirds empty. P (1)
54. Gold means price, chosen tab, chosen quantity, title, warning, NEW and Cancel. P (1)
55. Different things share one symbol: sliders for most parts, four squares for all designs. P (1)
56. Symbols are drawn at sizes that do not fit the pixel grid, so they look softer than the room. C (1)
57. The bolt on the gold Overclock button is almost invisible (contrast 1.3 to 1). P (1)
58. VoiceOver hears the goal and the price of a part twice. C (1)

## Proposed wordings

| Now | Proposed |
| --- | --- |
| Server II at 90Ud Operations, pays 4 Insights | Server II · 90 Ud · +4 [gem] |
| While away 3T a second, for up to 2 hours | Away 3 T/s · max 2 hr |
| Overclock · Start | Overclock ×3 · 10 sec |
| 1, 10, 100, Next, Max | ×1, ×10, ×100, To ×2, Max |
| Open, Next, Built | one list: ready, then upcoming; Built apart |
| Cores make 3 times as much | Cores ×3 |
| Production of Operations is 5% higher | +5% Ops/s |
| Can be learned · Learned · Choose one | removed |
| Needs the skill above + Inspect Wide memory | Needs Wide memory (button) |
| You can only choose one: X or Y. Costs 4 Insights | Locks Y · 4 [gem] |
| Rebuild · Discard rebuild? | Rearrange · Discard changes? |
| Highest price for one level | Price limit |
| The machine became too hot and stopped after 2 hours. Coolers make it run longer. | Overheated after 2 hr (opens Coolers) |
| Sign out on this device? Unsent play stays here. Cloud access requires your linked account. | Sign out? Progress stays here. |
| Local machines · Recoverable saves · Erase local machine | Machines · Old saves · Erase Machine 1 |
| No device copies · Couldn’t finish checking the cloud. Check Wi-Fi or mobile data and retry. | removed · Cloud unavailable |
| Offer changed. Check the new price. (six variants) | Price changed |

VoiceOver keeps full sentences. Several lines share one string for both today and have to be separated first.
