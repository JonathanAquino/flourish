# Topbox

Topbox is an English keyboard for iPhone. You can swipe a word, pause on the last letter and choose from two rows of suggestions without lifting your finger. Swipe left on Backspace to delete a word. Hold the period key to choose from your own punctuation shortcuts.

Topbox works without Full Access. On supported iPhones, Apple’s on-device AI can offer more suggestions in the second row. With AI off or unavailable, both rows show Topbox’s own suggestions.

[Topbox website and video demo](https://jonathanaquino.com/topbox/) · [Privacy policy](https://jonathanaquino.com/topbox/privacy/) · [Build from source](#build-from-source)

<p align="center">
  <a href="https://jonathanaquino.com/topbox/"><img src="docs/topbox-keyboard.png" width="47%" alt="Topbox on iPhone with the swipe trail for screenshot, two rows of suggestions and the red cancel button"></a>
  <a href="https://jonathanaquino.com/topbox/"><img src="docs/topbox-themes.jpg" width="47%" alt="Topbox keyboard themes on iPhone with Sorbet selected"></a>
</p>

## Set up Topbox on your iPhone

Once you’ve installed the app, you can follow these steps in **Topbox → How to install**.

1. Open **Settings → General → Keyboard → Keyboards → Add New Keyboard**.
2. Choose **Topbox**. Leave **Full Access** off.
3. Return to Topbox and tap **Swipe here** under **Try a swipe**. Hold the globe key and choose **Topbox**.

Try swiping *coffee*. Lift on the last letter to accept the first suggestion, or keep your finger down to see the other choices.

## Choose a word

| What you want to do | How to do it |
| --- | --- |
| Accept the first suggestion | Lift at the end of your swipe. Topbox inserts the word and a space. |
| Choose without reaching up | Pause on the last letter. The outline moves across the first row, then the second. Lift when it reaches your word. |
| Go straight to a word | Once the swipe locks, slide onto either row. The countdown pauses and the choices stay put. Lift on your word, or slide back to the letters to resume. |
| Cancel a swipe | Lift on the red **×** to skip the word without inserting or learning it. Keep holding to cycle back to the first word. |
| Correct a swipe | After lifting, tap an alternative in either row before continuing. |
| Keep exactly what you typed | Tap the first suggestion to keep your spelling and add a space. |
| Ask for the next word | Press space or type punctuation such as a colon. Pressing space immediately after a swipe won’t add a second space. |

**Delete a word.** Swipe left from ⌫ until the key expands and says **Release to delete word**. Lift to delete the word and trailing spaces. Slide back to cancel. A tap normally deletes one character. In **Swipe settings**, you can turn off swipe deletion or enable **Tap ⌫ to undo a swipe**.

**Revisit a choice.** Backspace until the cursor is just after the last letter of the word you want to change. Tap another suggestion to replace it. Delete one more letter and you’ll get fresh completions for the shorter word. **Typing → Words to revisit** defaults to 10. Choose 0–50, with 0 turning it off.

Topbox keeps the visible choices in memory for this field. It matches the word and fingerprints of the text on both sides of the cursor, so the two occurrences of *very* in *very very good* can have different choices. If the surrounding text changes, Topbox falls back to ordinary suggestions. It leaves out predictions for the following word. Closing the keyboard clears the rows. Pause learning disables this feature.

**Landscape mode.** Choose **Theme and keys → Landscape keyboard**.

- **Full** keeps the regular swipe keyboard and your usual suggestion and number rows.
- **Compact** fits into four rows. Space, return, emoji, punctuation, **123** and the tools menu sit on the left. The right side has one local suggestion row above the swipe keyboard. Tap **123** to replace that row with digits and show symbols. Tap **abc** to go back.
- **Single row** (default) puts the letters in alphabetical order. Tap **123** for all ten digits and 17 punctuation marks. Each key has the same width on both panels. Tap **ABC** to return to letters. Shift, space, backspace and return are on the same row. Tap a key or slide along the row and lift when the preview shows the key you want. Lift outside the row to cancel. Choose **Left** or **Right** under **Theme and keys → Landscape preview**. Turn off **Landscape tap bubbles** to see previews only while sliding. Single row has no word swiping, suggestions, AI or learning.

![Topbox in landscape with an alphabetical keyboard in one row below the search results](docs/topbox-landscape.jpg)

**Minimize the keyboard.** Tap **••• → Minimize keyboard**. Tap **Maximize keyboard** on the compact bar to bring it back.

## Customize the keyboard

Open **Topbox → Keyboard settings**. If you see **Apply to keyboard**, tap it to start using your settings. Subsequent edits save automatically. Reopen the keyboard to load changes. Themes, the key beside space, punctuation, swipe strategy and swipe logging can be changed before the first Apply.

### Keys and punctuation

- **Period key.** Tap for a period. Slide one place left for a comma or right for a question mark. Slide off the popup and lift to cancel. The default order from left to right is `- $ ' ! @ # , . ?`.
- **Theme and keys → Portrait tap bubbles.** Choose Top, Left, Bottom or Right for the enlarged key, or turn it off. Swipe typing skips the preview.
- **Theme and keys → Portrait key height and Landscape key height.** Set the row height separately for each orientation, from 16 to 80 points. Both start at 44.
- **Theme and keys → Punctuation popup.** Type or paste 1 to 9 distinct visible characters, including emoji. A tap types the highlighted character, normally second from the right. A final period or a single character becomes the tap target.
- **Emoji.** Tap the smiley, type or swipe a search term, then tap a result. The checkmark inserts the first match. Searches stay out of your learning and swipe logs.
- **Theme and keys → Key beside space.** Holding the smiley types a comma by default. Change that shortcut or swap the tap and hold actions.
- **Theme and keys.** Choose a preset or open **Theme → Custom**. Pick a starting theme, then change the background, letter keys, other keys, text and swipe trail. Tap **Save** and reopen the keyboard. Switching to a preset keeps your custom colours. You can also hide the number row. Tap **123** for numbers and punctuation, **#+=** for more symbols and **abc** to return to letters.

### Swipe timing

If taps often turn into swipes, try **Typing → Higher tap tolerance**. If a small wobble interrupts the countdown, increase **Movement tolerance**.

If you keep missing a word as the highlight moves on, increase **Time per word**. If the countdown starts while you’re still drawing, increase **Pause to start**. Find these controls in **Swipe settings → Timing and movement**.

| Setting | Default | Range |
| --- | --- | --- |
| Pause to start | 0.6 seconds | 0.3–2 seconds |
| Time per word | 1 second | 0.5–10 seconds |
| Movement tolerance | 40% of a key | 20–80% |
| Swipe lock delay | 150 ms | 0–500 ms in 25 ms steps |

Before the swipe locks, moving beyond the tolerance resumes tracing. The lock delay starts with the first countdown. Set it to zero to lock immediately. AI can still add suggestions without moving your highlight or restarting the countdown.

## How suggestions work

**Starting a sentence.** Topbox ranks [20 common sentence starters](DATA.md#empty-field-suggestions) by your word counts. Both rows use local suggestions. Set **Typing → Suggestions** to 2–10 per row. The default is six, so you see up to twelve words at once.

**Swiping.** The top row appears immediately. Topbox compares the full gesture with word shapes and considers word frequencies, word pairs and past corrections. The best local match scores 100. The other scores show how closely each word competes on that swipe. A score of 80 doesn’t mean an 80% probability.

**The sparkle row.** When AI is available, the sparkles mark extra suggestions from Apple’s on-device model. Topbox normally requests twice as many alternatives as there are slots, then removes duplicates and unsuitable matches. The row can have fewer words than slots. Hold the sparkles for help. Turn on **Predict after swiping** to ask for the next word as soon as you lift.

### How does Topbox compare two swipe shapes?

Topbox first looks up words by their starting key. Normally the first and last keys must each be within 1.65 key widths of the corresponding end of the swipe. Topbox also checks words you’ve taught it. A word with a learned swipe shape can pass even when its endpoints fall outside that range.

For *spinner*, imagine drawing a line through the centres of **S → P → I → N → E → R**. The two Ns share a point. Topbox smooths your swipe, then marks 24 evenly spaced points along each path, including both ends. Spacing the points by distance travelled means a pause won’t give one letter extra weight.

Topbox measures the straight-line distance between each pair of corresponding points. It averages those 24 distances and gives the start and end extra weight.

<img src="docs/swipe-shape-error.png" width="487" alt="Shape error equals the average of the 24 point distances plus 0.22 times the sum of the start and end distances.">

Lower is better. If you tend to swipe slightly off-centre, Topbox shifts the ideal path by your usual offset for the 24 comparisons. The two extra distances measure how far you started and ended from the actual centres of the first and last keys.

If Topbox has learned your swipe for this word, it also scores that path. It uses a blend of 80% personal error and 20% ideal error when that improves the match. Word frequency, word pairs and past corrections then affect the [final ranking](Shared/Recognizer.swift).

### How does a match get a score of 100?

Topbox starts with shape error. A close match to a swipe you previously corrected adds a penalty of up to 0.4. Common words and likely followers of the previous word each reduce the cost by up to 0.32. Your own word and word-pair counts together can reduce it by another 0.64. These bonuses grow logarithmically, so the first few uses make the biggest difference.

Topbox sorts by the resulting cost, lowest first. To get the score in a swipe log, subtract the best cost from the word’s cost and call the difference `gap`. The score is `round(100 × exp(−gap))`. For example, if *pat* costs 0.3 and *path* costs 0.5, and *pat* is the best match, their scores are 100 and 82. Asking for more candidates doesn’t change those scores.

### What goes into the AI prompt?

Both swipe strategies use preceding text and scored candidates. Choose one under **Swipe settings → Swipe strategy**.

| Strategy | Swipe path in the prompt | Can AI add a missing word? |
| --- | --- | --- |
| **List + swipe path** (default) | Only the condensed path, including the start, turns, slow spots and end | Yes, if the proposed word fits the swipe. |
| **List** | None | No. AI chooses from the supplied words. |

For example, if you swipe *coffee* after “I take milk in my” and the list contains *code* but omits *coffee*, **List + swipe path** can still suggest *coffee*. The full path stays local. [Swipe logs](#swipe-logs) show both paths for comparison. A slash in the condensed path means two keys were plausible, closest first.

**Typing and backspacing.** Both rows offer completions for the current word. The AI prompt uses the prefix and nearby sentence. If no new completion qualifies, Topbox can retry once with just the prefix. At four or more letters it also checks for one missing, extra or changed letter, or a swap of adjacent letters. Numeric input skips word completion.

**Late replies.** You can keep typing while the model works. A new touch cancels the pending request. Before showing a tap prediction, Topbox checks that the field, typed prefix and text on both sides of the cursor still match. Revisiting a word uses the saved choices without asking the model again.

**Next words.** The local row uses the preceding word, word pairs and your usage. The on-device model gets only the preceding text and requested count. Topbox filters out hidden words and suggestions already shown after the reply arrives. **Swipe candidates** only affects swipe recognition. **Previous words** defaults to 12 and allows 0–100, within the last 1,200 characters the current field provides.

Try **••• → Run AI sample** on a supported iPhone to see how the model handles a simulated swipe for *coffee* after “I take milk in my”. You can compare its reply with the words Topbox kept.

## Word lists and corrections

Open **••• → Word lists** on the keyboard. Use the magnifying glass to search. Search text stays in Word lists.

| Tab | What it shows |
| --- | --- |
| Words | How often you use each word. Counts of 100 or more show as **100+**. |
| Picks | Words you chose from suggestions. **6 local, 1 AI** means six choices from Topbox and one from Apple’s on-device AI. |
| Pairs | How often one word follows another. Deleting a pair removes only that association in that order. |
| Custom | Spellings you saved and learned words outside the built-in dictionary. |
| Recent | The last ten distinct additions, newest first. Reusing a word doesn’t move it up. |
| Hidden | Words excluded from suggestions. Unhide a word to allow it again. |

### Add or edit a custom word

- **Add.** Choose **••• → Add a word**. Enter 2–24 characters including at least one English letter. Use Shift for capitals and the period popup for punctuation. Tap **Save**.
- **Edit.** Open **••• → Word lists → Custom**, swipe left on a word and tap **Edit**. Change the spelling and tap **Save**. Changing `foo` to `Foo` updates one entry. Saving a learned word here makes it a manually saved spelling.
- **Correct as you type.** Changing “those limots” to “those limits” in the same field moves one use to “limits” and one pair to “those limits”. A one-use typo disappears. Deleting it without replacing it leaves the counts alone. Topbox preserves manually saved spellings.

Saved spellings take priority for capitalization. Straight and curly apostrophes share an entry. Topbox can apply a known spelling when you finish a lowercase word with a separator. It preserves mixed-case typing. A late AI reply never changes what you typed on its own.

### Forget a word

Hold a suggestion, then tap **Forget**. With VoiceOver, use **Forget word**. You can also swipe left in **Words**, **Picks**, **Custom** or **Recent** and tap **Delete**. This clears the word’s saved spelling, counts, pairs and swipe corrections and hides it from suggestions. Your document stays unchanged.

To bring the word back, unhide it, add it manually or type it in full and finish it with learning on. Its old counts won’t return.

### What counts as a pick?

Topbox counts suggestion taps and words you choose by lifting during the countdown. Undoing a swipe cancels the pick. Replacing it counts only the replacement. Automatic quick swipes, taps on your exact typed text and practice don’t count. Percentages show how often you chose each source. They don’t measure accuracy.

### Learning limits

Under **Keyboard settings → Learning limits**, choose how many distinct words (1,000–25,000, default 10,000) and pairs (2,500–50,000, default 25,000) to keep. If a list exceeds a new limit, Topbox keeps the most frequent entries. Removing a word count also removes its pick statistics. Manually saved spellings stay available.

## What stays on your iPhone

Your learned words stay in the keyboard’s private storage on your iPhone. I can’t see them. For example, if you often type a friend’s name, Topbox can remember it and suggest it again. iCloud syncs preferences, including learning limits. It leaves your learned words and swipe logs on your device.

Topbox uses nearby text to suggest words. For everyday learning it saves word and word-pair counts, up to 500 custom spellings, 256 averaged swipe paths, 96 rejected paths and a movement offset. It doesn’t keep a running transcript. The keyboard uses iOS file protection and asks iOS to exclude its learning files from automatic backups.

Open **••• → Word lists** to see what Topbox has learned. Use **Pause learning** to keep your current words without learning new ones, or **••• → Erase learning** to start fresh. You can also [export a copy](#import-and-export) yourself.

## Settings on a new iPhone

Open Topbox on both phones using the same iCloud account. Reopen the keyboard after preferences sync. If you change settings on both phones, the most recent settings win. Both learning limits sync, so lowering them can trim excess entries on the other phone. Use **Import / Export** to transfer learned words separately.

## Import and export

1. In the Topbox app open **Import / Export**. Tap **Open keyboard** under Export, then **••• → Import / Export → Export → Confirm export** in the Topbox keyboard. Export writes the backup into the active text field, so use the field in Topbox. Check the counts and tap **Export to Files**. The `.json.gz` file is compressed and unencrypted.
2. On the destination device open **Import / Export → Import from Files**. Selecting a valid backup immediately replaces settings and prepares a protected copy for the keyboard. Settings sync as usual. Lower limits can trim existing learning. Export your current data first.
3. Tap **Open keyboard**. In Topbox choose **••• → Import / Export**. Check the backup ID. Tap **Import** to replace words, pairs, picks, custom spellings, recent additions, hidden words, swipe patterns and corrections. Swipe logs and the recording switch are excluded. No Full Access is required.
4. After **Import done**, tap **Delete temporary import copy** in the app. If you no longer need the file in Files, tap **Delete export** too. This immediately deletes the file named on the button. If no file is shown, choosing a backup in Files deletes it.

Choose a backup you created or received from someone you trust. Topbox checks for accidental changes using SHA-256 and accepts backups up to 8 MB.

## Swipe logs

Swipe logs are off by default. They help you see why Topbox suggested a word. To try them, turn on **Topbox → Keyboard settings → Troubleshooting → Swipe logs**, then reopen the keyboard with learning enabled. **REC** shows when logging is on. The switch works independently of **Apply to keyboard**.

1. Open **Debug → Swipe log editor** in Topbox. Type a sample sentence and swipe the last word.
2. Wait for the suggestions, then open **••• → Swipe logs**. Compare the full path with the condensed path. **List + swipe path** includes only the condensed path in the AI prompt. **List** includes neither. Topbox uses the full path locally in both modes.
3. Check **Before AI** for local guesses, **AI processing** for the reply and filtering decisions, and **Result** for the final suggestions and your selection. **Technical details** shows the prompt and instructions when available.

While **REC** is on, logs can include nearby text from any app where you use Topbox. They also cover completed AI requests for typed prefixes and next words, including suggestions, prompts and replies. Cancelled tap requests are skipped. The keyboard keeps up to 50 logs in private storage across restarts. The app and keyboard share a recording ID. The logs stay in the keyboard unless you insert one.

**Insert log** puts a copy in the active text field. You can review it in the editor and remove any details you want to keep private before choosing **Copy log** or **Share**. The app’s clipboard copy expires after ten minutes. The keyboard itself doesn’t use the clipboard.

Tap **Clear all** to clear the logs. Turning off logging or pausing learning clears them the next time the keyboard refreshes its settings. Copies you’ve already shared stay where you put them.

## Build from source

### iPhone

1. Install full Xcode on the Mac, launch it and add your Apple Account under Xcode Settings → Accounts.
2. Open `Glide.xcodeproj`. In Signing & Capabilities, select your development team and automatic signing for both Glide and GlideKeys. Give the app a unique bundle ID and append `.GlideKeys` to that ID for the extension. Replace `group.ca.jona.GlideOffline` in `Glide.entitlements`, `App/Topbox.entitlements` and `Shared/Preferences.swift` with your own App Group and register it for both targets.
3. Connect the unlocked iPhone, trust the Mac, enable Developer Mode if requested and select the iPhone as the destination. Choose the Glide app scheme and press Run. The host app uses iCloud Key-Value Storage. Use a developer team that supports this entitlement.
4. Follow [the iPhone setup steps](#set-up-topbox-on-your-iphone).

The Xcode targets still use the names Glide and GlideKeys. Keep your bundle identifiers and App Group consistent across builds to retain your data.

### Mac practice app

On an Apple silicon Mac with macOS 15 or later and Xcode installed, run `bash Tools/mac.sh` from the repository root. Open `Topbox Practice.app` in the parent folder. Drag from letter to letter with the mouse or trackpad. This standalone practice window uses the same SwiftUI board, recognizer and learning code as the keyboard. The build is signed locally and has no notarization.

The Mac practice app has its own learning file at `~/Library/Application Support/Glide Practice/learning.plist`. Clearing one device leaves the other alone.

### Debug on iPhone

Open Debug from the Topbox home screen. The embedded keyboard works even when iPhone Mirroring hides the system keyboard. It shares the keyboard view, recognizer and on-device model. It reads app settings and starts with empty learning. Older preferences held only in the extension cannot be read here. Debug learning and logs stay in memory until you reset or leave. Clear only clears the scratch text. The coffee button simulates a clean swipe, while AI sample tests the scored candidates for a simulated coffee swipe. The other buttons exercise tap learning and editing a word ending. The playground cannot reproduce host app text update delays or the extension’s memory limits.

### Test optional tips

In Xcode, edit the Glide scheme and choose `Tests/Tips.storekit` under Run → Options → StoreKit Configuration for local testing. Open About Topbox and check the three Canadian prices. Try cancelling a tip and completing one. Set the configuration back to None for App Store sandbox testing.

The app uses StoreKit’s localized prices for three consumables. Tips never unlock features. The section stays hidden if purchases are unavailable. The keyboard extension has no purchase controls.

### Verification and releases

Run `bash Tools/test.sh` from this directory. It checks settings and project syntax, scans for common networking and sharing APIs, tests the shared Swift code, and builds for the simulator if its SDK is installed.

On an iPhone, try quick swipes, text selection and undo. Switch apps and reopen the keyboard to check that it remembers corrections. Try airplane mode, check the layout with accessibility settings enabled and monitor memory use. Use test data to check that erased learning stays cleared after a restart.

Keep personal Xcode settings and signing credentials out of Git. For command-line device builds, create an ignored `Signing.local.xcconfig` containing `DEVELOPMENT_TEAM = YOUR_TEAM_ID` and pass `-xcconfig Signing.local.xcconfig` to xcodebuild. Use synthetic input for tests and keep real keyboard logs off GitHub.

Commit tested changes and required assets before uploading a build. Verify the remote branch contains the commit. Keep archives and distribution packages out of Git.

## License

Topbox’s source code and documentation are available under the [MIT License](LICENSE). See [DATA.md](DATA.md) for the CC0 sentence data and the Unicode license included in [emoji.txt](emoji.txt).

The author portrait and Topbox app icon are excluded from the MIT grant. Please use your own portrait, app name and icon when distributing a fork.
