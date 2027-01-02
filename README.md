# Topbox

Topbox is an English swipe keyboard for iPhone. The first row shows suggestions from the swipe recognizer and your learned vocabulary. On supported devices, a second row offers alternatives from Apple’s on-device language model. The keyboard runs without Full Access.

## Try the Mac app

On an Apple silicon Mac with macOS 15 or later and Xcode installed, run `bash Tools/mac.sh` from the repository root. Open `Topbox Practice.app` in the parent folder. Drag from letter to letter with the mouse or trackpad. This standalone practice window uses the same SwiftUI board, recognizer and learning code as the keyboard. The build is signed locally and has no notarization.

## Install on an iPhone

1. Install full Xcode on the Mac, launch it and add your Apple Account under Xcode Settings → Accounts.
2. Open `Glide.xcodeproj`. In Signing & Capabilities, select your development team and automatic signing for both Glide and GlideKeys. Give the app a unique bundle ID and append `.GlideKeys` to that ID for the extension. Replace `group.ca.jona.GlideOffline` in `Glide.entitlements`, `App/Topbox.entitlements` and `Shared/Preferences.swift` with your own App Group and register it for both targets.
3. Connect the unlocked iPhone, trust the Mac, enable Developer Mode if requested and select the iPhone as the destination. Choose the Glide app scheme and press Run. The host app uses iCloud Key-Value Storage. Use a developer team that supports this entitlement.
4. On iPhone go to Settings → General → Keyboard → Keyboards → Add New Keyboard → Topbox. Leave Full Access off. Hold the globe in a text field and choose Topbox.
5. Open **Try a swipe** in Topbox and swipe a word. Pause on the last letter until the choices lock, slide to a suggestion, then lift to select it.

## Test optional tips

In Xcode, edit the Glide scheme and choose `Tests/Tips.storekit` under Run → Options → StoreKit Configuration for local testing. Open About Topbox and check the three Canadian prices. Try cancelling a tip and completing one. Set the configuration back to None for App Store sandbox testing.

The app uses StoreKit’s localized prices for three consumables. Tips never unlock features. The section stays hidden if purchases are unavailable. The keyboard extension has no purchase controls.

## Preferences on iPhone

Open Topbox → Keyboard settings. Swipe strategy, themes, the key beside space and popup symbols save immediately. For other settings, on first use review the defaults and tap Apply to keyboard. Older controls stay active until then. You can also restore settings from a manual backup. Further edits save automatically. Reopen the keyboard to load preferences from the App Group. History stays in the extension unless you explicitly export it. Prepared imports use a separate protected file. The standalone Mac practice window keeps its own controls.

## Learn and correct

- Swipe to insert the first suggestion plus a space. After a typed word, number or closing punctuation Topbox adds the separating space automatically. Undo removes that extra space with the swipe. Tap a visible suggestion to correct or confirm. Continuing to type accepts an intact swipe. Swiping left on ⌫ immediately discards it. If a text field hides its context or changes the insertion, Topbox may decline to replace or learn.
- Tap **••• → Minimize keyboard** for a compact bar. Tap **Maximize keyboard** to return to typing.
- Choose Add a word from the ••• menu. Use Shift for capitals. Tap the period key for a dot or hold it for your configured punctuation. Include at least one English letter in 2–24 characters. Save returns to typing.
- Increase tap tolerance if small movements cause accidental swipes. Pause learning stops automatic updates while retaining existing personalization. Explicit custom word additions still save. Tap Erase learning twice in the ••• menu to clear learning and keep preferences.

## What stays on your iPhone

Your learned words stay in the keyboard’s private storage on your iPhone. I can’t see them. For example, if you often type a friend’s name, Topbox can remember it and suggest it again. iCloud syncs preferences, including learning limits. It leaves your learned words and swipe logs on your device.

Topbox uses nearby text to suggest words. For everyday learning it saves word and word-pair counts, up to 500 custom spellings, 256 averaged swipe paths, 96 rejected paths and a movement offset. It doesn’t keep a running transcript. The keyboard uses iOS file protection and asks iOS to exclude its learning files from automatic backups.

