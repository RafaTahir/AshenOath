# Mobile Web overhaul

The primary device for acceptance is the iPhone 12 mini running Chrome. Safari on iPhone and Chrome on Android cover the secondary browser paths. The same Web release serves phones and desktop.

## Startup and downloads

- The shell starts the engine, the root pack and content required by every possible destination together. It queues the rest of Greyfen early only when the browser confirms there is no existing save database. Otherwise Godot chooses the destination and preset. The loading page remains in charge until the menu is usable.
- The opening worker checks transport and decoded hashes. After control, background-only mobile downloads may keep the smaller verified transport in Cache Storage. A later mount still requires verification of the decoded pack. Foreground requests can take over an in-flight transfer.
- New Game starts with Kael in Greyfen. The optional journal reader has its own artwork download and can close while it loads. Deferred scenes and earned rereads request their pack on entry and validate that the original scene or actor still owns the request before presenting it.
- After first control, the phone continues downloading the remaining game, including on cellular. Storage denial or eviction leaves on-demand downloads and saves independent. A browser-suspended tab resumes when visible again.
- When parallel WebGL linking is available, the renderer can reuse exact opening shader pairs on the same context. Phones try a small group first and proceed only on a match. A mismatch, unsupported extension or constrained device uses normal Godot compilation. Long audio loops stream from the original local recordings.
- Count the complete Web directory and the cold opening including the release manifest. They must stay below 180 MiB and 60 MiB respectively on every preset. The 15-second goal is measured from navigation through first control. Record the following frame and successful movement separately. Network throughput alone can put the goal out of reach. Divide the required bytes by 2,500,000 for the ideal transfer time at 20 Mbps.

## Touch and HUD

- Drag the left half to move with a floating stick. Drag the right half to look and tap it to strike. The three-line menu and available Draw, Guard and Dodge labels have no background until pressed. Enable Visible Touch Hints for filled controls. Hold Draw, drag to aim and lift to shoot. Tap the contextual text directly to talk, examine, or use. The Menu button opens Quick Actions and download status.
- A first-play guide explains the touch zones. The dismissal drag begins movement or looking on the chosen side, even above a prompt. A weapon change preserves that movement and cancels an incompatible hold. Settings can show it again or enable small visible hints. The dedicated buttons retain 48 CSS pixel hit areas. The layout accepts both orientations when enough of the game is visible.
- The Web shell routes actual browser touch contacts during gameplay, including cancellation. Dialogue, journal and activities retain their existing input ownership. Settings save handedness, stick type, button position, size, opacity, sensitivity, pinned jump and the sword button assignment.

## Device acceptance

Use a cold browser load and a repeat visit on the same network. Record menu time, New Game to first visible Greyfen frame, first successful thumb movement, and received bytes. Check that no prologue or arrival prompt intervenes. Open the optional memory from the journal separately. Repeat with Continue in Greyfen and a later region. Walk to Anwen while turning, talk and resume, interrupt a bow draw by leaving the app, then cross to Wychwood while background downloading. Check browser toolbar changes, both landscape orientations, the home indicator and save restoration. Record download completion and any browser storage failures. Package integrity and Godot compilation do not establish these device results.