Open **••• → Word lists** to see what Topbox has learned. Use **Pause learning** to keep your current words without learning new ones, or **••• → Erase learning** to start fresh. You can also [export a copy](#import--export) yourself.

The Mac practice app has its own learning file at `~/Library/Application Support/Glide Practice/learning.plist`. Clearing one device leaves the other alone.

## Swipe logs

Swipe logs are off by default. They help you see why Topbox suggested a word. To try them, turn on **Topbox → Keyboard settings → Troubleshooting → Swipe logs**, then reopen the keyboard with learning enabled. **REC** shows when logging is on. The switch works independently of **Apply to keyboard**.

1. Open **Debug → Swipe log editor** in Topbox. Type a sample sentence and swipe the last word.
2. Wait for the suggestions, then open **••• → Swipe logs**. Compare the full path with the condensed path. **List + swipe path** includes only the condensed path in the AI prompt. **List** includes neither. Topbox uses the full path locally in both modes.
3. Check **Before AI** for local guesses, **AI processing** for the reply and filtering decisions, and **Result** for the final suggestions and your selection. **Technical details** shows the prompt and instructions when available.

While **REC** is on, logs can include nearby text from any app where you use Topbox. They also cover completed AI requests for typed prefixes and next words, including suggestions, prompts and replies. Cancelled tap requests are skipped. The keyboard keeps up to 50 logs in private storage across restarts. The app and keyboard share a recording ID. The logs stay in the keyboard unless you insert one.

**Insert log** puts a copy in the active text field. You can review it in the editor and remove any details you want to keep private before choosing **Copy log** or **Share**. The app’s clipboard copy expires after ten minutes. The keyboard itself doesn’t use the clipboard.

Tap **Clear all** to clear the logs. Turning off logging or pausing learning clears them the next time the keyboard refreshes its settings. Copies you’ve already shared stay where you put them.

## How suggestions work

The first guess uses English word pairs, swipe geometry and personal examples. AI is on by default. Topbox asks Apple’s on-device model for twice the selected number of suggestions in one request during the swipe or on release. By default, List + swipe path includes a condensed gesture with the scored candidates. AI can suggest missing words that fit the gesture. Select List under Keyboard settings → Swipe settings → Swipe strategy to restrict swipe predictions to supplied candidates. Corrections influence ranking without blocking a later suggestion. A sparkle at the left identifies the AI row. Tap or hold the sparkles with the small question mark for help, then tap Back to resume typing. Paused learning, an unavailable model or an unusable reply leave Topbox’s own predictions in place. Keyboard settings has the AI switch. The ••• menu offers a timed sample with a simulated coffee swipe.

Keyboard settings → Swipe settings → AI candidates and context includes Swipe candidates and Next-word candidates (each 1–100, default 100) and Previous words (0–100, default 12, up to 1,200 preceding characters from the current field, subject to what the app provides). Suggestions appear as soon as they arrive. Topbox imposes no deadline on live AI replies. A new touch cancels pending alternatives. Replies cannot overwrite inserted text or update a changed word. Tap ? next to each control for details. Typing and learning stay local. The app syncs preferences through iCloud. The keyboard needs no Full Access.

## Reading the suggestion bar

In an empty field, Topbox ranks 20 common English sentence starters by your saved word counts. Both visible rows show local words without a sparkle. Six slots per row show the top twelve starters. Ten show all twenty. See [the corpus counts](DATA.md#empty-field-suggestions).

The top row shows local predictions immediately. The dedicated AI row sits above the optional number row. All typing rows have equal height. When AI is enabled, the keyboard reserves its row so the letters stay still while replies arrive. A **sparkle on the left** marks the AI row, ordered best first. With Suggestions set to six, you can see up to six local words and six AI words. Topbox requests twice the row capacity to allow for duplicates and filtering. A focused typo check still asks for a single word. When both rows predict the same thing, the AI row excludes the visible local choices. While a request runs, the AI row shows a static waiting message. Empty replies, no matches, duplicate choices and model errors each have their own message. When AI is off or the phone cannot run Apple’s model, both rows show local suggestions. The second row continues the first without sparkles. Swipe cycling and sliding work across both rows.

The countdown moves left to right through local words, then through available AI words, then the red × if the second row is visible. Lift on × to discard this swipe without inserting or learning a word. Keep holding to loop back to the first local word. AI arriving mid-countdown leaves the current word and timer in place. Lift to insert the outlined word.

- **Tap typing** keeps your exact spelling in the first local slot. Tap it to add a space.
- **Quick swipes** keep the inserted word first. Tap a word in either row to replace it.
- **Held swipes** insert the outlined word. Both rows keep offering corrections after release. Press space to predict the next word without adding a second space, or type punctuation such as a colon. Enable **Predict after swiping** to switch the AI row to next words immediately on release. An AI reply preserves the active highlight and its countdown.

## Forget a suggestion

Edit the last word you finished in the same field to correct its learned count and preceding pair. For example, changing “those limots” to “those limits” moves one use to “limits” and one pair to “those limits”. A one-use typo disappears without being hidden. Manually saved entries stay available. Deleting the word without replacing it leaves learning alone. Topbox tracks only its own edits in the current keyboard session.

Touch a suggestion to highlight it. Hold for half a second as the bar fills, then tap **Forget** or **Cancel**. With VoiceOver, use the **Forget word** action. Forget removes the word from the current list and deletes its saved spelling, counts, word pairs and swipe corrections across apps. Your document stays unchanged. Topbox stores the lowercase spelling in Hidden in the keyboard’s private storage to suppress both local and AI suggestions. Add a word or finish typing it in full with learning enabled to bring it back. Unhide clears the exclusion without recovering old learning. Erase learning clears Hidden too. Swipe logs are separate.

## Delete a word · Build 5

Start on ⌫ and drag left until the key expands across the row and says **Release to delete word**. Lift to remove one word and any trailing spaces. Slide back before lifting to cancel. By default, tapping ⌫ deletes one character, starting with the automatic space after a swipe. Enable **Tap ⌫ to undo a swipe** under Swipe settings to remove a fresh swipe in one tap. Keyboard settings → Swipe settings → Swipe left on ⌫ to delete a word is on by default. Restoring swipe defaults turns it back on.

## Can AI suggest a word missing from the list?

**Yes, with List + swipe path**, the default under Keyboard settings → Swipe settings → Swipe strategy. Suppose you swipe *coffee* after “I take milk in my” and the list sent to AI contains *code* but omits *coffee*. The on-device model can propose *coffee* using the sentence and nearby keys. Topbox compares the proposed word’s path with your actual swipe. A close match can appear in the suggestion bar. Hidden words stay excluded.

**List** restricts the model to the supplied words. The same *coffee* reply would be discarded even if it fit the swipe perfectly. This setting only affects swipes.

With diagnostics enabled, open **••• → Swipe logs**. Compare the words sent to AI with its reply. **AI predictions discarded** shows reasons such as “outside supplied list” or “poor swipe match.”

## Live guesses and hold selection · Build 4

Topbox sends swipe candidates with a relative match score in local rank order. The score combines path fit, general and personal frequencies, word pairs and corrections. The best candidate gets 100. Others get 100 times the exponential of the negative cost gap, rounded to the nearest integer. Scores are relative within the swipe and are independent of list length. Both options include preceding text and scored words. List + swipe path sends only the condensed path alongside these inputs. It keeps endpoints, substantial turns and slow spots (about 90 ms within 0.38 key widths). A slash indicates two plausible keys, closest first. Straight segments can omit intended letters. The local matcher still uses the full gesture. Enabled logs show both the full sampled path (up to 24 groups of three nearby keys) and the condensed path, including in List mode or with AI off. Raw coordinates and touch timestamps stay out of prompts and logs. Tap predictions work independently.

For next-word predictions, the scored list provides hints. When completing typed letters, Topbox sends the prefix and nearby sentence without candidate lists. If no new choices qualify, it retries once without the sentence. Tap logs include both attempts. There is no retry for model errors or when there was no context to remove. Completions start with the typed prefix. For four or more letters, AI can also suggest a correction one edit away (one changed, missing or extra letter, or a swapped adjacent pair). When longer exact completions run out, local suggestions also check these edits, giving nearby keys extra weight. Tap a correction to use it or tap the first suggestion to keep your spelling. The previous candidate setting carries over to Next-word candidates. The Suggestions count still controls the requested number of answers. The AI row shows only the distinct alternatives that qualify.

The outlined guess changes as you move. Hold still to cycle. Before the first countdown starts, movement beyond the tolerance resumes tracing. Swipe lock delay sets how long you can resume tracing once the first countdown begins (0–500 ms in 25 ms steps, default 150 ms). Zero locks immediately. Then the path stays fixed until lift. Slide into either suggestion row to pause the countdown and freeze the displayed choices. Lift on a word to choose it or on the red × to cancel. Slide back onto the letters to resume from the previous countdown choice and show any waiting AI alternatives. The tools key always shows •••. Lift to insert the outlined word.

Under Keyboard settings → Typing, change Suggestions (2–10, default 6 per row). Under Swipe settings → Timing and movement, adjust seconds per word (0.5–10, default 1), pause before starting (0.3–2 seconds, default 0.6) and movement tolerance (20–80% of a key, default 40%). Restore swipe defaults keeps your vocabulary and theme. The Mac practice window shows live guesses but keeps its separate training confirmation.

The same keyboard extension uses its private model in every app that allows Topbox. To check persistence, add a distinctive test word in one app and try completing it in another. The separate Mac app uses a different file.

## Other controls

- Tap letters for word completions or space for next-word predictions. Both rows complete partial words when you tap or backspace. At a word boundary, both rows predict the next word. Entering numbers suspends both rows of suggestions. Disable Predict after swiping for AI prefix completions and AI swipe corrections after lift. A new touch cancels the pending reply. Suggestions only change text when tapped. Previous words set to zero skips AI next-word prediction. Swipe logs do not log tap requests. Each row holds six choices by default. Choosing a completion updates word frequency. With learning enabled, Topbox also remembers whole words of 2–24 English letters typed in ordinary text fields and finished with a space, common punctuation, the exact spelling button or a swipe. These can include typos and private words. Pause learning stops new entries. Erase learning removes them. When a prefix of four or more letters has no longer local match, AI is asked for a completion or correction. Undoing a swipe and typing a replacement followed by a space can retrain that path.
- Hide the number row under **Keyboard settings → Theme and keys → Number row**. Both symbol pages still have digits.
- Tap the smiley beside space to search emoji by name or keyword. Tap or swipe words, scroll the matches, then tap an emoji to insert it. The checkmark picks the first result. Back cancels. Searches stay local, outside typing history and swipe logs. Hold the smiley for the small character shown above it, a comma by default. In Keyboard settings → Theme and keys → Key beside space, choose a different character or swap tap and hold. Existing custom characters keep their tap action. Topbox shows a separate globe only when iOS requests one.
- Tap 123 for punctuation, #+= for the second symbol row, 123 to switch back and abc to return to letters. Both pages keep the number row, brackets and five wide punctuation keys.
- Touch the period to open the picker immediately. Release for a period, slide one position left for a comma, one right for a question mark, five left for an apostrophe, six left for $, seven left for a hyphen, or slide outside to cancel. In Keyboard settings → Punctuation popup, select a position and choose a replacement. Existing marks swap positions. Use Add or Remove for 2–9 positions. The tap position stays a period. Changes save immediately and apply on the next keyboard opening.
- In Keyboard settings tap Theme and select one of 20 previews.
- Topbox runs one model generation at a time. It retries an interruption, concurrent request error or model timeout once after 300 ms. A new touch cancels pending work. Swipe logs show the sampled path, the closest key and its two neighbours at each point, whether the path was in the AI prompt, the model reply and final suggestion order. List mode records the path locally when swipe logging is on and leaves it out of the prompt. A failed request shows the model error category or error domain and code.
- Test on your phone under ••• → Run AI sample. Check the result and response time for “I take milk in my …”. Scroll through the raw reply, accepted words, rejection reasons and exact input. The sample uses a fixed phrase and the scored candidates for a simulated coffee swipe. Results stay in memory and are separate from swipe logs. Only the diagnostic sample has a ten-second limit. The Mac practice window uses the statistical fallback.
 See DATA.md for provenance.

## Verification

Run `bash Tools/test.sh` from this directory. It checks settings and project syntax, scans for common networking and sharing APIs, tests the shared Swift code, and builds for the simulator if its SDK is installed.

On an iPhone, try quick swipes, text selection and undo. Switch apps and reopen the keyboard to check that it remembers corrections. Try airplane mode, check the layout with accessibility settings enabled and monitor memory use. Use test data to check that erased learning stays cleared after a restart.

## Capitalization

Topbox uses lowercase keys for matching and learning. Saved custom spellings take priority, followed by capitalization in accepted AI suggestions and the usual spellings learned from the training text. When you type a whole lowercase word in Topbox and finish it with a separator, a known local spelling can apply immediately. Mixed-case typing is preserved. Late AI suggestions require a tap to edit inserted text. To supply a missing name or override a spelling, use ••• → Add a word.

## Settings on a new iPhone

Open Topbox on the old phone and then on the new one with the same iCloud account. The app stores a single preferences snapshot in iCloud Key-Value Storage and writes the latest settings to the shared App Group for the keyboard to read. Reopen the keyboard after syncing. Delivery can take time. If both phones change settings, the most recently edited snapshot wins.

Both learning limits sync. A lower limit automatically trims excess counts on receiving devices without another prompt. Topbox does not automatically sync learned words, frequencies, corrections, swipe traces, recording preferences or logs. The keyboard extension does not have an iCloud entitlement.

## Import / Export

1. In the Topbox app open **Import / Export**. Tap **Open keyboard** under Export, then **••• → Import / Export → Export → Confirm export** in the Topbox keyboard. Export writes the backup into the active text field, so use the field in Topbox. Check the counts and tap **Export to Files**. The .json.gz file is gzip compressed and unencrypted.
2. On the destination device open **Import / Export → Import from Files**. Selecting a valid backup immediately replaces settings and prepares a protected copy for the keyboard. Settings sync as usual. Lower limits can trim existing learning. Export your current data first.
3. Tap **Open keyboard**. In Topbox choose **••• → Import / Export**. Check the backup ID. Tap **Import** to replace words, pairs, picks, custom spellings, recent additions, hidden words, swipe patterns and corrections. Swipe logs and the recording switch are excluded. No Full Access is required.
4. After **Import done**, tap **Delete temporary import copy** in the app. If you no longer need the file in Files, tap **Delete export** too. This immediately deletes the file named on the button. If no file is shown, choosing a backup in Files deletes it.

Choose a backup you created or received from someone you trust. Topbox checks for accidental changes using SHA-256 and accepts backups up to 8 MB.

## Personal word lists

Open ••• → Word lists on the keyboard. Words and Pairs show personal counts. Custom charts manually added spellings and learned words missing from the built-in dictionary. Recent shows the last 10 distinct additions, newest first, including manually saved spellings and words learned through typing or swiping. It starts empty on upgrade. Reusing a word updates its count without moving it. Straight and curly apostrophes share an entry. Swipe left anywhere on a Words, Recent or Custom row to reveal **Delete**. Tap the red button to forget and hide the word, or swipe right to cancel. A swipe alone never deletes a word. Hidden lets you remove exclusions. The most frequent entries appear first, with alphabetical ties. Search matches any part of a word or phrase. Tap Show to view matches. Search text stays inside the browser. Under **Keyboard settings → Learning limits**, choose how many distinct words (1,000–25,000, default 10,000) and pairs (2,500–50,000, default 25,000) to keep. Raising a limit makes room for future entries. Confirming a lower limit permanently trims excess entries on the next keyboard settings reload, keeping the most frequent. Trimming word counts also removes their pick statistics. Manually added spellings remain available. Each list has an independent limit. Counts of 100 or more display as 100+. The lists use existing private learning and work with swipe logs off.

### Local and AI picks

Open **••• → Word lists → Picks**. “6 local, 1 AI” means you chose the word six times from Topbox’s own predictions and once from Apple’s on-device AI. Each pick stays with its original row even if the word later moves to a different row. Both run on your device. The tab counts distinct words. Swipe left and tap Delete in Picks to forget and hide the word. In Pairs, Delete removes only the learned association in that order. Both words and any reverse pairing remain available. The totals compare taps on suggested words and selections made by lifting during the countdown. A held swipe is counted when you keep it and move on. Immediate swipe undo cancels it, and replacing it from the bar counts only the replacement. Taps on your exact typed text, automatic quick swipes and practice are excluded. Local picks count even when AI is unavailable, so the percentages measure usage rather than prediction accuracy.

Search filters the list sorted by total selections. The summary covers all retained words. Pick counts start with build 58 and continue past 100. They stay in the keyboard’s protected learning file without sentences or timestamps. Pause learning stops counting. Forget, word eviction and Erase learning remove the corresponding totals.

## Debug on iPhone

Open Debug from the Topbox home screen. The embedded keyboard works even when iPhone Mirroring hides the system keyboard. It shares the keyboard view, recognizer and on-device model. It reads app settings and starts with empty learning. Older preferences held only in the extension cannot be read here. Debug learning and logs stay in memory until you reset or leave. Clear only clears the scratch text. The coffee button simulates a clean swipe, while AI sample tests the scored candidates for a simulated coffee swipe. The other buttons exercise tap learning and editing a word ending. The playground cannot reproduce host app text update delays or the extension’s memory limits.

## Development and releases

The first tracked snapshot is build 54. Keep working changes on topic branches or commit tested changes on main. Tag each verified release with its build number, for example `build-54`. The app and keyboard still use the original Glide project names and bundle identifiers so upgrades retain the same storage.

Run `bash Tools/test.sh` from the repository root. Keep personal Xcode settings and signing credentials out of Git. For command-line device builds, create an ignored `Signing.local.xcconfig` containing `DEVELOPMENT_TEAM = YOUR_TEAM_ID` and pass `-xcconfig Signing.local.xcconfig` to xcodebuild. Use synthetic input for tests and keep real keyboard logs off GitHub.

## License

Topbox’s source code and documentation are available under the [MIT License](LICENSE). See [DATA.md](DATA.md) for the CC0 sentence data and the Unicode license included in [emoji.txt](emoji.txt).

The author portrait and Topbox app icon are excluded from the MIT grant. Please use your own portrait, app name and icon when distributing a fork.
